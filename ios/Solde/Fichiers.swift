/* Les fichiers : la page servie depuis l'app (solde-web://app/…), et les exports dans Fichiers › Solde puis le menu Partager. */
import UIKit
import WebKit

/// sert ios/Solde/web, et rien d'autre
final class Pages: NSObject, WKURLSchemeHandler {
  static let schema = "solde-web", accueil = URL(string: "solde-web://app/index.html")!
  private let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8", "woff2": "font/woff2", "txt": "text/plain; charset=utf-8"]
  func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
    guard let u = t.request.url, u.host == "app", u.pathComponents.count == 2, let ty = types[u.pathExtension],
          let f = Bundle.main.url(forResource: u.lastPathComponent, withExtension: nil, subdirectory: "web"), let d = try? Data(contentsOf: f),
          let r = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": ty, "Content-Length": String(d.count), "Cache-Control": "no-store"])
    else { t.didFailWithError(URLError(.fileDoesNotExist)); return }
    t.didReceive(r); t.didReceive(d); t.didFinish()
  }
  func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

enum Export {
  static let lieu = "Fichiers, dossier Solde"
  /// un nom déjà pris n'écrase rien : « nom (2).json »
  static func garder(_ nom: String, _ d: Data) throws -> URL {
    let f = FileManager.default, dos = f.urls(for: .documentDirectory, in: .userDomainMask)[0]
    try f.createDirectory(at: dos, withIntermediateDirectories: true)
    let u = dos.appendingPathComponent(propre(nom)), ext = u.pathExtension, base = u.deletingPathExtension().lastPathComponent
    var v = u, k = 2; while f.fileExists(atPath: v.path) { v = dos.appendingPathComponent("\(base) (\(k))" + (ext.isEmpty ? "" : "." + ext)); k += 1 }
    try d.write(to: v, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]); return v
  }
  static func provisoire(_ nom: String, _ d: Data) throws -> URL { let u = FileManager.default.temporaryDirectory.appendingPathComponent(propre(nom)); try d.write(to: u, options: .atomic); return u }
  private static func propre(_ n: String) -> String { let s = n.components(separatedBy: CharacterSet(charactersIn: "/\\:\0")).joined(separator: "-").trimmingCharacters(in: CharacterSet(charactersIn: ". ")); return s.isEmpty ? "solde" : String(s.prefix(120)) }

  static func partager(_ u: URL, depuis v: UIViewController) {
    let a = UIActivityViewController(activityItems: [u], applicationActivities: nil)
    var h = v; while let p = h.presentedViewController { h = p }
    h.present(a, animated: true)
  }
}

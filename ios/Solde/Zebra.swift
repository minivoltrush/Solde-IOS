/* Collections (BETA, cachée par défaut) : ZebraDex dans l'app. La personne se connecte elle-même ; Solde ne voit pas le mot de passe et ne lit
   que les montants affichés (web/zb.js), à l'import ou à l'actualisation quotidienne. Cette page n'a pas le pont. */
import UIKit
import WebKit

final class Zebra: NSObject, WKNavigationDelegate, UIAdaptivePresentationControllerDelegate {
  private static let site = "https://zebradex.fr/", pages = ["collection_overview", "collection_cards", "collection_sealed", "stats"]
  private weak var e: Ecran?; private var w: WKWebView?, ecran: UIViewController?, lit = false, cachee = false, tour = 0
  init(_ e: Ecran) { self.e = e }
  private static func suivante(_ u: URL?) -> URL? {
    let s = u?.absoluteString ?? ""; if s.contains("/stats") { return nil }
    return URL(string: site + (s.contains("collection_sealed") ? pages[3] : s.contains("collection_cards") ? pages[2] : pages[1]))
  }
  private func page() -> WKWebView { let v = WKWebView(frame: UIScreen.main.bounds); v.navigationDelegate = self; w = v; v.load(URLRequest(url: URL(string: Self.site + Self.pages[0])!)); return v }

  func ouvrir() {
    let c = UIViewController(); c.view = page(); c.title = "ZebraDex"; ecran = c
    c.navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.fermer() })
    c.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Importer", primaryAction: UIAction { [weak self] _ in self?.ecran?.title = "Lecture…"; self?.lit = true; self?.lire() })
    let n = UINavigationController(rootViewController: c); n.presentationController?.delegate = self; e?.present(n, animated: true)
  }
  /// sans rien ouvrir : une page invisible, dans la fenêtre (sinon iOS n'y fait rien tourner), 75 s au plus
  func relire() {
    cachee = true; lit = true; let v = page(); v.alpha = 0.01; v.isUserInteractionEnabled = false; v.accessibilityElementsHidden = true; e?.view.insertSubview(v, at: 0)
    DispatchQueue.main.asyncAfter(deadline: .now() + 75) { [weak self] in guard let self, self.w != nil else { return }; self.rendre("{\"error\":\"délai dépassé\"}"); self.fermer() }
  }
  func fermer() { w?.navigationDelegate = nil; w?.removeFromSuperview(); w = nil; ecran?.dismiss(animated: true); ecran = nil }
  func presentationControllerDidDismiss(_ p: UIPresentationController) { fermer() }

  func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
    guard lit else { return }; tour += 1; let t = tour
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in if self?.tour == t { self?.lire() } }
  }
  private func lire() {
    guard let w, let u = Bundle.main.url(forResource: "zb", withExtension: "js", subdirectory: "web"), let s = try? String(contentsOf: u, encoding: .utf8) else { return }
    w.evaluateJavaScript(s) { [weak self] r, _ in
      guard let self, self.w != nil else { return }; let j = r as? String; self.rendre(j)
      if j?.contains("login\":true") == true && self.cachee { self.fermer(); return }
      if let n = Self.suivante(self.w?.url) { self.w?.load(URLRequest(url: n)) } else { self.fermer() }
    }
  }
  private func rendre(_ j: String?) { e?.js("window.soldeZb&&window.soldeZb(\(j.map(Ecran.cite) ?? "null"))") }
}

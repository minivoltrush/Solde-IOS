/* Le réseau de l'app. La page n'en a aucun (politique de contenu) : tout passe ici, vers une liste fermée d'adresses.
   Cours (Yahoo), versions (GitHub), change (BCE via Frankfurter), ISIN (OpenFIGI), inflation (Insee) ; Claude, avec la clé du trousseau ;
   logos des banques si l'option est active. */
import UIKit

final class Reseau: NSObject, URLSessionTaskDelegate {
  static let permis = ["https://query1.finance.yahoo.com/", "https://query2.finance.yahoo.com/", "https://api.github.com/repos/minivoltrush/", "https://api.frankfurter.dev/", "https://api.openfigi.com/", "https://bdm.insee.fr/"]
  static func permise(_ u: String) -> Bool { permis.contains { u.hasPrefix($0) } }

  private lazy var cours: URLSession = self.session(12, 25)
  private lazy var claude: URLSession = self.session(170, 175)
  private let images = URLSession(configuration: .ephemeral)
  private func session(_ t: TimeInterval, _ total: TimeInterval) -> URLSession {
    let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = t; c.timeoutIntervalForResource = total; c.httpCookieStorage = nil; c.urlCache = nil
    return URLSession(configuration: c, delegate: self, delegateQueue: nil)
  }
  /* une redirection ne sort pas de la liste, et n'emporte jamais la clé Claude ailleurs */
  func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest q: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(s !== claude && Self.permise(q.url?.absoluteString ?? "") ? q : nil)
  }

  func http(_ adresse: String, _ corps: String?) async -> (Int, String) {
    guard Self.permise(adresse), let u = URL(string: adresse) else { return (0, "hôte refusé") }
    var r = URLRequest(url: u); r.setValue(Yahoo.navigateur, forHTTPHeaderField: "User-Agent"); r.setValue("application/json, application/xml", forHTTPHeaderField: "Accept")
    if let corps { r.httpMethod = "POST"; r.httpBody = Data(corps.utf8); r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
    return await envoyer(cours, r)
  }
  func ia(_ corps: String) async -> (Int, String) {
    guard let k = Coffre.lire("ia") else { return (0, "aucune clé") }
    var r = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!); r.httpMethod = "POST"; r.httpBody = Data(corps.utf8)
    r.setValue("application/json", forHTTPHeaderField: "content-type"); r.setValue(String(decoding: k, as: UTF8.self), forHTTPHeaderField: "x-api-key"); r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
    return await envoyer(claude, r)
  }
  private func envoyer(_ s: URLSession, _ r: URLRequest) async -> (Int, String) {
    do { let (d, rep) = try await s.data(for: r); return ((rep as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: d, as: UTF8.self)) }
    catch { return (0, error.localizedDescription) }
  }

  /// icône du site d'une banque, en PNG (128 px au plus) ; vide si aucune n'est nette
  func logo(_ dom: String) async -> String {
    let L = ["https://\(dom)/apple-touch-icon.png", "https://www.\(dom)/apple-touch-icon.png", "https://www.\(dom)/apple-touch-icon-precomposed.png", "https://www.google.com/s2/favicons?domain=\(dom)&sz=128", "https://www.google.com/s2/favicons?domain=www.\(dom)&sz=128", "https://icon.horse/icon/\(dom)", "https://icons.duckduckgo.com/ip3/\(dom).ico", "https://icons.duckduckgo.com/ip3/www.\(dom).ico"]
    for a in L {
      guard let u = URL(string: a) else { continue }; var r = URLRequest(url: u); r.timeoutInterval = 8; r.setValue(Yahoo.navigateur, forHTTPHeaderField: "User-Agent")
      guard let (d, rep) = try? await images.data(for: r), (rep as? HTTPURLResponse)?.statusCode == 200, d.count < 600_000, let i = UIImage(data: d)?.cgImage, i.width >= 32 else { continue }
      let k = min(1, 128 / CGFloat(i.width)), t = CGSize(width: CGFloat(i.width) * k, height: max(1, CGFloat(i.height) * k)), f = UIGraphicsImageRendererFormat(); f.scale = 1
      let p = UIGraphicsImageRenderer(size: t, format: f).pngData { _ in UIImage(cgImage: i).draw(in: CGRect(origin: .zero, size: t)) }
      return "data:image/png;base64," + p.base64EncodedString()
    }
    return ""
  }
}

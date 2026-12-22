/* Commun · cours de Bourse lus hors de l'app (widgets, alertes, récap du vendredi). Yahoo Finance seulement.
   Même règle de la veille que E.yahooQuote (solde/src/calc/bourse.js) et WidgetKit.chart (Java) : l'app et le widget donnent la même variation du jour. */
import Foundation

struct Cours: Codable { var price: Double, prev: Double, series: [Double], t: Double }

enum Yahoo {
  static let navigateur = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
  private static let session: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 9; c.timeoutIntervalForResource = 20; return URLSession(configuration: c) }()

  static func lire(_ sym: String, _ q: String) async -> [String: Any]? {
    guard let e = sym.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-_")),
          let u = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/" + e + q) else { return nil }
    var r = URLRequest(url: u); r.setValue(navigateur, forHTTPHeaderField: "User-Agent")
    guard let (d, rep) = try? await session.data(for: r), (rep as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return resultat(d)
  }
  static func resultat(_ d: Data) -> [String: Any]? {
    guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let c = o["chart"] as? [String: Any], let L = c["result"] as? [[String: Any]] else { return nil }
    return L.first
  }
  private static func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
  /// clôtures (nil : jour sans cours) et leurs heures
  private static func points(_ r: [String: Any]) -> (t: [Double], c: [Double?]) {
    let q = ((r["indicators"] as? [String: Any])?["quote"] as? [[String: Any]])?.first
    let c = (q?["close"] as? [Any] ?? []).map { num($0) }, t = (r["timestamp"] as? [Any] ?? []).map { num($0) ?? 0 }
    return (t, c)
  }

  static func cours(_ sym: String) async -> Cours? {
    guard let r = await lire(sym, "?range=1mo&interval=1d") else { return nil }
    let j = await lire(sym, "?range=1d&interval=1d"); return cours(mois: r, jour: j, maintenant: Date().timeIntervalSince1970 * 1000)
  }
  static func cours(mois r: [String: Any], jour: [String: Any]?, maintenant: Double) -> Cours? {
    let m = r["meta"] as? [String: Any] ?? [:], (t, c) = points(r), s = c.compactMap { $0 }
    guard var prix = num(m["regularMarketPrice"]) ?? s.last else { return nil }
    let off = num(m["gmtoffset"]) ?? 0, jourDe = { (x: Double) in floor((x + off) / 86400) }, dernier = jourDe(num(m["regularMarketTime"]) ?? t.last ?? 0)
    /* à défaut de mieux : dernière clôture d'un jour antérieur à la dernière cotation, en jour de la place */
    var veille: Double? = nil
    for k in stride(from: min(t.count, c.count) - 1, through: 0, by: -1) { if let v = c[k], jourDe(t[k]) < dernier { veille = v; break } }
    var prev = veille ?? num(m["previousClose"]) ?? num(m["chartPreviousClose"]) ?? prix
    /* la clôture précédente que Yahoo donne pour la séance du jour */
    if let d = jour?["meta"] as? [String: Any], let p = num(d["previousClose"]) ?? num(d["chartPreviousClose"]), p > 0 { prev = p; prix = num(d["regularMarketPrice"]) ?? prix }
    return Cours(price: prix, prev: prev, series: s, t: maintenant)
  }
  /// la clôture du dernier jour de cotation avant lundi, et le dernier cours ; nil si illisible (même règle que WrapReceiver.closes)
  static func semaine(_ sym: String, lundi: Int) async -> (Double, Double)? {
    guard let r = await lire(sym, "?range=1mo&interval=1d") else { return nil }; return semaine(r, lundi: lundi)
  }
  static func semaine(_ r: [String: Any], lundi: Int) -> (Double, Double)? {
    let m = r["meta"] as? [String: Any] ?? [:], (t, c) = points(r), off = num(m["gmtoffset"]) ?? 0
    var ref: Double? = nil, der: Double? = nil
    for k in 0..<min(t.count, c.count) { guard let v = c[k] else { continue }; der = v; if floor((t[k] + off) / 86400) < Double(lundi) { ref = v } }
    guard let a = ref, a > 0, let b = num(m["regularMarketPrice"]) ?? der else { return nil }
    return (a, b)
  }
  /// en séance : du lundi au vendredi, 8 h 45 à 22 h 15 (Paris, puis New York jusqu'à sa clôture)
  static func seance(_ d: Date) -> Bool {
    let k = Calendar.current.dateComponents([.weekday, .hour, .minute], from: d), m = (k.hour ?? 0) * 60 + (k.minute ?? 0)
    return k.weekday != 1 && k.weekday != 7 && m >= 525 && m <= 1335
  }
}

/* Jours entiers depuis 1970, comme dans l'app (E.toDay) */
enum Jour {
  static func de(_ d: Date, _ cal: Calendar = .current) -> Int {
    let c = cal.dateComponents([.year, .month, .day], from: d); var g = Calendar(identifier: .gregorian); g.timeZone = TimeZone(identifier: "UTC")!
    return Int((g.date(from: c)!.timeIntervalSince1970 / 86400).rounded(.down))
  }
  static func lundi(_ i: Int) -> Int { i - (i + 3) % 7 }
}

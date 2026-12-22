/* Commun à l'app et aux widgets · le dossier partagé (App Group) : résumé des widgets, réglages des notifications, file des soldes tapés.
   Aucun secret ici (ils sont dans le trousseau, Coffre.swift) et pas les données complètes de Solde (Reserve.swift, dans l'app seule). */
import Foundation

enum Groupe {
  /// AltStore et SideStore renomment le groupe en signant l'app et écrivent le vrai nom dans ALTAppGroups.
  static let nom: String = {
    if let a = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String], let g = a.first { return g }
    return "group.io.github.minivoltrush.solde"
  }()
  static let prefs: UserDefaults = UserDefaults(suiteName: nom) ?? .standard
  static let dossier: URL = {
    let f = FileManager.default
    if let u = f.containerURL(forSecurityApplicationGroupIdentifier: nom) { return u }
    /* groupe refusé à la signature : l'app marche, les widgets restent vides */
    let u = f.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? f.createDirectory(at: u, withIntermediateDirectories: true); return u
  }()

  static func ecrire(_ d: Data, _ fichier: String) {
    try? d.write(to: dossier.appendingPathComponent(fichier), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }
  static func lire(_ fichier: String) -> Data? { try? Data(contentsOf: dossier.appendingPathComponent(fichier)) }

  /* ---------- soldes tapés hors de l'app : notification (« n »), Siri et raccourcis (« q ») ----------
     Enregistrés à la prochaine ouverture (pont replyPull, puis E.replyGroups et E.fromReply). */
  private static let verrou = NSLock()
  static func empiler(_ id: String, _ centimes: Int, _ source: String) {
    verrou.lock(); defer { verrou.unlock() }
    var q = file(); q.append(["id": id, "a": centimes, "t": Int(Date().timeIntervalSince1970 * 1000), "s": source])
    if let d = try? JSONSerialization.data(withJSONObject: q) { prefs.set(String(decoding: d, as: UTF8.self), forKey: "replies") }
  }
  static func depiler() -> String {
    verrou.lock(); defer { verrou.unlock() }
    let s = prefs.string(forKey: "replies") ?? "[]"; prefs.set("[]", forKey: "replies"); return s
  }
  private static func file() -> [[String: Any]] { liste("replies") }
  /// une liste JSON gardée dans les réglages partagés
  static func liste(_ k: String) -> [[String: Any]] {
    guard let s = prefs.string(forKey: k), let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [[String: Any]] else { return [] }
    return o
  }

  struct Banque: Hashable { let id: String, nom: String }
  /// les banques proposées à la saisie rapide (pont setQuick)
  static func banques() -> [Banque] {
    guard let s = prefs.string(forKey: "quick"), let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any], let L = o["banks"] as? [[String: Any]] else { return [] }
    return L.compactMap { b in (b["id"] as? String).map { Banque(id: $0, nom: b["n"] as? String ?? "") } }
  }
}

/* Ouvrir l'app sur un écran : widgets (solde://action/…), raccourcis de l'icône, notifications. Liste blanche : n'importe quelle app
   peut ouvrir une adresse solde://. */
enum Action {
  static func permise(_ a: String) -> Bool { a.range(of: "^(update|recap|week|bilan|invest|savings|patri|wrap|line:[A-Za-z0-9.=^_-]{1,30})$", options: .regularExpression) != nil }
  static func adresse(_ a: String) -> URL { URL(string: "solde://action/" + (a.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")) ?? URL(string: "solde://action/")! }
  static func de(_ u: URL) -> String? {
    guard u.scheme == "solde", u.host == "action" else { return nil }
    let a = String(u.path.dropFirst()); return permise(a) ? a : nil
  }
}

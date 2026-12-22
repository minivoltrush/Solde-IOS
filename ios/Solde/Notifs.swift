/* Notifications locales. iOS ne laisse pas l'app écrire le texte au moment d'envoyer : chaque jour du plan (fullPlan, solde/src/ui/android/notifications.js)
   est posé d'avance, 50 jours au plus (iOS en garde 64), et tout est refait à chaque changement. Un message par jour, aucun s'il n'y a rien à dire.
   Saisie depuis la notification : un bouton par compte avec champ de texte, au plus 3 boutons, sinon « Mettre à jour ». */
import UIKit
import UserNotifications

final class Notifs: NSObject, UNUserNotificationCenterDelegate {
  private let c = UNUserNotificationCenter.current(), p = Groupe.prefs
  private(set) var autorise = false
  var agir: (String) -> Void = { _ in }
  static let JOURS = 50, RECAP = "recap-semaine"

  override init() { super.init(); c.delegate = self }

  /* ---------- autorisation ---------- */
  func relire(_ fin: (() -> Void)? = nil) { c.getNotificationSettings { s in let a = [.authorized, .provisional, .ephemeral].contains(s.authorizationStatus); DispatchQueue.main.async { self.autorise = a; fin?() } } }
  /// demandée une fois par iOS ; refusée, il faut passer par les réglages de l'iPhone
  func demander(_ fin: @escaping () -> Void) {
    c.getNotificationSettings { s in
      if s.authorizationStatus == .notDetermined { self.c.requestAuthorization(options: [.alert, .sound]) { _, _ in self.relire { self.refaire(); fin() } } }
      else { DispatchQueue.main.async { if s.authorizationStatus == .denied, let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) }; fin() } }
    }
  }

  /* ---------- le plan ---------- */
  private struct Reglage: Codable, Equatable { var plan: String, on: Bool, h: Int, m: Int, lundi: Bool, jour: Int, reply: String }
  private var pose: Reglage?
  func plan(_ plan: String, _ on: Bool, _ h: Int, _ m: Int, _ lundi: Bool) {
    p.set(plan, forKey: "plan"); p.set(on, forKey: "on"); p.set(h, forKey: "h"); p.set(m, forKey: "m"); p.set(lundi, forKey: "lundi"); refaire()
  }
  func refaire() {
    let r = Reglage(plan: p.string(forKey: "plan") ?? "[]", on: p.bool(forKey: "on"), h: p.integer(forKey: "h"), m: p.integer(forKey: "m"), lundi: p.bool(forKey: "lundi"), jour: Jour.de(Date()), reply: p.string(forKey: "reply") ?? "[]")
    guard autorise, r != pose else { return }; pose = r
    let A = r.on ? Notifs.aPoser(Groupe.liste("plan"), h: r.h, m: r.m, lundi: r.lundi, maintenant: Date()) : []
    categories()
    c.getPendingNotificationRequests { L in
      self.c.removePendingNotificationRequests(withIdentifiers: L.map(\.identifier).filter { $0.hasPrefix("jour-") })
      for x in A { self.c.add(UNNotificationRequest(identifier: "jour-" + x.id, content: self.contenu(x.t, x.b, x.x, x.bt), trigger: UNCalendarNotificationTrigger(dateMatching: x.quand, repeats: false))) }
    }
  }
  struct Poser: Equatable { let id: String, quand: DateComponents, t: String, b: String, x: String, bt: String }
  /// les notifications à poser : jours à venir qui ont quelque chose à dire, puis un dernier rappel si l'app n'est plus ouverte
  static func aPoser(_ plan: [[String: Any]], h: Int, m: Int, lundi: Bool, maintenant: Date, cal: Calendar = .current) -> [Poser] {
    var R: [Poser] = []; let t = Jour.de(maintenant, cal), k = cal.dateComponents([.hour, .minute], from: maintenant), passe = (k.hour ?? 0) * 60 + (k.minute ?? 0) >= h * 60 + m
    var dernier: Int?
    for o in plan {
      guard let d = o["d"] as? String, let i = jour(d) else { continue }
      if i < t || (i == t && passe) { continue }; dernier = i
      let ti = o["t"] as? String ?? ""; if ti.isEmpty || (lundi && (i + 3) % 7 != 0) || R.count >= JOURS { continue }
      R.append(Poser(id: d, quand: heure(i, h, m), t: ti, b: o["b"] as? String ?? "", x: o["x"] as? String ?? (ti.hasPrefix("🧾") ? "recap" : ""), bt: o["bt"] as? String ?? ""))
    }
    if let f = dernier { let i = R.count >= JOURS ? (jour(R.last!.id) ?? f) + 1 : f + 1; R.append(Poser(id: "fin", quand: heure(i, h, m), t: "Solde", b: "Ouvrez Solde pour actualiser votre reste à vivre.", x: "", bt: "")) }
    return R
  }
  static func jour(_ iso: String) -> Int? {
    let a = iso.split(separator: "-").compactMap { Int($0) }; guard a.count == 3 else { return nil }
    var g = Calendar(identifier: .gregorian); g.timeZone = TimeZone(identifier: "UTC")!
    return g.date(from: DateComponents(year: a[0], month: a[1], day: a[2])).map { Int(($0.timeIntervalSince1970 / 86400).rounded(.down)) }
  }
  private static func heure(_ i: Int, _ h: Int, _ m: Int) -> DateComponents {
    var g = Calendar(identifier: .gregorian); g.timeZone = TimeZone(identifier: "UTC")!
    var k = g.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(i) * 86400)); k.hour = h; k.minute = m; return k
  }

  private func contenu(_ t: String, _ b: String, _ x: String, _ bt: String, faits: [String] = []) -> UNMutableNotificationContent {
    let n = UNMutableNotificationContent(); n.title = t; n.body = b; n.sound = .default; n.threadIdentifier = "reste"
    n.categoryIdentifier = bt == "week" ? "jour-semaine" : faits.isEmpty ? "jour" : "jour-reste"; n.userInfo = ["x": x, "bt": bt]; return n
  }
  /// boutons : « Fixer la semaine » s'il le faut, puis un par compte s'ils tiennent tous, sinon « Mettre à jour »
  private func categories(faits: [String] = []) {
    let B = Groupe.liste("reply").compactMap { o in (o["id"] as? String).map { ($0, o["n"] as? String ?? "") } }
    let maj = UNNotificationAction(identifier: "update", title: "Mettre à jour", options: .foreground), sem = UNNotificationAction(identifier: "week", title: "Fixer la semaine", options: .foreground)
    func cat(_ id: String, _ avant: [UNNotificationAction], _ F: [String]) -> UNNotificationCategory {
      let R = B.filter { !F.contains($0.0) }
      let A: [UNNotificationAction] = !B.isEmpty && avant.count + B.count <= 3 ? R.map { UNTextInputNotificationAction(identifier: "banque:" + $0.0, title: $0.1, options: .authenticationRequired, textInputButtonTitle: "Valider", textInputPlaceholder: "Solde \($0.1), en €") } : [maj]
      return UNNotificationCategory(identifier: id, actions: avant + A, intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: "Votre reste à vivre du jour est prêt.")
    }
    c.setNotificationCategories([cat("jour", [], []), cat("jour-semaine", [sem], []), cat("jour-reste", [], faits),
      UNNotificationCategory(identifier: "bourse", actions: [], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: "Votre semaine en Bourse est prête.")])
  }
  func reponse(_ j: String) { p.set(j, forKey: "reply"); refaire() }

  func montrer(_ t: String, _ b: String, _ x: String = "", _ bt: String = "", id: String = "essai") {
    let k = contenu(t, b, x, bt); if id != "essai" { k.categoryIdentifier = "alerte" }
    categories(); c.add(UNNotificationRequest(identifier: id, content: k, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
  }

  /* ---------- Votre semaine en Bourse : le vendredi à 18 h 05 ----------
     Posée sans chiffre ; si iOS réveille l'app entre la clôture et 18 h 05 (Fond.swift), les chiffres y sont mis. */
  func recap(_ texte: String? = nil) {
    c.removePendingNotificationRequests(withIdentifiers: [Notifs.RECAP])
    guard autorise, let w = Resume.lire()?.wk, w.on, !(w.lines ?? []).isEmpty, let q = Notifs.vendredi(Date(), vu: w.seen ?? -1) else { return }
    let n = UNMutableNotificationContent(); n.title = "Votre semaine en Bourse"; n.body = texte ?? "Le récap de votre semaine est prêt. Touchez pour le voir."
    n.sound = .default; n.categoryIdentifier = "bourse"; n.userInfo = ["x": "wrap"]
    c.add(UNNotificationRequest(identifier: Notifs.RECAP, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: q, repeats: false)))
  }
  /// prochain vendredi 18 h 05 ; le suivant si le récap de cette semaine a déjà été ouvert
  static func vendredi(_ d: Date, vu: Int, cal: Calendar = .current) -> DateComponents? {
    var i = Jour.de(d, cal); let k = cal.dateComponents([.hour, .minute], from: d), l = Jour.lundi(i), v = l + 4
    if i < v || (i == v && (k.hour ?? 0) * 60 + (k.minute ?? 0) < 1085) { i = vu >= l ? v + 7 : v } else { i = v + 7 }
    return heure(i, 18, 5)
  }

  /* ---------- réponses ---------- */
  func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
  func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    let u = r.notification.request.content.userInfo, a = r.actionIdentifier
    if let t = r as? UNTextInputNotificationResponse, a.hasPrefix("banque:") { await saisi(String(a.dropFirst(7)), t.userText); return }
    let x = a == "update" || a == "week" ? a : a == UNNotificationDefaultActionIdentifier ? u["x"] as? String ?? "" : ""
    if !x.isEmpty { await MainActor.run { self.agir(x) } }
  }
  /// le montant tapé rejoint la file ; une notification le confirme, avec les comptes qui restent
  private func saisi(_ id: String, _ texte: String) async {
    let nom = Groupe.liste("reply").first { $0["id"] as? String == id }?["n"] as? String ?? "", n: UNMutableNotificationContent
    let jour = Jour.de(Date()); var F = p.integer(forKey: "faitsJour") == jour ? p.dictionary(forKey: "faits") as? [String: String] ?? [:] : [:]
    if let v = Montant.centimes(texte) {
      Groupe.empiler(id, v, "n"); F[id] = nom + " " + Montant.eur(Double(v)); p.set(F, forKey: "faits"); p.set(jour, forKey: "faitsJour")
      n = contenu(F.count > 1 ? "Soldes saisis" : "Solde saisi", F.values.sorted().joined(separator: " · ") + "\nLe reste à vivre se recalcule à l'ouverture de Solde.", "", "", faits: Array(F.keys))
    } else { n = contenu("Montant non compris", "« \(texte.trimmingCharacters(in: .whitespaces)) » : exemple, 312,40", "", "", faits: Array(F.keys)); if F.isEmpty { n.categoryIdentifier = "jour" } }
    categories(faits: Array(F.keys)); n.sound = nil
    try? await c.add(UNNotificationRequest(identifier: "saisi", content: n, trigger: nil))
  }
  /// l'app est ouverte : la confirmation n'a plus lieu d'être
  func ouverte() { c.removeDeliveredNotifications(withIdentifiers: ["saisi"]); p.removeObject(forKey: "faits") }
}

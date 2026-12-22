/* Réveils en arrière-plan (BGAppRefreshTask) : alertes de cours, et chiffres du récap du vendredi. iOS choisit le moment, et peut ne pas
   le donner (économie d'énergie, app fermée d'un glissement) : rien d'essentiel n'en dépend. */
import BackgroundTasks
import Foundation

enum Fond {
  static let ID = "io.github.minivoltrush.solde.cours"
  static func declarer(_ n: Notifs) {
    BGTaskScheduler.shared.register(forTaskWithIdentifier: ID, using: .main) { t in
      prevoir(); let w = Task { await alertes(n); await recap(n); t.setTaskCompleted(success: !Task.isCancelled) }
      t.expirationHandler = { w.cancel() }
    }
  }
  static func prevoir() {
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: ID); let bourse = Resume.lire()?.wk?.on == true
    guard bourse || !Groupe.liste("alerts").isEmpty else { return }
    let r = BGAppRefreshTaskRequest(identifier: ID); r.earliestBeginDate = moment(Date(), bourse: bourse); try? BGTaskScheduler.shared.submit(r)
  }
  /// en séance, dans une heure ; le vendredi, 17 h 38 en plus (Paris ferme à 17 h 35)
  static func moment(_ d: Date, bourse: Bool, cal: Calendar = .current) -> Date {
    let h = d.addingTimeInterval(3600); guard bourse, cal.component(.weekday, from: d) == 6, let v = cal.date(bySettingHour: 17, minute: 38, second: 0, of: d), v > d else { return h }
    return min(h, v)
  }

  /* une alerte par titre et par jour au plus */
  static func alertes(_ n: Notifs) async {
    let j = Jour.de(Date()); var dit = Groupe.prefs.dictionary(forKey: "alertesDites") as? [String: Int] ?? [:]
    for o in Groupe.liste("alerts") {
      guard let s = o["sym"] as? String, dit[s] != j, let c = await Yahoo.cours(s) else { continue }
      let nom = o["name"] as? String ?? s, haut = (o["above"] as? NSNumber)?.doubleValue ?? 0, bas = (o["below"] as? NSNumber)?.doubleValue ?? 0
      guard let t = texte(nom, c.price, haut, bas) else { continue }
      dit[s] = j; n.montrer("Alerte de cours", t, "line:" + s, "", id: "alerte-" + s)
    }
    Groupe.prefs.set(dit.filter { $0.value == j }, forKey: "alertesDites")
  }
  static func texte(_ nom: String, _ prix: Double, _ haut: Double, _ bas: Double) -> String? {
    let f = { Montant.nombre($0, 2) }
    if haut > 0, prix >= haut { return "\(nom) au-dessus de \(f(haut)) (\(f(prix)))." }
    if bas > 0, prix <= bas { return "\(nom) sous \(f(bas)) (\(f(prix)))." }
    return nil
  }

  /* même calcul que WrapReceiver (Java) et E.bourseWeek quand la semaine n'a aucun ordre ; sinon, ou si un cours manque, aucun chiffre */
  static func recap(_ n: Notifs) async {
    let d = Date(), k = Calendar.current.dateComponents([.weekday, .hour, .minute], from: d), m = (k.hour ?? 0) * 60 + (k.minute ?? 0)
    guard k.weekday == 6, m >= 1055, m < 1085, let w = Resume.lire()?.wk, w.on, let L = w.lines, !L.isEmpty else { return }
    let l = Jour.lundi(Jour.de(d)); if (w.last ?? -1) >= l { return }
    var C: [String: (Double, Double)] = [:]
    for s in Set(L.map(\.id) + L.compactMap { ($0.fp ?? "").isEmpty ? nil : $0.fp }) { guard let c = await Yahoo.semaine(s, lundi: l) else { return }; C[s] = c }
    if let t = phrase(L, C, masque: w.hid == true) { await MainActor.run { n.recap(t) } }
  }
  static func phrase(_ L: [Resume.Titre], _ C: [String: (Double, Double)], masque: Bool) -> String? {
    var g = 0.0, base = 0.0, fort = 0.0, tete = ""
    for x in L {
      guard let p = C[x.id] else { return nil }; var a = 1.0, b = 1.0
      if let f = x.fp, !f.isEmpty { guard let c = C[f] else { return nil }; a = c.0 * (x.fk ?? 1); b = c.1 * (x.fk ?? 1) }
      let d = x.q * (p.1 * b - p.0 * a); g += d; base += x.q * p.0 * a; if tete.isEmpty || abs(d) > abs(fort) { fort = d; tete = x.name ?? x.id }
    }
    guard base > 0 else { return nil }
    let c = (g * 100).rounded(), pc = (g / base * 1000).rounded() / 10
    var t = (pc > 0 ? "+" : pc < 0 ? "−" : "") + Montant.nombre(abs(pc), 1) + " %" + (masque ? "" : " · " + (c == 0 ? Montant.eur(0) : Montant.signe(c)))
    if L.count > 1, fort != 0 { t += ". " + (fort > 0 ? "En tête : " : "Le plus lourd : ") + tete }
    return t + ". Touchez pour le récap."
  }
}

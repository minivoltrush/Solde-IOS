/* Commun · le résumé que l'app envoie aux widgets (widgetSnap, solde/src/ui/android/widgets.js) et les cours relus par le widget.
   L'app écrit widgets.json, le widget cours.json : jamais le même fichier des deux côtés. */
import Foundation

struct Resume: Codable {
  struct Rav: Codable { var v: Double; var perDay: Double?; var days: Int; var pay: String; var prog: Double?; var neg: Bool? }
  struct Etape: Codable { struct Ajout: Codable { var cr: Double, at: Double }; var at: Double, v: Double, w: Int; var nx: Ajout? }
  struct Sem: Codable { var c: [[Double]], sp: Double, bud: Double }
  struct Semaine: Codable { var tl: [Etape], end: Double, mon: Double, sv: String, svT: Double, wk: [Sem] }
  struct Ligne: Codable { var id: String, name: String; var env: String?, col: String?, bank: String?; var qty: Double, price: Double; var prev: Double?; var cur: String?; var fx: Double?; var manual: Bool?; var ve: Double?, ce: Double?; var series: [Double]?; var t: Double? }
  struct Part: Codable { var id: String, qty: Double }
  struct Compte: Codable { var id: String, name: String; var col: String?, kind: String?; var v: Double; var b: Double?, fixed: Double?; var lines: [Part]?; var extra: String? }
  struct Tranche: Codable { var l: String, v: Double, c: String }
  struct Patri: Codable { var v: Double, parts: [Tranche] }
  struct Titre: Codable { var id: String, q: Double; var name: String?, fp: String?; var fk: Double? }
  struct Recap: Codable { var on: Bool; var hid: Bool?; var last: Int?, seen: Int?; var lines: [Titre]? }

  var hide: Bool?; var rav: Rav?; var week: Semaine?; var lines: [Ligne]?; var accts: [Compte]?; var patri: Patri?; var wk: Recap?

  static func lire() -> Resume? { Groupe.lire("widgets.json").flatMap { try? JSONDecoder().decode(Resume.self, from: $0) } }

  /// pose les cours plus récents que ceux du résumé, et recalcule la valeur des lignes et des comptes de Bourse
  func avec(_ C: [String: Cours]) -> Resume {
    var r = self; guard var L = lines else { return r }
    for k in L.indices where L[k].manual != true {
      guard let c = C[L[k].id], c.t > (L[k].t ?? 0) else { continue }
      L[k].price = c.price; L[k].prev = c.prev; L[k].series = c.series; L[k].t = c.t
      if let d = L[k].cur, d != "EUR", let f = C[d + "EUR=X"] { L[k].fx = f.price }
      L[k].ve = c.price * L[k].qty * (L[k].fx ?? 1)
    }
    r.lines = L; let par = Dictionary(L.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    r.accts = accts?.map { a in
      guard a.kind == "bourse", let P = a.lines, P.allSatisfy({ par[$0.id] != nil }) else { return a }
      var b = a; b.v = ((a.fixed ?? 0) + P.reduce(0) { $0 + $1.qty * par[$1.id]!.price * (par[$1.id]!.fx ?? 1) } * 100).rounded(); return b
    }
    return r
  }
}

enum CoursGardes {
  static func lire() -> [String: Cours] { Groupe.lire("cours.json").flatMap { try? JSONDecoder().decode([String: Cours].self, from: $0) } ?? [:] }
  /// relit les cours des lignes du résumé s'ils datent (10 minutes en séance, 3 heures sinon)
  static func relire(_ r: Resume, maintenant: Date = Date()) async -> [String: Cours] {
    var C = lire(); let t = maintenant.timeIntervalSince1970 * 1000, age: Double = Yahoo.seance(maintenant) ? 600_000 : 10_800_000
    var S = Set<String>(); for l in r.lines ?? [] where l.manual != true { S.insert(l.id); if let d = l.cur, d != "EUR" { S.insert(d + "EUR=X") } }
    let A = S.filter { t - (C[$0]?.t ?? 0) >= age }.sorted().prefix(24); if A.isEmpty { return C }
    await withTaskGroup(of: (String, Cours?).self) { g in
      for s in A { g.addTask { (s, await Yahoo.cours(s)) } }
      for await (s, c) in g { if let c { C[s] = c } }
    }
    C = C.filter { S.contains($0.key) }
    if let d = try? JSONEncoder().encode(C) { Groupe.ecrire(d, "cours.json") }
    return C
  }
}

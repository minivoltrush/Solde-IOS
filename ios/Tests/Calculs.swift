/* Les règles du code natif : montants tapés, jours de notification, cours, alertes, trousseau, réserve, page servie. */
import XCTest
@testable import Solde

final class Calculs: XCTestCase {
  let paris: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Paris")!; return c }()
  func le(_ s: String) -> Date { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = paris.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"; return f.date(from: s)! }

  func testMontantTape() {
    for (t, v) in [("312,40", 31240), ("1 243,18 €", 124318), ("1.243,18", 124318), ("1243.18", 124318), ("−12,5", -1250), ("-0,01", -1), ("0", 0)] { XCTAssertEqual(Montant.centimes(t), v, t) }
    for t in ["", "abc", "12,345", "1,2,3", "--4", "1e9"] { XCTAssertNil(Montant.centimes(t), t) }
    XCTAssertEqual(Montant.signe(-1250), "−12,50\u{a0}€"); XCTAssertEqual(Montant.eur(100, masque: true), "•••• €")
  }
  func testJours() {
    XCTAssertEqual(Jour.de(le("2026-12-05 00:10"), paris), Notifs.jour("2026-12-05")); XCTAssertEqual(Jour.de(le("2026-12-05 23:50"), paris), Notifs.jour("2026-12-05"))
    XCTAssertEqual(Jour.lundi(Notifs.jour("2026-12-06")!), Notifs.jour("2026-11-30"))
  }
  func testPlan() {
    let plan: [[String: Any]] = [["d": "2026-12-05", "t": "hier", "b": ""], ["d": "2026-12-06", "t": "dimanche", "b": "a", "x": "week", "bt": "week"], ["d": "2026-12-07", "t": "", "b": ""], ["d": "2026-12-08", "t": "🧾 Ticket", "b": "b"]]
    var A = Notifs.aPoser(plan, h: 19, m: 30, lundi: false, maintenant: le("2026-12-05 20:00"), cal: paris)
    XCTAssertEqual(A.map(\.id), ["2026-12-06", "2026-12-08", "fin"]); XCTAssertEqual(A[0].bt, "week"); XCTAssertEqual(A[1].x, "recap")
    XCTAssertEqual([A[2].quand.day, A[2].quand.hour, A[2].quand.minute], [9, 19, 30])
    A = Notifs.aPoser(plan, h: 19, m: 30, lundi: false, maintenant: le("2026-12-05 12:00"), cal: paris); XCTAssertEqual(A.first?.t, "hier")
    A = Notifs.aPoser(plan, h: 19, m: 30, lundi: true, maintenant: le("2026-12-05 12:00"), cal: paris); XCTAssertEqual(A.map(\.id), ["fin"])
    let long = (0..<60).map { ["d": String(format: "2027-%02d-%02d", $0 / 28 + 1, $0 % 28 + 1), "t": "x", "b": ""] }
    XCTAssertEqual(Notifs.aPoser(long, h: 9, m: 0, lundi: false, maintenant: le("2026-12-31 12:00"), cal: paris).count, Notifs.JOURS + 1)
    XCTAssertTrue(Notifs.aPoser([], h: 9, m: 0, lundi: false, maintenant: Date()).isEmpty)
  }
  func testVendredi() {
    let v = { (d: String, vu: Int) in Notifs.vendredi(self.le(d), vu: vu, cal: self.paris)?.day }
    let l = Notifs.jour("2026-12-07")!
    XCTAssertEqual(v("2026-12-09 10:00", -1), 11); XCTAssertEqual(v("2026-12-11 18:04", -1), 11); XCTAssertEqual(v("2026-12-11 18:05", -1), 18); XCTAssertEqual(v("2026-12-11 10:00", l), 18); XCTAssertEqual(v("2026-12-12 10:00", -1), 18)
  }
  /* même règle que E.yahooQuote : la veille est la dernière clôture d'un jour antérieur à la cotation */
  func testVeille() throws {
    let j = 86400, t0 = 1_796_000_400 / j * j + 8 * 3600
    let r: [String: Any] = ["meta": ["regularMarketPrice": 110, "gmtoffset": 3600, "regularMarketTime": t0 + 3 * j + 100], "timestamp": [t0, t0 + j, t0 + 2 * j, t0 + 3 * j], "indicators": ["quote": [["close": [100, 101, NSNull(), 109]]]]]
    let c = try XCTUnwrap(Yahoo.cours(mois: r, jour: nil, maintenant: 5)); XCTAssertEqual([c.price, c.prev, c.t], [110, 101, 5]); XCTAssertEqual(c.series, [100, 101, 109])
    XCTAssertEqual(Yahoo.cours(mois: r, jour: ["meta": ["previousClose": 104, "regularMarketPrice": 111]], maintenant: 5)?.prev, 104)
    let s = try XCTUnwrap(Yahoo.semaine(r, lundi: t0 / j + 1)); XCTAssertEqual([s.0, s.1], [100, 110]); XCTAssertNil(Yahoo.semaine(r, lundi: t0 / j))
  }
  func testAlerteEtRecap() {
    XCTAssertEqual(Fond.texte("Monde", 505, 500, 0), "Monde au-dessus de 500,00 (505,00)."); XCTAssertNil(Fond.texte("Monde", 499, 500, 400)); XCTAssertEqual(Fond.texte("Monde", 399, 500, 400), "Monde sous 400,00 (399,00).")
    let L = [Resume.Titre(id: "A", q: 10, name: "Monde"), Resume.Titre(id: "B", q: 1, name: "Dollar", fp: "USDEUR=X", fk: 1)]
    XCTAssertEqual(Fond.phrase(L, ["A": (100, 102), "B": (100, 100), "USDEUR=X": (0.9, 0.9)], masque: false), "+1,8 % · +20,00\u{a0}€. En tête : Monde. Touchez pour le récap.")
    XCTAssertNil(Fond.phrase(L, ["A": (100, 102)], masque: false)); XCTAssertFalse(Fond.phrase(L, ["A": (100, 102), "B": (1, 1), "USDEUR=X": (1, 1)], masque: true)!.contains("€"))
    XCTAssertEqual(Fond.moment(le("2026-12-11 17:00"), bourse: true, cal: paris), le("2026-12-11 17:38")); XCTAssertEqual(Fond.moment(le("2026-12-10 17:00"), bourse: true, cal: paris), le("2026-12-10 18:00"))
  }
  func testCoursPosesSurLeResume() throws {
    let j = #"{"hide":false,"lines":[{"id":"X","name":"X","qty":2,"price":10,"prev":9,"cur":"USD","fx":0.9,"ve":18,"ce":10,"series":[1,2],"t":1}],"accts":[{"id":"i:a","name":"PEA","kind":"bourse","v":1,"b":null,"fixed":5,"lines":[{"id":"X","qty":2}],"extra":""}],"inconnu":[1]}"#
    let r = try JSONDecoder().decode(Resume.self, from: Data(j.utf8)).avec(["X": Cours(price: 20, prev: 10, series: [1, 20], t: 2), "USDEUR=X": Cours(price: 0.5, prev: 1, series: [], t: 2)])
    XCTAssertEqual(r.lines?[0].ve, 20); XCTAssertEqual(r.accts?[0].v, 2005)  /* fixe en centimes : 5 + 2 × 20 × 0,5 € */
  }
  func testActions() {
    XCTAssertEqual(Action.de(URL(string: "solde://action/update")!), "update"); XCTAssertEqual(Action.de(Action.adresse("line:CW8.PA")), "line:CW8.PA"); XCTAssertEqual(Action.de(Action.adresse("line:^FCHI")), "line:^FCHI")
    for u in ["solde://action/reset", "solde://autre/update", "https://action/update", "solde://action/line:a'b"] { XCTAssertNil(URL(string: u).flatMap(Action.de), u) }
  }
  func testReseauFerme() {
    XCTAssertTrue(Reseau.permise("https://query1.finance.yahoo.com/v8/x")); for u in ["https://exemple.fr/", "http://query1.finance.yahoo.com/", "https://query1.finance.yahoo.com.exemple.fr/", "https://api.anthropic.com/v1/messages", "https://api.github.com/repos/autre/x"] { XCTAssertFalse(Reseau.permise(u), u) }
  }
  func testTrousseau() {
    XCTAssertTrue(Coffre.ecrire("essai", Data("sk-secret-1234".utf8))); XCTAssertEqual(Coffre.lire("essai"), Data("sk-secret-1234".utf8)); XCTAssertEqual(Coffre.indice("essai"), "…1234")
    Coffre.ecrire("essai", nil); XCTAssertNil(Coffre.lire("essai")); XCTAssertEqual(Coffre.indice("essai"), "")
  }
  func testReserve() throws {
    let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), r = Reserve(d)
    XCTAssertNil(r.lire(0)); r.ecrire("a", "1", 1); r.ecrire("b", "2", 2); r.ecrire("a", nil, 3); r.finir()
    let s = Reserve(d); XCTAssertEqual(s.lire(0)?["d"] as? [String: String], ["b": "2"]); XCTAssertNil(s.lire(3)); XCTAssertEqual(s.lire(4)?["envoyer"] as? Bool, true)
    try Data("cassé".utf8).write(to: d.appendingPathComponent("solde.json")); XCTAssertNil(Reserve(d).lire(0))
    XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: d.path).contains { $0.hasPrefix("solde-illisible-") })
  }
  func testFileDesSoldes() throws {
    _ = Groupe.depiler(); Groupe.empiler("b1", 31240, "n"); Groupe.empiler("b2", -5, "q")
    let q = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Groupe.depiler().utf8)) as? [[String: Any]]); XCTAssertEqual(q.map { $0["a"] as? Int }, [31240, -5]); XCTAssertEqual(Groupe.depiler(), "[]")
  }
  func testExport() throws {
    let a = try Export.garder("essai/..//x.json", Data("1".utf8)), b = try Export.garder("essai/..//x.json", Data("2".utf8)); defer { [a, b].forEach { try? FileManager.default.removeItem(at: $0) } }
    XCTAssertEqual(a.deletingLastPathComponent().lastPathComponent, "Documents"); XCTAssertNotEqual(a, b); XCTAssertEqual(try Data(contentsOf: a), Data("1".utf8))
  }
}

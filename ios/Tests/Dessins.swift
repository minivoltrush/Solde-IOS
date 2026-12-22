/* Chaque widget dessiné en image, avec des données fictives : joint au résultat des tests (captures de la compilation). */
import CoreText
import SwiftUI
import XCTest
@testable import Solde

@MainActor final class Dessins: XCTestCase {
  func testWidgets() throws {
    let u = Bundle(for: Dessins.self).url(forResource: "archivo-num", withExtension: "ttf")!; CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil)
    XCTAssertNotNil(UIFont(name: "Archivo-SemiBold", size: 20), "la police des montants")
    /* valeurs typées une par une : en une seule expression, le compilateur abandonne */
    let t = Date(timeIntervalSince1970: 1_796_900_400)
    let ms: Double = t.timeIntervalSince1970 * 1000
    let lun: Double = ms - 2 * 86_400_000 - 12 * 3_600_000
    let serie: [Double] = (0..<22).map { (i: Int) -> Double in let x = Double(i); let base: Double = 500 + x * 2; return base + 9 * sin(x) }
    let rav = Resume.Rav(v: 84235, perDay: 3240, days: 14, pay: "26 déc.", prog: 0.52, neg: false)
    let etape = Resume.Etape(at: 0, v: 9120, w: 0, nx: Resume.Etape.Ajout(cr: 2500, at: ms + 14 * 3_600_000))
    let cases: [[Double]] = [[2500, 1800], [2500, 4100], [2500, 900], [2500, 0], [2500, 0], [2500, 0], [2500, 0]]
    let semaine = Resume.Semaine(tl: [etape], end: ms + 9e8, mon: lun, sv: "9 déc.", svT: ms - 4e6, wk: [Resume.Sem(c: cases, sp: 6800, bud: 17500)])
    let ligne = Resume.Ligne(id: "A", name: "ETF Monde", env: "PEA", col: "#2236D9", bank: "Banque A", qty: 12, price: 542.18, prev: 538.4, cur: "EUR", ve: 6506.16, ce: 5400, series: serie)
    let compte = Resume.Compte(id: "i:a", name: "PEA", col: "#2236D9", kind: "bourse", v: 650616, b: 540000, fixed: 0, lines: [Resume.Part(id: "A", qty: 12)], extra: "Banque A")
    let tranches: [Resume.Tranche] = [Resume.Tranche(l: "Comptes", v: 210_000, c: "#101114"), Resume.Tranche(l: "Livrets", v: 1_570_384, c: "#0F7A36"), Resume.Tranche(l: "PEA", v: 650_616, c: "#2236D9")]
    let r = Resume(hide: false, rav: rav, week: semaine, lines: [ligne], accts: [compte], patri: Resume.Patri(v: 2_431_000, parts: tranches))
    let p = CGSize(width: 158, height: 158), g = CGSize(width: 338, height: 158)
    image("rav-petit", p, Teinte.bleu, VueRav(r: r, large: false)); image("rav-large", g, Teinte.bleu, VueRav(r: r, large: true))
    image("semaine-petit", p, Teinte.fond, VueSemaine(r: r, large: false, maintenant: t)); image("semaine-large", g, Teinte.fond, VueSemaine(r: r, large: true, maintenant: t))
    image("titre-petit", p, Teinte.fond, VueTitre(l: r.lines![0], masque: false)); image("titre-large", g, Teinte.fond, VueTitre(l: r.lines![0], masque: false))
    image("compte-petit", p, Teinte.fond, VueCompte(r: r, a: r.accts![0])); image("compte-large", g, Teinte.fond, VueCompte(r: r, a: r.accts![0]))
    image("patrimoine-petit", p, Teinte.fond, VuePatri(r: r, lignes: 3, large: false)); image("patrimoine-large", g, Teinte.fond, VuePatri(r: r, lignes: 6, large: true)); image("rapide", p, Teinte.encre, VueRapide())
    image("vide", p, Teinte.fond, VueSemaine(r: nil, large: false, maintenant: t))
  }
  private func image<V: View>(_ nom: String, _ t: CGSize, _ f: Color, _ v: V) {
    let i = ImageRenderer(content: v.padding(16).frame(width: t.width, height: t.height).background(f)); i.scale = 3
    guard let u = i.uiImage else { XCTFail(nom); return }; let a = XCTAttachment(image: u); a.name = "widget-" + nom; a.lifetime = .keepAlways; add(a)
  }
}

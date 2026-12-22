/* Les dessins des widgets, d'après WidgetKit.java (Solde-app) : mêmes chiffres, mêmes couleurs, mis en page par SwiftUI.
   Aucun calcul ici : tout vient du résumé de l'app (Resume.swift). */
import SwiftUI
import WidgetKit
#if TESTS
@testable import Solde
#endif

enum Teinte {
  static let encre = Color(hex: "#101114"), gris = Color(hex: "#575A63"), gris2 = Color(hex: "#8A8D96"), filet = Color(hex: "#E3E4E8"), fond = Color(hex: "#FDFDFC"), bleu = Color(hex: "#2236D9"), vert = Color(hex: "#0F7A36"), rouge = Color(hex: "#C8261B")
}
extension Color {
  init(hex: String?) {
    let s = (hex ?? "").dropFirst(), v = s.count == 6 ? UInt32(s, radix: 16) ?? 0x575A63 : 0x575A63
    self.init(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
  }
}
extension Font {
  /// les grands montants : Archivo condensé gras, comme dans l'app
  static func chiffre(_ t: CGFloat) -> Font { .custom("Archivo-SemiBold", fixedSize: t) }
}
struct Montants: View {
  let t: String, taille: CGFloat, c: Color
  var body: some View { Text(t).font(.chiffre(taille)).foregroundStyle(c).lineLimit(1).minimumScaleFactor(0.4) }
}
struct Vide: View { let t: String; var body: some View { Text(t).font(.system(size: 13)).foregroundStyle(Teinte.gris).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading) } }

/// courbe d'un mois de cours
struct Courbe: View {
  let s: [Double], c: Color
  var body: some View {
    GeometryReader { g in
      let mn = s.min() ?? 0, mx = s.max() ?? 1, h = max(mx - mn, 1e-9), P = s.enumerated().map { CGPoint(x: g.size.width * CGFloat($0.offset) / CGFloat(max(1, s.count - 1)), y: g.size.height * (1 - CGFloat(($0.element - mn) / h))) }
      if P.count > 1 {
        Path { p in p.addLines(P); p.addLine(to: CGPoint(x: g.size.width, y: g.size.height + 6)); p.addLine(to: CGPoint(x: 0, y: g.size.height + 6)); p.closeSubpath() }.fill(LinearGradient(colors: [c.opacity(0.2), c.opacity(0)], startPoint: .top, endPoint: .bottom))
        Path { p in p.addLines(P) }.stroke(c, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
      }
    }
  }
}

struct VueRav: View {
  let r: Resume?, large: Bool
  var body: some View {
    if let v = r?.rav {
      let m = r?.hide == true
      VStack(alignment: .leading, spacing: 0) {
        HStack { Text(large ? "Reste à vivre · paie le \(v.pay)" : "Reste à vivre").font(.system(size: 12.5)).foregroundStyle(Color(hex: "#DCE0FF")); Spacer(minLength: 4)
          if large, let p = v.perDay { Text(m ? "•• €/jour" : "≈ \(Montant.eur0(p)) par jour").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white) } }.lineLimit(1)
        Spacer(minLength: 2)
        Montants(t: Montant.eur(v.v, masque: m), taille: large ? 50 : 42, c: v.v < 0 ? Color(hex: "#FFB4AC") : .white)
        Spacer(minLength: 2)
        if !large { Text("paie le \(v.pay)").font(.system(size: 12)).foregroundStyle(Color(hex: "#DCE0FF")) }
        if let p = v.prog, p >= 0 {
          HStack(spacing: 8) {
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.25)); Capsule().fill(.white).frame(width: g.size.width * min(1, p)) } }.frame(height: 6)
            Text("J-\(v.days)").font(.system(size: 12)).foregroundStyle(Color(hex: "#DCE0FF"))
          }.padding(.top, 6)
        }
      }
    } else { Text("Ouvrez Solde").font(.system(size: 13)).foregroundStyle(.white) }
  }
}

/* « À dépenser cette semaine » : l'app a calculé la suite des montants ; ici on prend l'étape en cours.
   Un jour par case : bleu dépensé, rouge au-delà du montant du jour, pointillés à venir. */
struct VueSemaine: View {
  let r: Resume?, large: Bool, maintenant: Date
  var body: some View {
    if let k = r?.week, let e = VueSemaine.etape(k, maintenant), e.w < k.wk.count {
      let m = r?.hide == true, s = k.wk[e.w]
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 6) {
          Text(e.v < 0 ? "Budget dépassé" : large ? "À dépenser cette semaine" : "Cette semaine").foregroundStyle(Teinte.gris); Spacer(minLength: 2)
          if large, let n = e.nx { (Text("+" + Montant.eur(n.cr, masque: m)).foregroundColor(Teinte.vert).fontWeight(.semibold) + Text(VueSemaine.quand(n.at, maintenant)).foregroundColor(Teinte.gris)) }
        }.font(.system(size: 12)).lineLimit(1)
        Spacer(minLength: 2)
        Montants(t: Montant.eur(abs(e.v), masque: m), taille: large ? 48 : 40, c: e.v < 0 ? Teinte.rouge : Teinte.encre)
        Spacer(minLength: 4)
        HStack(spacing: 4) { ForEach(0..<7, id: \.self) { i in Case(d: i < s.c.count ? s.c[i] : [0, 0], futur: i > aujourdhui(k, e.w), jour: i == aujourdhui(k, e.w), l: ["L", "M", "M", "J", "V", "S", "D"][i]) } }
        if large {
          HStack { Text("\(Montant.eur0(s.sp, masque: m)) dépensés sur \(Montant.eur0(s.bud, masque: m))"); Spacer(minLength: 4); if maintenant.timeIntervalSince1970 * 1000 - k.svT > 36 * 3_600_000 { Text("soldes du \(k.sv)") } }
            .font(.system(size: 11.5)).foregroundStyle(Teinte.gris).lineLimit(1).padding(.top, 6)
        }
      }
    } else { Vide(t: r?.rav != nil && r?.week == nil ? "Montant par jour non réglé dans Solde" : "Ouvrez Solde") }
  }
  private func aujourdhui(_ k: Resume.Semaine, _ w: Int) -> Int { Int(((maintenant.timeIntervalSince1970 * 1000 - k.mon - (w == 1 ? 7 * 86_400_000 : 0) + 3_600_000) / 86_400_000).rounded(.down)) }
  static func etape(_ k: Resume.Semaine, _ d: Date) -> Resume.Etape? { let t = d.timeIntervalSince1970 * 1000; return t >= k.end ? nil : k.tl.last { $0.at <= t } }
  static func quand(_ at: Double, _ d: Date) -> String {
    let a = Date(timeIntervalSince1970: at / 1000), n = Jour.de(a) - Jour.de(d)
    return n <= 0 ? " à \(Calendar.current.component(.hour, from: a)) h" : n == 1 ? " demain" : " dans \(n) jours"
  }
  private struct Case: View {
    let d: [Double], futur: Bool, jour: Bool, l: String
    var body: some View {
      let cr = d.first ?? 0, sp = d.count > 1 ? d[1] : 0, mx = max(cr, sp, 1)
      VStack(spacing: 3) {
        GeometryReader { g in ZStack(alignment: .leading) {
          if sp > 0 { HStack(spacing: 0) { Teinte.bleu.frame(width: g.size.width * min(cr, sp) / mx); if sp > cr { Teinte.rouge } }.clipShape(RoundedRectangle(cornerRadius: 3)) }
          RoundedRectangle(cornerRadius: 3).strokeBorder(Color(hex: "#C9CBD2"), style: StrokeStyle(lineWidth: 1.2, dash: futur && sp == 0 ? [3, 2.5] : []))
        } }.frame(height: 10)
        Text(l).font(.system(size: 10, weight: jour ? .bold : .regular)).foregroundStyle(jour ? Teinte.encre : Teinte.gris2)
      }
    }
  }
}

struct VueTitre: View {
  let l: Resume.Ligne?, masque: Bool
  var body: some View {
    if let l {
      let p = l.prev ?? l.price, ch = p != 0 ? (l.price / p - 1) * 100 : 0, c = ch >= 0 ? Teinte.vert : Teinte.rouge
      VStack(alignment: .leading, spacing: 2) {
        Entete(c: l.col, t: l.name, s: [l.env ?? "", l.bank ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
        Montants(t: Montant.nombre(l.price, 2) + ((l.cur ?? "EUR") == "EUR" ? " €" : " " + l.cur!), taille: 30, c: Teinte.encre)
        HStack { Text((ch >= 0 ? "+" : "−") + Montant.nombre(abs(ch), 2) + " %").fontWeight(.semibold).foregroundStyle(c); Spacer(minLength: 4)
          if let v = l.ve, let b = l.ce { let g = ((v - b) * 100).rounded(); Text(Montant.signe(g, masque: masque)).foregroundStyle(g >= 0 ? Teinte.vert : Teinte.rouge) } }.font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
        Courbe(s: l.series ?? [], c: c).padding(.top, 4)
      }
    } else { Vide(t: "Aucun titre dans Solde") }
  }
}
struct Entete: View {
  let c: String?, t: String, s: String
  var body: some View {
    HStack(spacing: 8) { RoundedRectangle(cornerRadius: 2).fill(Color(hex: c)).frame(width: 4, height: 28)
      VStack(alignment: .leading, spacing: 0) { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Teinte.encre); if !s.isEmpty { Text(s).font(.system(size: 11)).foregroundStyle(Teinte.gris) } }.lineLimit(1) }
  }
}

struct VueCompte: View {
  let r: Resume?, a: Resume.Compte?
  var body: some View {
    if let a {
      let m = r?.hide == true, s = VueCompte.somme(a, r)
      VStack(alignment: .leading, spacing: 2) {
        Entete(c: a.col, t: a.name, s: a.extra ?? "")
        Montants(t: Montant.eur(a.v, masque: m), taille: 32, c: Teinte.encre)
        if let b = a.b { let g = a.v - b, p = b != 0 ? g / b * 100 : 0
          Text("\(Montant.signe(g, masque: m)) · \(p >= 0 ? "+" : "−")\(Montant.nombre(abs(p), 1)) %").font(.system(size: 12, weight: .semibold)).foregroundStyle(g >= 0 ? Teinte.vert : Teinte.rouge).lineLimit(1).minimumScaleFactor(0.7) }
        if s.count > 1 { Courbe(s: s, c: s.last! >= s.first! ? Teinte.vert : Teinte.rouge).padding(.top, 4) } else { Spacer(minLength: 0) }
      }
    } else { Vide(t: "Aucun compte dans Solde") }
  }
  /// courbe du mois : somme des cours de chaque ligne × quantité
  static func somme(_ a: Resume.Compte, _ r: Resume?) -> [Double] {
    guard let P = a.lines, !P.isEmpty else { return [] }; let L = P.compactMap { p in r?.lines?.first { $0.id == p.id }.map { (p.qty * ($0.fx ?? 1), $0.series ?? []) } }
    guard L.count == P.count, let n = L.map({ $0.1.count }).min(), n > 1 else { return [] }
    return (0..<n).map { i in L.reduce(0) { $0 + $1.0 * $1.1[$1.1.count - n + i] } }
  }
}

struct VuePatri: View {
  let r: Resume?, lignes: Int, large: Bool
  var body: some View {
    if let p = r?.patri {
      let m = r?.hide == true, tot = max(1, p.v)
      VStack(alignment: .leading, spacing: 4) {
        Text("Patrimoine").font(.system(size: 12)).foregroundStyle(Teinte.gris)
        Montants(t: Montant.eur0(p.v, masque: m), taille: 34, c: Teinte.encre)
        GeometryReader { g in HStack(spacing: 2) { ForEach(p.parts.indices, id: \.self) { i in Color(hex: p.parts[i].c).frame(width: max(1, (g.size.width - 2 * CGFloat(p.parts.count - 1)) * p.parts[i].v / tot)) } }.clipShape(Capsule()) }.frame(height: 12)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: large ? 2 : 1), alignment: .leading, spacing: 4) {
          ForEach(p.parts.indices.prefix(lignes), id: \.self) { i in
            HStack(spacing: 5) { RoundedRectangle(cornerRadius: 2).fill(Color(hex: p.parts[i].c)).frame(width: 8, height: 8); Text(p.parts[i].l).foregroundStyle(Teinte.encre); Spacer(minLength: 2); Text(m ? "••" : "\(Int((p.parts[i].v * 100 / tot).rounded())) %").foregroundStyle(Teinte.gris) }.font(.system(size: 11.5)).lineLimit(1)
          }
        }.padding(.top, 2)
        Spacer(minLength: 0)
      }
    } else { Vide(t: "Ouvrez Solde") }
  }
}
struct VueRapide: View {
  var body: some View { VStack(spacing: 6) { Image(systemName: "arrow.clockwise").font(.system(size: 40, weight: .bold)); Text("Mes soldes").font(.system(size: 14, weight: .semibold)) }.foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity) }
}

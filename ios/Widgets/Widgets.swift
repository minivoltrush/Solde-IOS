/* Les widgets de Solde. Ils lisent le résumé posé par l'app ; « un titre » et « un compte » relisent leurs cours eux-mêmes, quand iOS les réveille.
   Un toucher ouvre l'app au bon endroit (solde://action/…). */
import AppIntents
import SwiftUI
import WidgetKit

struct Etat: TimelineEntry { let date: Date, r: Resume?; var id: String? = nil }

/// widgets sans réglage : redessinés à chaque changement dans l'app, et aux étapes de la semaine (le montant du jour s'ajoute le matin)
struct Source: TimelineProvider {
  let etapes: Bool
  func placeholder(in c: Context) -> Etat { Etat(date: Date(), r: Resume.lire()) }
  func getSnapshot(in c: Context, completion: @escaping (Etat) -> Void) { completion(placeholder(in: c)) }
  func getTimeline(in c: Context, completion: @escaping (Timeline<Etat>) -> Void) {
    let r = Resume.lire(), d = Date(); var E = [Etat(date: d, r: r)]
    if etapes, let k = r?.week { for e in k.tl where e.at / 1000 > d.timeIntervalSince1970 { E.append(Etat(date: Date(timeIntervalSince1970: e.at / 1000), r: r)) }; let f = Date(timeIntervalSince1970: k.end / 1000); if f > d { E.append(Etat(date: f, r: r)) } }
    completion(Timeline(entries: E, policy: .never))
  }
}

/* ---------- widgets réglables : quel titre, quel compte ---------- */
struct TitreChoisi: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Titre"; static let defaultQuery = RequeteTitre()
  let id: String
  let nom: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(nom)") }
  static func tous() -> [TitreChoisi] { (Resume.lire()?.lines ?? []).map { TitreChoisi(id: $0.id, nom: $0.name) } }
  struct RequeteTitre: EntityQuery {
    func entities(for i: [String]) async throws -> [TitreChoisi] { tous().filter { i.contains($0.id) } }
    func suggestedEntities() async throws -> [TitreChoisi] { tous() }
    func defaultResult() async -> TitreChoisi? { tous().first }
  }
}
struct CompteChoisi: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Compte"; static let defaultQuery = RequeteCompte()
  let id: String
  let nom: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(nom)") }
  static func tous() -> [CompteChoisi] { (Resume.lire()?.accts ?? []).map { CompteChoisi(id: $0.id, nom: $0.name) } }
  struct RequeteCompte: EntityQuery {
    func entities(for i: [String]) async throws -> [CompteChoisi] { tous().filter { i.contains($0.id) } }
    func suggestedEntities() async throws -> [CompteChoisi] { tous() }
    func defaultResult() async -> CompteChoisi? { tous().first }
  }
}
struct ReglageTitre: WidgetConfigurationIntent { static let title: LocalizedStringResource = "Quel titre afficher ?"; @Parameter(title: "Titre") var titre: TitreChoisi? }
struct ReglageCompte: WidgetConfigurationIntent { static let title: LocalizedStringResource = "Quel compte afficher ?"; @Parameter(title: "Compte") var compte: CompteChoisi? }

private func avecCours(_ id: String?) async -> Timeline<Etat> {
  let d = Date(); guard let r = Resume.lire() else { return Timeline(entries: [Etat(date: d, r: nil)], policy: .never) }
  let C = await CoursGardes.relire(r, maintenant: d)
  return Timeline(entries: [Etat(date: d, r: r.avec(C), id: id)], policy: .after(d.addingTimeInterval(Yahoo.seance(d) ? 1800 : 10_800)))
}
struct SourceTitre: AppIntentTimelineProvider {
  func placeholder(in c: Context) -> Etat { Etat(date: Date(), r: Resume.lire()) }
  func snapshot(for i: ReglageTitre, in c: Context) async -> Etat { let r = Resume.lire(); return Etat(date: Date(), r: r?.avec(CoursGardes.lire()), id: i.titre?.id) }
  func timeline(for i: ReglageTitre, in c: Context) async -> Timeline<Etat> { await avecCours(i.titre?.id) }
}
struct SourceCompte: AppIntentTimelineProvider {
  func placeholder(in c: Context) -> Etat { Etat(date: Date(), r: Resume.lire()) }
  func snapshot(for i: ReglageCompte, in c: Context) async -> Etat { let r = Resume.lire(); return Etat(date: Date(), r: r?.avec(CoursGardes.lire()), id: i.compte?.id) }
  func timeline(for i: ReglageCompte, in c: Context) async -> Timeline<Etat> { await avecCours(i.compte?.id) }
}

/* ---------- les widgets ---------- */
struct WRav: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "rav", provider: Source(etapes: false)) { e in Rav(e: e) }
      .configurationDisplayName("Reste à vivre").description("Ce qu'il vous reste jusqu'à la paie.").supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
  }
  struct Rav: View {
    let e: Etat; @Environment(\.widgetFamily) var f
    var body: some View {
      let v = e.r?.rav, t = v.map { Montant.eur0($0.v, masque: e.r?.hide == true) } ?? "–"
      Group { switch f {
        case .accessoryInline: Text("Reste à vivre \(t)")
        case .accessoryRectangular: VStack(alignment: .leading, spacing: 0) { Text("Reste à vivre").font(.caption); Text(t).font(.chiffre(28)).minimumScaleFactor(0.6); if let v { Text("paie le \(v.pay)").font(.caption2) } }.frame(maxWidth: .infinity, alignment: .leading)
        default: VueRav(r: e.r, large: f != .systemSmall)
      } }.privacySensitive().containerBackground(Teinte.bleu, for: .widget)
    }
  }
}
struct WSemaine: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "semaine", provider: Source(etapes: true)) { e in Sem(e: e) }
      .configurationDisplayName("À dépenser cette semaine").description("Le budget de la semaine, jour par jour.").supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
  }
  struct Sem: View {
    let e: Etat; @Environment(\.widgetFamily) var f
    var body: some View {
      Group {
        if f == .accessoryRectangular {
          let s = e.r?.week.flatMap { VueSemaine.etape($0, e.date) }
          VStack(alignment: .leading, spacing: 0) { Text((s?.v ?? 0) < 0 ? "Budget dépassé" : "Cette semaine").font(.caption); Text(s.map { Montant.eur0(abs($0.v), masque: e.r?.hide == true) } ?? "–").font(.chiffre(28)).minimumScaleFactor(0.6) }.frame(maxWidth: .infinity, alignment: .leading)
        } else { VueSemaine(r: e.r, large: f != .systemSmall, maintenant: e.date) }
      }.privacySensitive().widgetURL(Action.adresse("week")).containerBackground(Teinte.fond, for: .widget)
    }
  }
}
struct WTitre: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "titre", intent: ReglageTitre.self, provider: SourceTitre()) { e in
      let l = e.r?.lines?.first { $0.id == e.id } ?? e.r?.lines?.first
      VueTitre(l: l, masque: e.r?.hide == true).privacySensitive().widgetURL(Action.adresse(l.map { "line:" + $0.id } ?? "invest")).containerBackground(Teinte.fond, for: .widget)
    }.configurationDisplayName("Un titre").description("Le cours et votre gain sur une ligne.").supportedFamilies([.systemSmall, .systemMedium])
  }
}
struct WCompte: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "compte", intent: ReglageCompte.self, provider: SourceCompte()) { e in
      let a = e.r?.accts?.first { $0.id == e.id } ?? e.r?.accts?.first
      VueCompte(r: e.r, a: a).privacySensitive().widgetURL(Action.adresse(a?.id.hasPrefix("s:") == true ? "savings" : "invest")).containerBackground(Teinte.fond, for: .widget)
    }.configurationDisplayName("Un compte").description("Un livret ou un compte de Bourse.").supportedFamilies([.systemSmall, .systemMedium])
  }
}
struct WPatri: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "patri", provider: Source(etapes: false)) { e in Pat(e: e) }
      .configurationDisplayName("Patrimoine").description("Le total et sa répartition.").supportedFamilies([.systemSmall, .systemMedium])
  }
  struct Pat: View { let e: Etat; @Environment(\.widgetFamily) var f
    var body: some View { VuePatri(r: e.r, lignes: f == .systemSmall ? 3 : 6, large: f != .systemSmall).privacySensitive().widgetURL(Action.adresse("patri")).containerBackground(Teinte.fond, for: .widget) } }
}
struct WRapide: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "rapide", provider: Source(etapes: false)) { _ in Rap() }
      .configurationDisplayName("Mise à jour rapide").description("Ouvre la feuille Mettre à jour.").supportedFamilies([.systemSmall, .accessoryCircular])
  }
  struct Rap: View { @Environment(\.widgetFamily) var f
    var body: some View { Group { if f == .accessoryCircular { ZStack { AccessoryWidgetBackground(); Image(systemName: "arrow.clockwise").font(.title2.bold()) } } else { VueRapide() } }.widgetURL(Action.adresse("update")).containerBackground(Teinte.encre, for: .widget) } }
}
/// Centre de contrôle, écran verrouillé et bouton Action (iOS 18)
@available(iOS 18.0, *) struct CMaj: ControlWidget {
  var body: some ControlWidgetConfiguration { StaticControlConfiguration(kind: "maj") { ControlWidgetButton(action: OuvrirMiseAJour()) { Label("Mes soldes", systemImage: "arrow.clockwise") } }.displayName("Mettre à jour Solde") }
}

@main struct Lot: WidgetBundle {
  var body: some Widget { WRav(); WSemaine(); WTitre(); WCompte(); WPatri(); WRapide(); if #available(iOS 18.0, *) { CMaj() } }
}

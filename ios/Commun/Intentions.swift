/* Commun · Siri, Raccourcis, bouton Action, Centre de contrôle : l'équivalent de la tuile d'Android.
   « Saisir un solde » demande le compte et le montant par-dessus l'app de la banque, sans ouvrir Solde ; le solde rejoint la même file
   que la notification. Aucun montant n'est lu à voix haute ni montré, sauf celui qui vient d'être tapé. */
import AppIntents
import Foundation

struct CompteBancaire: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Compte"
  static let defaultQuery = Requete()
  let id: String
  let nom: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(nom)") }
  struct Requete: EntityQuery {
    func entities(for ids: [String]) async throws -> [CompteBancaire] { Groupe.banques().filter { ids.contains($0.id) }.map { CompteBancaire(id: $0.id, nom: $0.nom) } }
    func suggestedEntities() async throws -> [CompteBancaire] { Groupe.banques().map { CompteBancaire(id: $0.id, nom: $0.nom) } }
    /// une seule banque : elle est prise d'office
    func defaultResult() async -> CompteBancaire? { let B = Groupe.banques(); return B.count == 1 ? CompteBancaire(id: B[0].id, nom: B[0].nom) : nil }
  }
}

struct SaisirSolde: AppIntent {
  static let title: LocalizedStringResource = "Saisir un solde"
  static let description = IntentDescription("Note le solde affiché par votre banque, sans ouvrir Solde.")
  static let openAppWhenRun = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  @Parameter(title: "Compte", requestValueDialog: "Quel compte ?") var compte: CompteBancaire
  @Parameter(title: "Solde", description: "En euros, comme dans l'app de votre banque", requestValueDialog: "Quel est son solde ?") var solde: Double
  static var parameterSummary: some ParameterSummary { Summary("Saisir \(\.$solde) sur \(\.$compte)") }

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard solde.isFinite, abs(solde) < 1_000_000_000 else { throw $solde.needsValueError("Ce montant n'est pas compris. Exemple : 312,40") }
    let c = Int((solde * 100).rounded()); Groupe.empiler(compte.id, c, "q")
    return .result(dialog: "\(compte.nom) : \(Montant.eur(Double(c))). Recalcul à l'ouverture de Solde.")
  }
}

/// ouvre l'app sur la feuille Mettre à jour (bouton du Centre de contrôle)
struct OuvrirMiseAJour: AppIntent {
  static let title: LocalizedStringResource = "Mettre à jour mes soldes"
  static let description = IntentDescription("Ouvre Solde sur la feuille Mettre à jour.")
  static let openAppWhenRun = true
  @MainActor func perform() async throws -> some IntentResult { Groupe.prefs.set("update", forKey: "action"); NotificationCenter.default.post(name: .soldeAction, object: nil); return .result() }
}
extension Notification.Name { static let soldeAction = Notification.Name("solde.action") }

/* Siri et l'app Raccourcis proposent « Saisir un solde » dès l'installation, sans rien régler. */
import AppIntents
import WidgetKit

struct RaccourcisSolde: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: SaisirSolde(), phrases: ["Saisir un solde dans \(.applicationName)", "Mettre à jour \(.applicationName)"], shortTitle: "Saisir un solde", systemImageName: "pencil")
  }
  static let shortcutTileColor: ShortcutTileColor = .blue
}
enum Widgets { static func redessiner() { WidgetCenter.shared.reloadAllTimelines() } }

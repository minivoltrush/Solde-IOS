/* Les données de l'app, gardées dans un fichier (Application Support), en double de localStorage : iOS peut vider le stockage d'une page,
   pas ce dossier. Compris dans la sauvegarde de l'iPhone. n compte les écritures : au lancement, le côté qui en a le plus fait foi (pont.js). */
import Foundation

final class Reserve {
  private struct Contenu: Codable { var n = 0; var d: [String: String] = [:] }
  private let fichier: URL, file = DispatchQueue(label: "solde.reserve")
  private var c = Contenu(), prevu = false

  init(_ dossier: URL? = nil) {
    let f = FileManager.default, u = dossier ?? f.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? f.createDirectory(at: u, withIntermediateDirectories: true); fichier = u.appendingPathComponent("solde.json")
    if let d = try? Data(contentsOf: fichier) {
      if let x = try? JSONDecoder().decode(Contenu.self, from: d) { c = x }
      /* illisible : mis de côté, jamais écrasé */
      else { try? f.moveItem(at: fichier, to: u.appendingPathComponent("solde-illisible-\(Int(Date().timeIntervalSince1970)).json")) }
    }
  }
  /// nil : localStorage est à jour ; d : à remettre dans localStorage ; envoyer : localStorage est en avance
  func lire(_ n: Int) -> [String: Any]? { file.sync { c.n > n ? ["n": c.n, "d": c.d] : c.n < n ? ["envoyer": true] : nil } }
  func ecrire(_ k: String, _ v: String?, _ n: Int) { file.async { self.c.d[k] = v; self.c.n = max(n, self.c.n); self.planifier() } }
  func tout(_ d: [String: String], _ n: Int) { file.async { self.c = Contenu(n: max(n, self.c.n), d: d); self.planifier() } }
  /// plusieurs écritures rapprochées : une seule sur le disque
  private func planifier() { if prevu { return }; prevu = true; file.asyncAfter(deadline: .now() + 0.25) { self.poser() } }
  private func poser() {
    guard prevu else { return }; prevu = false
    if let d = try? JSONEncoder().encode(c) { try? d.write(to: fichier, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
  }
  /// avant de passer en arrière-plan
  func finir() { file.sync { poser() } }
}

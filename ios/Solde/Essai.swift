/* Compilation d'essai seulement (DEBUG) : les tests d'interface posent un état fictif avant le lancement. Absent de l'app publiée. */
#if DEBUG
import Foundation
enum Essai {
  static func preparer(_ r: Reserve) {
    let v = ProcessInfo.processInfo.environment
    if v["SOLDE_VIDE"] != nil { r.tout([:], Int(Date().timeIntervalSince1970)) }
    if let s = v["SOLDE_ETAT"], let d = Data(base64Encoded: s) { r.tout(["solde.v2": String(decoding: d, as: UTF8.self)], Int(Date().timeIntervalSince1970)) }
  }
}
#endif

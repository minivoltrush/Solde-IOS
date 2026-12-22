/* Le trousseau : clé Claude et clé du miroir. Lisibles iPhone déverrouillé seulement, jamais copiées vers un autre appareil ni dans une
   sauvegarde. Aucune fonction ne rend une clé à la page : seulement ses quatre derniers caractères. */
import Foundation
import Security

enum Coffre {
  private static func base(_ k: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "solde", kSecAttrAccount as String: k] }
  static func lire(_ k: String) -> Data? {
    var q = base(k); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var r: CFTypeRef?; return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? r as? Data : nil
  }
  @discardableResult static func ecrire(_ k: String, _ v: Data?) -> Bool {
    SecItemDelete(base(k) as CFDictionary); guard let v else { return true }
    var q = base(k); q[kSecValueData as String] = v; q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
  }
  static func indice(_ k: String) -> String { guard let d = lire(k) else { return "" }; let s = String(decoding: d, as: UTF8.self); return s.isEmpty ? "" : "…" + s.suffix(4) }
  /// iOS garde le trousseau après une désinstallation : une nouvelle installation repart sans clé, comme sur Android
  static func premierLancement() {
    let p = UserDefaults.standard; if p.bool(forKey: "installe") { return }
    ["ia", "miroir"].forEach { ecrire($0, nil) }; p.set(true, forKey: "installe")
  }
}

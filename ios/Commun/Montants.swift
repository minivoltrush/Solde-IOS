/* Commun · montants : lecture d'un solde tapé (même règle que parse(), src/ui/socle/formats.js), écriture à la française. */
import Foundation

enum Montant {
  /// « 1 243,18 », « 1243.18 », « 1.243,18 € », « -12,5 » → centimes ; nil si ce n'est pas un montant
  static func centimes(_ s: String) -> Int? {
    var t = s.replacingOccurrences(of: "[\\s\u{00a0}\u{202f}€]", with: "", options: .regularExpression).replacingOccurrences(of: "−", with: "-")
    if t.contains(",") { t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
    guard t.range(of: "^-?[0-9]{1,9}(\\.[0-9]{1,2})?$", options: .regularExpression) != nil, let v = Double(t) else { return nil }
    return Int((v * 100).rounded())
  }
  static func nombre(_ v: Double, _ d: Int) -> String {
    let f = NumberFormatter(); f.locale = Locale(identifier: "fr_FR"); f.numberStyle = .decimal; f.minimumFractionDigits = d; f.maximumFractionDigits = d; f.minusSign = "−"
    return f.string(from: NSNumber(value: v)) ?? ""
  }
  static func eur(_ c: Double, masque: Bool = false) -> String { masque ? "•••• €" : nombre(c / 100, 2) + "\u{00a0}€" }
  static func eur0(_ c: Double, masque: Bool = false) -> String { masque ? "•••• €" : nombre((c / 100).rounded(), 0) + "\u{00a0}€" }
  static func signe(_ c: Double, masque: Bool = false) -> String { (c >= 0 ? "+" : "−") + eur(abs(c), masque: masque) }
}

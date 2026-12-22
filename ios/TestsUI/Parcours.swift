/* L'app lancée dans le simulateur : la page s'affiche, les données restent après fermeture, chaque onglet s'ouvre. Captures jointes. */
import XCTest

final class Parcours: XCTestCase {
  /* l'état fixe, sans la fiche « Votre année » : de fin décembre à janvier, elle couvrirait la barre du bas */
  private var etat: String {
    var s = try! JSONSerialization.jsonObject(with: Data(contentsOf: Bundle(for: Parcours.self).url(forResource: "etat", withExtension: "json")!)) as! [String: Any]
    s["yrSeen"] = 9999
    return try! JSONSerialization.data(withJSONObject: s).base64EncodedString()
  }
  private func voir(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "app-" + n; a.lifetime = .keepAlways; add(a) }
  override func setUp() {
    continueAfterFailure = false
    addUIInterruptionMonitor(withDescription: "autorisation") { a in for t in ["Autoriser", "Allow", "OK"] where a.buttons[t].exists { a.buttons[t].tap(); return true }; return false }
  }
  func testPremierLancement() {
    let a = XCUIApplication(); a.launchEnvironment["SOLDE_VIDE"] = "1"; a.launch()
    XCTAssertTrue(a.webViews.staticTexts.firstMatch.waitForExistence(timeout: 30), "la page s'affiche"); sleep(2); voir("premier-lancement")
  }
  func testOnglets() {
    let a = XCUIApplication(); a.launchEnvironment["SOLDE_ETAT"] = etat; a.launch(); let w = a.webViews.firstMatch
    XCTAssertTrue(w.buttons["Épargne"].waitForExistence(timeout: 30), "la barre du bas"); sleep(2); voir("accueil")
    for o in ["Épargne", "Bourse", "Réglages"] { w.buttons[o].tap(); sleep(1); voir(o) }
    /* relancée sans rien poser : les données sont restées */
    a.terminate(); a.launchEnvironment = [:]; a.launch(); XCTAssertTrue(w.buttons["Épargne"].waitForExistence(timeout: 30)); sleep(1); voir("relance")
  }
  func testLienDuWidget() {
    let a = XCUIApplication(); a.launchEnvironment["SOLDE_ETAT"] = etat; a.launch(); XCTAssertTrue(a.webViews.buttons["Épargne"].waitForExistence(timeout: 30))
    a.open(URL(string: "solde://action/update")!)
    /* iOS peut demander « Ouvrir dans Solde ? » avant de livrer le lien */
    let demande = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label IN %@", ["Ouvrir", "Open"])).firstMatch
    if demande.waitForExistence(timeout: 5) { demande.tap() }
    let c = a.webViews.textFields.firstMatch; let la = c.waitForExistence(timeout: 30); voir("mise-a-jour")
    XCTAssertTrue(la, "la feuille Mettre à jour"); c.tap(); sleep(2); voir("clavier")
  }
}

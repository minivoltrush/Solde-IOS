/* Lancement : une fenêtre, un écran (Ecran.swift). Les entrées dans l'app (icône, widget, notification, Siri) passent par Ecran.agir. */
import UIKit

@main
final class App: UIResponder, UIApplicationDelegate {
  static let notifs = Notifs()
  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    Coffre.premierLancement(); Fond.declarer(App.notifs); return true
  }
  func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let c = UISceneConfiguration(name: "Solde", sessionRole: s.role); c.delegateClass = Fenetre.self; return c
  }
}

final class Fenetre: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?; private let ecran = Ecran()
  func scene(_ s: UIScene, willConnectTo _: UISceneSession, options o: UIScene.ConnectionOptions) {
    guard let s = s as? UIWindowScene else { return }
    let w = UIWindow(windowScene: s); w.rootViewController = ecran; w.makeKeyAndVisible(); window = w
    App.notifs.agir = { [weak ecran] in ecran?.agir($0) }
    if let r = o.shortcutItem { ecran.agir(r.type) }
    o.urlContexts.first.flatMap { Action.de($0.url) }.map(ecran.agir)
  }
  func scene(_ s: UIScene, openURLContexts L: Set<UIOpenURLContext>) { L.first.flatMap { Action.de($0.url) }.map(ecran.agir) }
  func windowScene(_ s: UIWindowScene, performActionFor r: UIApplicationShortcutItem) async -> Bool { ecran.agir(r.type); return true }
  func sceneWillEnterForeground(_ s: UIScene) { ecran.revient() }
  func sceneDidBecomeActive(_ s: UIScene) { ecran.devant() }
  func sceneWillResignActive(_ s: UIScene) { ecran.derriere() }
  func sceneDidEnterBackground(_ s: UIScene) { ecran.part() }
}

/* Le pont : chaque fonction de window.AndroidBridge (pont.js), côté iPhone. Même contrat que MainActivity.Bridge (Solde-app).
   Seule la page de l'app y a droit : fenêtre principale, adresse solde-web://app. */
import UIKit
import WebKit

/// évite que la page garde l'écran en mémoire
final class Relais: NSObject, WKScriptMessageHandler {
  weak var p: Pont?; init(_ p: Pont) { self.p = p }
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { if Pont.permise(m.frameInfo), let a = m.body as? [Any] { p?.dire(a) } }
}

final class Pont: NSObject, WKUIDelegate {
  private unowned let e: Ecran; private let choc = UISelectionFeedbackGenerator(), n = App.notifs
  private var zebra: Zebra?
  init(_ e: Ecran) { self.e = e }
  static func permise(_ f: WKFrameInfo) -> Bool { f.isMainFrame && f.securityOrigin.protocol == Pages.schema && f.securityOrigin.host == "app" }

  /* ---------- appels sans réponse ---------- */
  func dire(_ a: [Any]) {
    guard let nom = a.first as? String else { return }
    let s = { (k: Int) in k < a.count ? a[k] as? String ?? "" : "" }, i = { (k: Int) in k < a.count ? (a[k] as? NSNumber)?.intValue ?? 0 : 0 }, b = { (k: Int) in k < a.count ? (a[k] as? NSNumber)?.boolValue ?? false : false }
    switch nom {
    case "reserveEcrire": e.reserve.ecrire(s(1), a.count > 2 ? a[2] as? String : nil, i(3))
    case "reserveTout": e.reserve.tout(a.count > 1 ? a[1] as? [String: String] ?? [:] : [:], i(2))
    case "theme": e.theme(b(1))
    case "choc": choc.selectionChanged()
    case "setLock": e.verrou(b(1))
    case "setPlan": n.plan(s(1), b(2), i(3), i(4), b(5))
    case "setWidgets": Groupe.ecrire(Data(s(1).utf8), "widgets.json"); Widgets.redessiner(); n.recap()
    case "setAlerts": Groupe.prefs.set(s(1), forKey: "alerts")
    case "setReply": n.reponse(s(1))
    case "setQuick": Groupe.prefs.set(s(1), forKey: "quick"); raccourcis()
    case "askNotif": n.demander { self.e.js("window.soldeResume&&window.soldeResume()") }
    case "test": n.montrer(s(1), s(2))
    case "test2": n.montrer(s(1), s(2), s(3), s(4))
    case "logo": let d = s(1); guard d.range(of: "^[a-z0-9.-]{3,60}$", options: .regularExpression) != nil else { return }
      Task { let r = await e.reseau.logo(d); await MainActor.run { self.e.js("window.soldeLogoDone&&window.soldeLogoDone(\(Ecran.cite(d)),\(Ecran.cite(r)))") } }
    case "aiClear": Coffre.ecrire("ia", nil)
    case "aiAsk": long(i(2)) { await self.e.reseau.ia(s(1)) }
    case "get": long(i(2)) { await self.e.reseau.http(s(1), nil) }
    case "post": long(i(3)) { await self.e.reseau.http(s(1), s(2)) }
    case "mirrorPut": if e.lienActif { e.miroir.donnees(s(1)) }
    case "zbOpen": zebra?.fermer(); zebra = Zebra(e); zebra?.ouvrir()
    case "zbRefresh": zebra?.fermer(); zebra = Zebra(e); zebra?.relire()
    default: break
    }
  }
  /// requête : réponse rendue à window.__httpDone ; finie même si l'on quitte l'app un instant
  private func long(_ id: Int, _ f: @escaping () async -> (Int, String)) {
    var t = UIBackgroundTaskIdentifier.invalid; let fin = { if t != .invalid { UIApplication.shared.endBackgroundTask(t); t = .invalid } }
    t = UIApplication.shared.beginBackgroundTask(expirationHandler: fin)
    Task { @MainActor in let (c, r) = await f(); self.e.js("window.__httpDone(\(id),\(c),\(Ecran.cite(r)))"); fin() }
  }

  /* ---------- appels avec réponse : la page attend (window.prompt) ---------- */
  func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt p: String, defaultText t: String?, initiatedByFrame f: WKFrameInfo, completionHandler fin: @escaping (String?) -> Void) {
    guard p == "solde", Pont.permise(f), let t, let a = try? JSONSerialization.jsonObject(with: Data(t.utf8)) as? [Any], let nom = a.first as? String else { fin(nil); return }
    var r: [String: Any]
    do { r = ["v": try repondre(nom, Array(a.dropFirst())) ?? NSNull()] } catch { r = ["e": error.localizedDescription] }
    fin((try? JSONSerialization.data(withJSONObject: r)).map { String(decoding: $0, as: UTF8.self) })
  }
  private struct Refus: LocalizedError { let errorDescription: String? }
  private func repondre(_ nom: String, _ a: [Any]) throws -> Any? {
    let s = { (k: Int) in k < a.count ? a[k] as? String ?? "" : "" }, b = { (k: Int) in k < a.count ? (a[k] as? NSNumber)?.boolValue ?? false : false }
    let bin = { () throws -> Data in guard let d = Data(base64Encoded: s(1), options: .ignoreUnknownCharacters), !d.isEmpty else { throw Refus(errorDescription: "fichier illisible") }; return d }
    switch nom {
    case "reserveLire": return e.reserve.lire((a.first as? NSNumber)?.intValue ?? 0)
    case "saveFile": _ = try Export.garder(s(0), Data(s(1).utf8)); return Export.lieu
    case "shareFile": Export.partager(try Export.garder(s(0), Data(s(1).utf8)), depuis: e); return nil
    case "sharePdf": Export.partager(try Export.garder(s(0), try bin()), depuis: e); return nil
    case "shareImage": Export.partager(try Export.provisoire(s(0), try bin()), depuis: e); return nil
    case "lockAvailable": return Ecran.verrouPossible
    case "notifAllowed": return n.autorise
    case "replyPull": return Groupe.depiler()
    case "aiKeyHint": return Coffre.indice("ia")
    case "aiSetKey":
      let k = s(0).trimmingCharacters(in: .whitespacesAndNewlines); if !Coffre.ecrire("ia", k.isEmpty ? nil : Data(k.utf8)) { throw Refus(errorDescription: "trousseau indisponible") }; return Coffre.indice("ia")
    case "mirrorState": e.miroirSuivre()
    case "mirrorSet": UserDefaults.standard.set(!b(0), forKey: "miroirPause"); e.miroirSuivre()
    case "mirrorPair":
      if b(0) { UserDefaults.standard.set(false, forKey: "miroirPause"); e.miroir.appairer(); DispatchQueue.main.asyncAfter(deadline: .now() + Miroir.APPAIRAGE + 1) { [weak e] in e?.miroirSuivre() } } else { e.miroir.finAppairage() }
      e.miroirSuivre()
    case "mirrorForget": e.miroir.oublier(); e.miroirSuivre()
    case "mirrorTake": return e.miroir.prendre()
    default: throw Refus(errorDescription: "appel inconnu : \(nom)")
    }
    return e.miroir.etat(e.lienActif)
  }
  func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? { if let u = a.request.url { Ecran.dehors(u) }; return nil }

  /// appui long sur l'icône : la mise à jour, puis la semaine
  private func raccourcis() {
    let B = Groupe.banques(); guard !B.isEmpty else { UIApplication.shared.shortcutItems = []; return }
    UIApplication.shared.shortcutItems = [
      UIApplicationShortcutItem(type: "update", localizedTitle: "Mettre à jour", localizedSubtitle: B.prefix(3).map(\.nom).joined(separator: ", "), icon: UIApplicationShortcutIcon(systemImageName: "arrow.clockwise")),
      UIApplicationShortcutItem(type: "week", localizedTitle: "Fixer la semaine", localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "calendar"))]
  }
}

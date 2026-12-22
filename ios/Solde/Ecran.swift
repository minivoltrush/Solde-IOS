/* L'écran de l'app : la page de Solde dans une WKWebView, sans réseau, plein écran. Ici : les bords et le clavier transmis à la page,
   le geste retour, le verrou (Face ID), les entrées dans l'app, le miroir vers le PC. Les appels de la page : Pont.swift. */
import LocalAuthentication
import UIKit
import WebKit

/* la page place elle-même son contenu (soldeInsets) : iOS ne doit pas le faire une seconde fois */
final class Toile: WKWebView { override var safeAreaInsets: UIEdgeInsets { .zero } }

final class Ecran: UIViewController {
  private(set) var toile: Toile!; let reserve = Reserve(), reseau = Reseau()
  private var pont: Pont!, prete = false, attente: String?, clavier: CGFloat = 0, sombre = false
  private let voile = UIView(), bouton = UIButton(configuration: .filled())

  override func loadView() {
    #if DEBUG
    Essai.preparer(reserve)
    #endif
    let c = WKWebViewConfiguration(); pont = Pont(self)
    c.setURLSchemeHandler(Pages(), forURLScheme: Pages.schema)
    if let u = Bundle.main.url(forResource: "pont", withExtension: "js"), let s = try? String(contentsOf: u, encoding: .utf8) { c.userContentController.addUserScript(WKUserScript(source: s, injectionTime: .atDocumentStart, forMainFrameOnly: true)) }
    c.userContentController.add(Relais(pont), name: "solde")
    toile = Toile(frame: .zero, configuration: c); toile.uiDelegate = pont; toile.navigationDelegate = self
    toile.scrollView.contentInsetAdjustmentBehavior = .never; toile.allowsLinkPreview = false; toile.isOpaque = false
    #if DEBUG
    toile.isInspectable = true
    #endif
    let v = UIView(); v.backgroundColor = Ecran.fond; toile.backgroundColor = Ecran.fond; toile.scrollView.backgroundColor = Ecran.fond; v.addSubview(toile); view = v
    preparerVoile()
  }
  static let fond = UIColor(red: 253 / 255, green: 253 / 255, blue: 252 / 255, alpha: 1), encre = UIColor(red: 16 / 255, green: 17 / 255, blue: 20 / 255, alpha: 1)

  override func viewDidLoad() {
    super.viewDidLoad()
    /* le clavier est annoncé à la page, qui remonte ses feuilles ; iOS ne décale pas la page en plus */
    let N = NotificationCenter.default
    [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification, UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification].forEach { N.removeObserver(toile!, name: $0, object: nil) }
    N.addObserver(self, selector: #selector(clavierBouge), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    N.addObserver(self, selector: #selector(clavierBouge), name: UIResponder.keyboardWillHideNotification, object: nil)
    N.addObserver(self, selector: #selector(actionEnAttente), name: .soldeAction, object: nil)
    let g = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(retour)); g.edges = .left; view.addGestureRecognizer(g)
    toile.scrollView.panGestureRecognizer.require(toFail: g)
    App.notifs.relire { App.notifs.refaire() }
    toile.load(URLRequest(url: Pages.accueil))
  }

  /* ---------- bords et clavier ---------- */
  override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); toile.frame = view.bounds; voile.frame = view.bounds; bords() }
  override func viewSafeAreaInsetsDidChange() { super.viewSafeAreaInsetsDidChange(); bords() }
  func bords() {
    let s = view.safeAreaInsets
    js("window.soldeInsets&&window.soldeInsets(\(Int(s.top)),\(Int(max(0, s.bottom - 10))),\(Int(clavier)))") /* la barre du bas flotte déjà : 10 points repris */
  }
  @objc private func clavierBouge(_ n: Notification) {
    guard let r = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
    let h = n.name == UIResponder.keyboardWillHideNotification ? 0 : max(0, view.bounds.maxY - view.convert(r, from: nil).minY)
    if h != clavier { clavier = h; bords() }
  }
  override var preferredStatusBarStyle: UIStatusBarStyle { sombre && voile.isHidden ? .lightContent : .darkContent }
  func theme(_ oled: Bool) { sombre = oled; let f: UIColor = oled ? .black : Ecran.fond; [view, toile, toile.scrollView].forEach { $0?.backgroundColor = f }; setNeedsStatusBarAppearanceUpdate() }

  func js(_ s: String) { toile?.evaluateJavaScript(s, completionHandler: nil) }
  /// une valeur Swift en JavaScript, échappée
  static func cite(_ s: String) -> String { (try? JSONEncoder().encode(s)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\"" }

  @objc private func retour(_ g: UIScreenEdgePanGestureRecognizer) {
    guard g.state == .ended, g.translation(in: view).x > 60 || g.velocity(in: view).x > 500 else { return }; js("window.soldeBack&&window.soldeBack()")
  }

  /* ---------- entrées dans l'app ---------- */
  func agir(_ a: String) { guard Action.permise(a) else { return }; attente = a; lancer() }
  @objc private func actionEnAttente() { if let a = Groupe.prefs.string(forKey: "action") { Groupe.prefs.removeObject(forKey: "action"); agir(a) } }
  private func lancer() {
    guard prete, let a = attente else { return }; attente = nil
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.js("window.soldeAction&&window.soldeAction(\(Ecran.cite(a)))") }
  }

  /* ---------- cycle de vie ---------- */
  private var auDevant = false, verrouille = true, demande = false, parti: Date?
  func revient() { if !demande, let p = parti, Date().timeIntervalSince(p) > 30 { verrouille = true }; parti = nil }
  func devant() {
    auDevant = true
    if verrou, verrouille { if !demande { deverrouiller() } } else { verrouille = false; voile.isHidden = true }
    App.notifs.relire { App.notifs.refaire(); App.notifs.ouverte(); if self.prete { self.js("window.soldeResume&&window.soldeResume()") }; self.actionEnAttente(); self.lancer() }
    miroirSuivre(); setNeedsStatusBarAppearanceUpdate()
  }
  /// dans le sélecteur d'apps, les montants sont cachés si l'app se verrouille
  func derriere() { auDevant = false; if verrou { voile.isHidden = false }; miroirSuivre(); reserve.finir() }
  func part() { if !demande { parti = Date() }; reserve.finir(); Fond.prevoir() }

  /* ---------- verrou : Face ID, Touch ID ou code, à l'ouverture et après 30 s en arrière-plan ---------- */
  var verrou: Bool { UserDefaults.standard.bool(forKey: "verrou") && Ecran.verrouPossible }
  static var verrouPossible: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }
  func verrou(_ on: Bool) { UserDefaults.standard.set(on, forKey: "verrou"); if on { verrouille = false } }
  private func preparerVoile() {
    voile.backgroundColor = Ecran.fond; voile.isHidden = !verrou; view.addSubview(voile)
    let t = UILabel(); t.text = "Solde"; t.font = .systemFont(ofSize: 40, weight: .heavy, width: .condensed); t.textColor = Ecran.encre
    bouton.configuration?.title = "Déverrouiller"; bouton.configuration?.baseBackgroundColor = Ecran.encre; bouton.configuration?.cornerStyle = .capsule; bouton.configuration?.contentInsets = .init(top: 14, leading: 26, bottom: 14, trailing: 26)
    bouton.addAction(UIAction { [weak self] _ in self?.deverrouiller() }, for: .touchUpInside)
    let p = UIStackView(arrangedSubviews: [t, bouton]); p.axis = .vertical; p.alignment = .center; p.spacing = 24; p.translatesAutoresizingMaskIntoConstraints = false; voile.addSubview(p)
    NSLayoutConstraint.activate([p.centerXAnchor.constraint(equalTo: voile.centerXAnchor), p.centerYAnchor.constraint(equalTo: voile.centerYAnchor)])
  }
  private func deverrouiller() {
    guard !demande else { return }; demande = true; voile.isHidden = false; bouton.isHidden = true
    LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Déverrouiller Solde") { ok, _ in
      DispatchQueue.main.async {
        self.demande = false; self.bouton.isHidden = false
        if ok { self.verrouille = false; self.voile.isHidden = true; self.setNeedsStatusBarAppearanceUpdate(); self.miroirSuivre() }
      }
    }
  }

  /* ---------- miroir vers le PC ---------- */
  private(set) lazy var miroir: Miroir = {
    let m = Miroir(cle: Coffre.lire("miroir")); m.garder = { Coffre.ecrire("miroir", $0) }
    m.recuDuPC = { [weak self] in DispatchQueue.main.async { self?.js("window.soldeMirrorIn&&window.soldeMirrorIn()") } }
    m.appaire = { [weak self] in DispatchQueue.main.async { self?.js("window.soldeMirrorPaired&&window.soldeMirrorPaired()") } }
    return m
  }()
  var lienActif: Bool { miroir.apparie && !UserDefaults.standard.bool(forKey: "miroirPause") }
  func miroirSuivre() { if auDevant, !demande, voile.isHidden, lienActif || miroir.ouvert { miroir.demarrer() } else { miroir.arreter() } }
}

extension Ecran: WKNavigationDelegate {
  /* la page de l'app, et rien d'autre : un lien s'ouvre dans le navigateur */
  func webView(_ w: WKWebView, decidePolicyFor n: WKNavigationAction) async -> WKNavigationActionPolicy {
    guard let u = n.request.url else { return .cancel }
    if u.scheme == Pages.schema, u.host == "app" { return .allow }
    Ecran.dehors(u); return .cancel
  }
  static func dehors(_ u: URL) { if ["https", "http", "mailto"].contains(u.scheme ?? "") { UIApplication.shared.open(u) } }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) { prete = true; bords(); lancer() }
  func webViewWebContentProcessDidTerminate(_ w: WKWebView) { prete = false; w.load(URLRequest(url: Pages.accueil)) }
}

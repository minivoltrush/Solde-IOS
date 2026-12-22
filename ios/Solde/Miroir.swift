/* Miroir vers le PC : le serveur de Miroir.java (Solde-app), en Swift, même protocole au bit près (décrit là-bas ; le client est dans Solde-desktop,
   electron/miroir.js). Tant que Solde est à l'écran et déverrouillée, le PC connecté au partage de connexion de l'iPhone (Wi-Fi ou câble USB :
   l'iPhone est sa passerelle, 172.20.10.1) reçoit les données chiffrées. Avant tout appairage, rien n'écoute.
   Sans UIKit : outils/banc-miroir le lance sur le Mac de la compilation, et test/miroir.js y joue le PC (65 vérifications). */
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

final class Miroir {
  static var PORT: UInt16 = 48765, ATTENTE = 25.0, APPAIRAGE = 120.0, ENVOI_MAX = 8 << 20
  var garder: (Data?) -> Void = { _ in }, recuDuPC: () -> Void = {}, appaire: () -> Void = {}

  private let v = NSCondition()
  private var cle: Data?, json: Data?, ver = "", quand = 0, code: String?, codeFin = Date.distantPast, pc = ""
  private var livre = 0, vu = 0, refus = 0, essais = 0, clients = 0, tours = 0, appairages = 0, attente = 0, marche = false, recoit = false
  private var recu: (s: Data, t: Int, at: Int, pc: String)?, vus: [String] = [], srv: Int32 = -1

  init(cle: Data?) { self.cle = cle }
  private static func ms() -> Int { Int(Date().timeIntervalSince1970 * 1000) }
  private func sous<T>(_ f: () -> T) -> T { v.lock(); defer { v.unlock() }; return f() }

  /* ---------- côté app ---------- */
  func donnees(_ j: String) { let d = Data(j.utf8); sous { if d == json { return }; json = d; quand = Self.ms(); ver = Self.hex(Self.alea(8)); v.broadcast() } }
  func appairer() { sous { code = String(format: "%06d", Int.random(in: 0..<1_000_000)); codeFin = Date().addingTimeInterval(Self.APPAIRAGE); essais = 0 } }
  func finAppairage() { sous { code = nil } }
  func oublier() { sous { cle = nil; recu = nil; vu = 0; refus = 0; garder(nil); v.broadcast() } }
  /// les données envoyées par le PC, une seule fois : {t, at, pc, s} ; "" s'il n'y a rien
  func prendre() -> String { sous { guard let r = recu else { return "" }; recu = nil; return "{\"t\":\(r.t),\"at\":\(r.at),\"pc\":\"\(r.pc)\",\"s\":" + String(decoding: r.s, as: UTF8.self) + "}" } }
  var apparie: Bool { sous { cle != nil } }
  var ouvert: Bool { sous { ouvertSous() } }
  private func ouvertSous() -> Bool { if code != nil, Date() > codeFin { code = nil }; return code != nil }
  func etat(_ on: Bool) -> String {
    sous {
      let reste = ouvertSous() ? max(0, Int(codeFin.timeIntervalSinceNow.rounded(.up))) : 0
      return "{\"on\":\(on),\"run\":\(marche),\"paired\":\(cle != nil),\"code\":\"\(code ?? "")\",\"left\":\(reste),\"n\":\(appairages),\"last\":\(livre),\"pc\":\"\(pc)\",\"in\":\(recu != nil),\"seen\":\(vu),\"wait\":\(attente > 0),\"no\":\(refus)}"
    }
  }

  /* ---------- serveur : démarré et arrêté par Ecran.swift (à l'écran, déverrouillée) ---------- */
  func demarrer() { let t: Int? = sous { if marche { return nil }; marche = true; tours += 1; return tours }; if let t { fil("miroir") { self.boucle(t) } } }
  func arreter() { sous { marche = false; tours += 1; if srv >= 0 { shutdown(srv, Int32(SHUT_RDWR)); close(srv); srv = -1 }; v.broadcast() } }
  private func fil(_ n: String, _ f: @escaping () -> Void) { let t = Thread(block: f); t.name = n; t.stackSize = 1 << 20; t.start() }

  /* IPv4 et IPv6 sur la même écoute ; IPv4 seul si le réseau n'a pas d'IPv6 */
  private func ecouter() -> Int32 { let s = ecouter(AF_INET6); return s >= 0 ? s : ecouter(AF_INET) }
  private func ecouter(_ f: Int32) -> Int32 {
    #if canImport(Darwin)
    let s = socket(f, SOCK_STREAM, 0)
    #else
    let s = socket(f, Int32(SOCK_STREAM.rawValue), 0)
    #endif
    if s < 0 { return -1 }
    var un: Int32 = 1, zero: Int32 = 0; let l = socklen_t(MemoryLayout<Int32>.size); setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &un, l)
    func lier<A>(_ a: inout A) -> Bool { let n = socklen_t(MemoryLayout<A>.size); return withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, n) } } == 0 && listen(s, 8) == 0 }
    let bon: Bool
    if f == AF_INET6 {
      setsockopt(s, Int32(IPPROTO_IPV6), IPV6_V6ONLY, &zero, l)
      var a = sockaddr_in6(); a.sin6_family = sa_family_t(f); a.sin6_port = Self.PORT.bigEndian; a.sin6_addr = in6addr_any
      #if canImport(Darwin)
      a.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
      #endif
      bon = lier(&a)
    } else {
      var a = sockaddr_in(); a.sin_family = sa_family_t(f); a.sin_port = Self.PORT.bigEndian; a.sin_addr = in_addr(s_addr: 0)
      #if canImport(Darwin)
      a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
      #endif
      bon = lier(&a)
    }
    if !bon { close(s); return -1 }
    return s
  }
  private func boucle(_ tour: Int) {
    var s: Int32 = -1; for _ in 0..<10 { s = ecouter(); if s >= 0 { break }; usleep(200_000) }
    let bon: Bool = sous { if s < 0 || tour != tours { if tour == tours { marche = false }; return false }; srv = s; return true }
    if !bon { if s >= 0 { close(s) }; return }
    while true {
      var a = sockaddr_storage(), n = socklen_t(MemoryLayout<sockaddr_storage>.size)
      let c = withUnsafeMutablePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { accept(s, $0, &n) } }
      if c < 0 { if errno == EINTR || errno == ECONNABORTED { continue }; return }
      #if canImport(Darwin)
      var un: Int32 = 1; setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &un, socklen_t(MemoryLayout<Int32>.size))
      #endif
      if sous({ clients >= 6 ? false : { clients += 1; return true }() }) == false { close(c); continue }
      let ip = Self.adresse(a); fil("miroir-pc") { self.traiter(c, ip); shutdown(c, Int32(SHUT_RDWR)); close(c); self.sous { self.clients -= 1 } }
    }
  }
  private func delai(_ c: Int32, _ s: Int) { var t = timeval(); t.tv_sec = numericCast(s); let l = socklen_t(MemoryLayout<timeval>.size); setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &t, l); setsockopt(c, SOL_SOCKET, SO_SNDTIMEO, &t, l) }

  private func traiter(_ c: Int32, _ ip: String) {
    guard Self.local(ip) else { return }; delai(c, 5)
    /* en-têtes : 16 Ko au plus */
    var b = [UInt8](), t = [UInt8](repeating: 0, count: 65536), fin: Int?
    while fin == nil {
      let n = recv(c, &t, t.count, 0); if n <= 0 { return }
      let d = max(0, b.count - 3); b += t[0..<n]; if b.count >= 4 { for i in d...(b.count - 4) where b[i] == 13 && b[i + 1] == 10 && b[i + 2] == 13 && b[i + 3] == 10 { fin = i; break } }
      if fin == nil, b.count > 16384 { return }
    }
    let L = String(decoding: b[0..<fin!], as: UTF8.self).components(separatedBy: "\r\n"), p = L[0].components(separatedBy: " "); if p.count < 3 || L.count > 41 { return }
    var len = 0
    for h in L.dropFirst() { guard let i = h.firstIndex(of: ":"), h[..<i].trimmingCharacters(in: .whitespaces).lowercased() == "content-length" else { continue }; guard let k = Int(h[h.index(after: i)...].trimmingCharacters(in: .whitespaces)) else { return }; len = k }
    let envoi = p[0] == "POST" && p[1] == "/solde/envoi"
    if len < 0 || len > (envoi ? Self.ENVOI_MAX : 4096) { repondre(c, 413, nil); vider(c); return }
    if envoi { if sous({ let r = recoit; recoit = true; return r }) { repondre(c, 409, "{\"e\":\"occupe\"}"); vider(c); return }; delai(c, 15) }
    defer { if envoi { sous { recoit = false } } }
    var corps = Data(b[(fin! + 4)...]); while corps.count < len { let n = recv(c, &t, t.count, 0); if n <= 0 { return }; corps.append(contentsOf: t[0..<n]) }
    corps = corps.prefix(len); let txt = String(decoding: corps, as: UTF8.self)
    if envoi { reception(c, ip, txt) }
    else if p[0] == "POST", p[1] == "/solde/appairer" { appairage(c, txt) }
    else if p[0] == "GET", p[1].hasPrefix("/solde/donnees?") { releve(c, ip, Self.requete(String(p[1].dropFirst(15)))) }
    else { repondre(c, 404, nil) }
  }
  /// refus avant lecture : lire ce qui arrive encore, sinon la fermeture coupe la réponse
  private func vider(_ c: Int32) { shutdown(c, Int32(SHUT_WR)); delai(c, 1); var t = [UInt8](repeating: 0, count: 65536), n = 0; while n < Self.ENVOI_MAX { let k = recv(c, &t, t.count, 0); if k <= 0 { break }; n += k } }

  private func appairage(_ c: Int32, _ corps: String) {
    let pk = Self.champ(corps, "pk"), h = Self.champ(corps, "h")
    enum R { case ferme, faux, bon(String) }
    let r: R = sous {
      guard ouvertSous(), let k = code else { return .ferme }
      guard let pk, let h, Self.valide(Self.unhex(h), Data(k.utf8), "solde-appairer-pc|" + pk) else { essais += 1; if essais >= 5 { code = nil }; return .faux }
      code = nil; return .bon(k)
    }
    switch r {
    case .ferme: repondre(c, 409, "{\"e\":\"ferme\"}")
    case .faux: repondre(c, 403, "{\"e\":\"code\"}")
    case .bon(let k):
      let moi = P256.KeyAgreement.PrivateKey()
      guard let pk, let d = Data(base64Encoded: pk), let lui = try? P256.KeyAgreement.PublicKey(derRepresentation: d), let sec = try? moi.sharedSecretFromKeyAgreement(with: lui) else { repondre(c, 403, "{\"e\":\"code\"}"); return }
      let mpk = moi.publicKey.derRepresentation.base64EncodedString()
      let nouvelle = Self.hmac(sec.withUnsafeBytes { Data($0) }, "solde-miroir-cle|\(pk)|\(mpk)"), preuve = Self.hex(Self.hmac(Data(k.utf8), "solde-appairer-tel|\(pk)|\(mpk)"))
      sous { cle = nouvelle; appairages += 1; vu = 0; refus = 0; garder(nouvelle); v.broadcast() }
      repondre(c, 200, "{\"v\":1,\"pk\":\"\(mpk)\",\"h\":\"\(preuve)\"}"); appaire()
    }
  }

  private func releve(_ c: Int32, _ ip: String, _ q: [String: String]) {
    let k = sous { cle }
    guard let k, let ve = q["v"], let n = q["n"], let w = q["w"], let m = q["m"], ve.count <= 32, n.count >= 16, n.count <= 64, Self.valide(Self.unhex(m), Self.hmac(k, "mac"), "donnees|\(ve)|\(n)|\(w)") else {
      sous { refus = Self.ms() }; repondre(c, 403, "{\"e\":\"appairage\"}"); return
    }
    let r: (ok: Bool, j: Data?, v: String, t: Int) = sous {
      let fin = Date().addingTimeInterval(w == "1" ? Self.ATTENTE : 0); vu = Self.ms(); pc = ip; attente += 1
      while marche, cle == k, json == nil || ver == ve { if !v.wait(until: fin) { break } }
      attente -= 1; if cle != k { return (false, nil, "", 0) }
      vu = Self.ms(); return json != nil && ver != ve ? (true, json, ver, quand) : (true, nil, "", 0)
    }
    if !r.ok { repondre(c, 403, "{\"e\":\"appairage\"}"); return }
    guard let j = r.j else { repondre(c, 204, nil); return }
    let iv = Self.alea(12)
    guard let no = try? AES.GCM.Nonce(data: iv), let b = try? AES.GCM.seal(j, using: SymmetricKey(data: Self.hmac(k, "chiffre")), nonce: no, authenticating: Data("donnees|\(r.v)|\(n)|\(r.t)".utf8)) else { return }
    repondre(c, 200, "{\"v\":\"\(r.v)\",\"t\":\(r.t),\"iv\":\"\(Self.hex(iv))\",\"d\":\"\((b.ciphertext + b.tag).base64EncodedString())\"}")
    sous { livre = Self.ms(); vu = livre }
  }

  /* données du PC : vérifiées par le chiffrement authentifié, gardées en mémoire, l'app prévenue ; jamais appliquées ici */
  private func reception(_ c: Int32, _ ip: String, _ corps: String) {
    let k = sous { cle }; var pris = false
    if let k, let n = Self.champ(corps, "n"), n.range(of: "^[0-9a-f]{16,64}$", options: .regularExpression) != nil, let iv = Self.champ(corps, "iv").map(Self.unhex), iv.count == 12,
       let d = Self.brut(corps, "d").flatMap({ Data(base64Encoded: $0) }), d.count >= 16, let t = Self.nombre(corps, "t"), !sous({ vus.contains(n) }),
       let no = try? AES.GCM.Nonce(data: iv), let bo = try? AES.GCM.SealedBox(nonce: no, ciphertext: d.dropLast(16), tag: d.suffix(16)),
       let j = try? AES.GCM.open(bo, using: SymmetricKey(data: Self.hmac(k, "chiffre-envoi")), authenticating: Data("envoi|\(n)|\(t)".utf8)) {
      pris = sous { if cle != k || vus.contains(n) { return false }; vus.append(n); if vus.count > 64 { vus.removeFirst() }; vu = Self.ms(); pc = ip; recu = (j, t, vu, ip); return true }
    }
    if !pris { sous { refus = Self.ms() }; repondre(c, 403, "{\"e\":\"appairage\"}"); return }
    repondre(c, 200, "{\"ok\":1}"); recuDuPC()
  }

  /* ---------- outils ---------- */
  /// réseau local ou la machine elle-même : 10/8, 172.16/12, 192.168/16, 169.254/16, fe80::/10, fc00::/7, boucle
  static func local(_ ip: String) -> Bool {
    let a = ip.split(separator: ".").compactMap { UInt8($0) }
    if a.count == 4 { return a[0] == 10 || a[0] == 127 || (a[0] == 172 && a[1] & 0xf0 == 16) || (a[0] == 192 && a[1] == 168) || (a[0] == 169 && a[1] == 254) }
    var b = in6_addr(); guard inet_pton(AF_INET6, String(ip.split(separator: "%").first ?? ""), &b) == 1 else { return false }
    let o = withUnsafeBytes(of: &b) { Array($0) }
    return o == [UInt8](repeating: 0, count: 15) + [1] || (o[0] == 0xfe && o[1] & 0xc0 == 0x80) || o[0] & 0xfe == 0xfc
  }
  private static func adresse(_ s: sockaddr_storage) -> String {
    var s = s, t = [CChar](repeating: 0, count: 64)
    if Int32(s.ss_family) == AF_INET { withUnsafePointer(to: &s) { p in p.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { var a = $0.pointee.sin_addr; _ = inet_ntop(AF_INET, &a, &t, 64) } }; return String(cString: t) }
    withUnsafePointer(to: &s) { p in p.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { var a = $0.pointee.sin6_addr; _ = inet_ntop(AF_INET6, &a, &t, 64) } }
    let x = String(cString: t); return x.hasPrefix("::ffff:") ? String(x.dropFirst(7)) : x == "::1" ? "127.0.0.1" : x
  }
  private static func requete(_ s: String) -> [String: String] { var q: [String: String] = [:]; for kv in s.split(separator: "&") { if let i = kv.firstIndex(of: "="), i > kv.startIndex { q[String(kv[..<i])] = String(kv[kv.index(after: i)...]) } }; return q }
  /// la chaîne d'un champ, sans échappement : clés, nombres aléatoires, base64
  private static func brut(_ j: String, _ k: String) -> String? {
    guard let r = j.range(of: "\"\(k)\"\\s*:\\s*\"", options: .regularExpression), let f = j[r.upperBound...].firstIndex(of: "\"") else { return nil }; return String(j[r.upperBound..<f])
  }
  private static func champ(_ j: String, _ k: String) -> String? { brut(j, k).flatMap { (1...400).contains($0.count) ? $0 : nil } }
  private static func nombre(_ j: String, _ k: String) -> Int? { j.range(of: "\"\(k)\"\\s*:\\s*[0-9]{1,16}", options: .regularExpression).flatMap { Int(j[$0].split(separator: ":").last!.trimmingCharacters(in: .whitespaces)) } }
  private func repondre(_ c: Int32, _ code: Int, _ corps: String?) {
    let b = Data((corps ?? "").utf8), st = [200: "OK", 204: "No Content", 403: "Forbidden", 404: "Not Found", 409: "Conflict"][code] ?? "Payload Too Large"
    let d = Data(("HTTP/1.1 \(code) \(st)\r\n" + (code == 204 ? "" : "Content-Type: application/json\r\nContent-Length: \(b.count)\r\n") + "Cache-Control: no-store\r\nConnection: close\r\n\r\n").utf8) + b
    #if canImport(Darwin)
    let f: Int32 = 0
    #else
    let f = Int32(MSG_NOSIGNAL)
    #endif
    d.withUnsafeBytes { p in var k = 0; while k < d.count { let n = send(c, p.baseAddress! + k, d.count - k, f); if n <= 0 { break }; k += n } }
  }
  static func hmac(_ k: Data, _ m: String) -> Data { Data(HMAC<SHA256>.authenticationCode(for: Data(m.utf8), using: SymmetricKey(data: k))) }
  private static func valide(_ s: Data, _ k: Data, _ m: String) -> Bool { HMAC<SHA256>.isValidAuthenticationCode(s, authenticating: Data(m.utf8), using: SymmetricKey(data: k)) }
  static func alea(_ n: Int) -> Data { var g = SystemRandomNumberGenerator(); return Data((0..<n).map { _ in UInt8.random(in: 0...255, using: &g) }) }
  static func hex(_ d: Data) -> String { d.map { String(format: "%02x", $0) }.joined() }
  static func unhex(_ s: String) -> Data {
    let u = Array(s.utf8); guard u.count % 2 == 0, u.count <= 128 else { return Data() }; var d = Data()
    func c(_ x: UInt8) -> UInt8? { switch x { case 48...57: return x - 48; case 97...102: return x - 87; case 65...70: return x - 55; default: return nil } }
    for i in stride(from: 0, to: u.count, by: 2) { guard let h = c(u[i]), let l = c(u[i + 1]) else { return Data() }; d.append(h << 4 | l) }
    return d
  }
}

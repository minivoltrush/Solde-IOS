/* Banc d'essai de Miroir.swift, piloté par test/miroir.js : mêmes commandes que Banc.java (Solde-app). */
import Foundation
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
Miroir.PORT = UInt16(a[1])!; Miroir.ATTENTE = Double(a[2])! / 1000; Miroir.APPAIRAGE = Double(a[3])! / 1000
let m = Miroir(cle: nil), v = NSLock(); var gardee: Data?, recus = 0, appaires = 0
m.garder = { k in v.lock(); gardee = k; v.unlock() }; m.recuDuPC = { v.lock(); recus += 1; v.unlock() }; m.appaire = { v.lock(); appaires += 1; v.unlock() }
while let l = readLine() {
  let p = l.split(separator: " ", maxSplits: 1).map(String.init); var r: String?
  switch p[0] {
  case "state": break
  case "start": m.demarrer()
  case "stop": m.arreter()
  case "pair": m.appairer()
  case "unpair": m.finAppairage()
  case "data": m.donnees(String(decoding: Data(base64Encoded: p[1])!, as: UTF8.self))
  case "forget": m.oublier()
  case "key": v.lock(); r = gardee.map(Miroir.hex) ?? "null"; v.unlock()
  case "take": r = Data(m.prendre().utf8).base64EncodedString()
  case "recus": v.lock(); r = String(recus); v.unlock()
  case "appaires": v.lock(); r = String(appaires); v.unlock()
  case "ouvert": r = String(m.ouvert)
  case "max": Miroir.ENVOI_MAX = Int(p[1])!
  case "local": r = String(Miroir.local(p[1]))
  default: r = "?"
  }
  print(r ?? m.etat(true))
}

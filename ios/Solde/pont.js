/* iPhone · le pont : l'app parle à window.AndroidBridge, comme sur Android ; ici, chaque appel part vers Pont.swift.
   Chargé avant la page, dans sa seule fenêtre principale. Deux chemins :
   - demander : la page attend la réponse (window.prompt, que l'app intercepte et n'affiche jamais) ;
   - dire : rien à attendre (messageHandlers). Les réponses longues reviennent par window.__httpDone, soldeLogoDone, soldeZb.
   Et la réserve : chaque écriture de localStorage est aussi gardée dans un fichier de l'app (Reserve.swift). iOS peut vider localStorage,
   pas ce fichier ; au lancement, le plus récent des deux fait foi. */
(() => {
  'use strict';
  const H = window.webkit.messageHandlers.solde, fen = window.prompt.bind(window);
  const dire = (n, ...a) => { H.postMessage([n, ...a]); };
  const demander = (n, ...a) => { const r = JSON.parse(fen('solde', JSON.stringify([n, ...a])) || '{"e":"pont fermé"}'); if (r.e) throw new Error(r.e); return r.v; };
  const B = {};
  ['saveFile', 'shareFile', 'shareImage', 'sharePdf', 'lockAvailable', 'notifAllowed', 'replyPull', 'aiKeyHint', 'aiSetKey', 'mirrorState', 'mirrorSet', 'mirrorPair', 'mirrorForget', 'mirrorTake'].forEach(n => { B[n] = (...a) => demander(n, ...a); });
  ['setLock', 'setPlan', 'setWidgets', 'setAlerts', 'askNotif', 'setReply', 'setQuick', 'test', 'test2', 'logo', 'aiClear', 'aiAsk', 'mirrorPut', 'get', 'post', 'zbOpen', 'zbRefresh'].forEach(n => { B[n] = (...a) => dire(n, ...a); });
  Object.defineProperty(window, 'AndroidBridge', { value: Object.freeze(B) });

  const L = window.localStorage, P = Storage.prototype, lire = P.getItem, set = P.setItem, rem = P.removeItem, clr = P.clear, NK = 'solde.ios.n';
  let n = Number(lire.call(L, NK)) || 0;
  const tout = () => { const d = {}; for (let i = 0; i < L.length; i++) { const k = L.key(i); if (k !== NK) d[k] = lire.call(L, k); } return d; };
  const note = () => { n++; try { set.call(L, NK, String(n)); } catch (e) {} };
  try {
    const r = demander('reserveLire', n);
    if (r && r.d) { clr.call(L); Object.keys(r.d).forEach(k => set.call(L, k, r.d[k])); n = r.n; set.call(L, NK, String(n)); }
    else if (r && r.envoyer) dire('reserveTout', tout(), n);
  } catch (e) {}
  P.setItem = function (k, v) { set.call(this, k, v); if (this === L) { note(); dire('reserveEcrire', String(k), String(v), n); } };
  P.removeItem = function (k) { rem.call(this, k); if (this === L) { note(); dire('reserveEcrire', String(k), null, n); } };
  P.clear = function () { clr.call(this); if (this === L) { n++; set.call(L, NK, String(n)); dire('reserveTout', {}, n); } };

  /* petit choc sous le doigt, comme la vibration d'Android */
  if (!navigator.vibrate) navigator.vibrate = () => { dire('choc'); return true; };
  /* fond sombre (Noir OLED) : la barre d'état passe en clair */
  const theme = () => dire('theme', document.documentElement.classList.contains('oled'));
  document.addEventListener('DOMContentLoaded', () => { new MutationObserver(theme).observe(document.documentElement, { attributes: true, attributeFilter: ['class'] }); theme(); });
})();

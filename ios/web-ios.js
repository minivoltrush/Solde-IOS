/* iPhone · ce que l'interface de Solde-app n'a pas à savoir (ajouté par outils/adapter.py avant le démarrage).
   Le clavier décimal d'iOS n'a pas de signe moins : un bouton ± au-dessus du clavier pour les soldes, seuls montants saisis qui peuvent être négatifs. */
const IOS_NEG = '[id^="u-"],#b-bal';
const iosPm = document.createElement('button'); iosPm.id = 'ios-pm'; iosPm.type = 'button'; iosPm.textContent = '±'; iosPm.setAttribute('aria-label', 'Changer le signe : solde négatif'); iosPm.hidden = true; document.body.appendChild(iosPm);
document.addEventListener('focusin', e => { iosPm.hidden = !(e.target.matches && e.target.matches('input') && e.target.matches(IOS_NEG)); });
document.addEventListener('focusout', () => { setTimeout(() => { const a = document.activeElement; if (!a || !a.matches(IOS_NEG)) iosPm.hidden = true; }, 60); });
/* le champ garde la main : le clavier ne se referme pas */
['pointerdown', 'mousedown', 'touchstart'].forEach(t => iosPm.addEventListener(t, e => e.preventDefault(), { passive: false }));
iosPm.addEventListener('pointerup', () => { const i = document.activeElement; if (!i || !i.matches(IOS_NEG)) return;
  i.value = /^\s*[-−]/.test(i.value) ? i.value.replace(/^\s*[-−]\s*/, '') : '-' + i.value.trim(); i.dispatchEvent(new Event('input', { bubbles: true })); });

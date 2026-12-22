#!/usr/bin/env python3
"""Le pont de l'iPhone (ios/Solde/pont.js) avec la vraie page, dans Chrome : un faux Pont.swift répond. Aucun Mac nécessaire.
   python3 test/pont.py : doit finir par « PONT : tout va bien ». Vérifie que tout appel de l'app existe côté iPhone, que la réserve
   rend les données perdues, et que chaque écran s'ouvre sans erreur avec la politique de contenu de la page."""
import http.server, json, os, re, sys, threading, functools
from playwright.sync_api import sync_playwright
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W = R + '/ios/Solde/web'; sys.path.insert(0, R)
rates, n = [], 0
def ok(c, m):
    global n; n += 1
    if not c: rates.append(m); print('ÉCHEC :', m)
pont, swift, app = open(R + '/ios/Solde/pont.js').read(), open(R + '/ios/Solde/Pont.swift').read(), open(W + '/app.js').read()
noms = set(re.findall(r"'(\w+)'", ' '.join(re.findall(r"\[('.*?')\]\.forEach", pont)))) | {'reserveLire', 'reserveTout', 'reserveEcrire', 'theme', 'choc'}
cas = set(re.findall(r'case "(\w+)"', swift))
ok(noms == cas, f'pont.js et Pont.swift d\'accord : {sorted(noms ^ cas)}')
appels = set(re.findall(r'\b(?:BR|AndroidBridge)\.(\w+)', app)); print('appels de la page absents du pont iPhone (la page s\'en passe) :', ' '.join(sorted(appels - noms)) or 'aucun')

# les règles de Solde-app (test/invariants.js, § 10), sur le code Swift
lit = lambda f: open(R + '/ios/' + f).read(); tout = {f: lit('Solde/' + f) for f in os.listdir(R + '/ios/Solde') if f.endswith('.swift')}
ok(sorted(f for f, t in tout.items() if 'Coffre.lire(' in t) == ['Ecran.swift', 'Reseau.swift'] and 'Coffre.lire' not in swift, 'clés : lues seulement par le réseau (Claude) et le miroir, jamais par le pont')
ok(swift.count('Coffre.indice') == 2 and 's.suffix(4)' in tout['Coffre.swift'], 'clé Claude : la page n\'en reçoit que la fin')
ok('api.anthropic.com/v1/messages")!' in tout['Reseau.swift'] and 'api.anthropic' not in str(re.findall(r'permis = \[.*?\]', tout['Reseau.swift'])), 'la page n\'appelle pas Claude sans passer par aiAsk')
ok('^(update|recap|week|bilan|invest|savings|patri|wrap|line:[A-Za-z0-9.=^_-]{1,30})$' in lit('Commun/Groupe.swift') and 'guard Action.permise(a)' in tout['Ecran.swift'], 'actions : liste blanche avant la page')
ok(all('http://' not in t for t in tout.values()), 'aucune adresse en clair')

class Muet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
S = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Muet, directory=W)); threading.Thread(target=S.serve_forever, daemon=True).start()
U = f'http://127.0.0.1:{S.server_port}/index.html'
FAUX = """(() => { const J = window.__j = []; window.webkit = { messageHandlers: { solde: { postMessage: a => { JSON.stringify(a); J.push(a); } } } };
  const V = { lockAvailable: true, notifAllowed: true, replyPull: '[]', aiKeyHint: '', saveFile: 'Fichiers, dossier Solde', mirrorState: '{"on":false,"run":false,"paired":false,"code":"","left":0,"n":0,"last":0,"pc":"","in":false,"seen":0,"wait":false,"no":0}', reserveLire: window.__r || null };
  window.prompt = (p, t) => { const a = JSON.parse(t); J.push(a); if (p !== 'solde') return null; if (a[0] === 'aiSetKey') return '{"e":"trousseau indisponible"}'; return JSON.stringify({ v: a[0] in V ? V[a[0]] : null }); }; })();"""
etat = open(R + '/solde/test/golden/etat.json').read()
with sync_playwright() as p:
    o = {'args': ['--no-sandbox']}
    if os.path.exists('/usr/bin/google-chrome'): o['executable_path'] = '/usr/bin/google-chrome'
    b = p.chromium.launch(**o); E = []
    def ouvrir(r=None, local=None):
        c = b.new_context(viewport={'width': 393, 'height': 852}, has_touch=True, device_scale_factor=2, locale='fr-FR', timezone_id='Europe/Paris')
        if local: c.add_init_script('if(!localStorage.length)Object.entries(%s).forEach(([k,v])=>localStorage.setItem(k,v))' % json.dumps(local))
        c.add_init_script(f'window.__r={json.dumps(r)};' + FAUX + pont); g = c.new_page()
        g.on('pageerror', lambda e: E.append(str(e))); g.on('console', lambda m: E.append(m.text) if m.type == 'error' and 'favicon' not in (m.location or {}).get('url', '') else None)
        g.goto(U); g.wait_for_timeout(500); return g
    J = lambda g, k: [a for a in g.evaluate('window.__j') if a[0] == k]
    g = ouvrir(); ok(J(g, 'reserveLire')[0][1] == 0, 'premier lancement : la réserve est interrogée')
    g = ouvrir({'n': 41, 'd': {'solde.v2': etat}})
    ok(json.loads(g.evaluate("localStorage.getItem('solde.v2')"))['banks'] == json.loads(etat)['banks'], 'stockage vidé par iOS : les données reviennent de la réserve')
    g.evaluate("localStorage.setItem('x','1')"); a = J(g, 'reserveEcrire')[-1]; ok(a[1:3] == ['x', '1'] and a[3] > 41, 'chaque écriture part vers la réserve, numérotée')
    g.evaluate("localStorage.removeItem('x')"); ok(J(g, 'reserveEcrire')[-1][2] is None, 'effacement transmis')
    ok(g.evaluate("(()=>{try{AndroidBridge.aiSetKey('k');return ''}catch(e){return e.message}})()") == 'trousseau indisponible', 'erreur native : exception dans la page')
    for k in ['setPlan', 'setWidgets', 'setReply', 'setQuick', 'theme']: ok(J(g, k), k + ' appelé à l\'ouverture')
    pl = J(g, 'setPlan')[-1]; ok(isinstance(json.loads(pl[1]), list) and [type(x) for x in pl[2:]] == [bool, int, int, bool], 'setPlan : plan, activé, heure, minute, lundi')
    json.dump({'plan': json.loads(pl[1]), 'widgets': json.loads(J(g, 'setWidgets')[-1][1])}, open(os.environ.get('SORTIE', '/dev/null'), 'w'), ensure_ascii=False)
    g.evaluate("window.soldeInsets(59, 24, 0)")
    for t in g.eval_on_selector_all('[data-a="tab"]', 'L=>L.map(e=>e.dataset.v)'):
        g.evaluate("v=>{const b=document.createElement('button');b.dataset.a='tab';b.dataset.v=v;document.body.append(b);b.click();b.remove()}", t); g.wait_for_timeout(250)
        if os.environ.get('VUES'): g.screenshot(path=f"{os.environ['VUES']}/{t}.png")
    g = ouvrir(local={'solde.v2': etat, 'solde.ios.n': '7'}); ok(J(g, 'reserveLire')[0][1] == 7, 'le compteur part avec la question')
    ok(not E, 'aucune erreur de page : ' + ' | '.join(E[:4])); b.close()
print(f'PONT : {len(rates)} échec(s) sur {n}' if rates else f'PONT : tout va bien ({n} vérifications)'); sys.exit(1 if rates else 0)

#!/usr/bin/env python3
"""L'interface de l'iPhone : solde/ (copie exacte de Solde-app) + les remplacements de TEXTES, assemblés par le build.py de Solde-app,
   puis copiés dans ios/Solde/web/. Chaque remplacement doit trouver son texte le nombre de fois prévu : si Solde-app change une phrase,
   la commande s'arrête et nomme la phrase à revoir. À la fin, aucun mot d'Android ne doit rester à l'écran.
   python3 outils/adapter.py          construit ios/Solde/web/
   python3 outils/adapter.py --garder  garde aussi le dossier de travail (build/adapte, pour les tests Node)"""
import os, re, shutil, subprocess, sys
ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, TMP, WEB = os.path.join(ICI, 'solde'), os.path.join(ICI, 'build', 'adapte'), os.path.join(ICI, 'ios', 'Solde', 'web')
DEPOT = 'minivoltrush/Solde-IOS'
N = None  # autant de fois qu'il s'en trouve, une au moins

# partout dans l'interface
COMMUN = [
    ("l\\'app Android", "l\\'app iPhone"), ("l'app Android", "l'app iPhone"),
    ('Image enregistrée dans Images › Solde', 'Image prête à partager'),
    ('dans Téléchargements', 'dans Fichiers, dossier Solde'), ('Dans Téléchargements', 'Dans Fichiers, dossier Solde'),
]
TEXTES = {
    'build.py': [
        # la page est servie par l'app (solde-web:), pas par des fichiers
        (" file:", " solde-web:", N),
        # iOS agrandit la page au toucher d'un petit champ : non
        ('initial-scale=1,viewport-fit=cover', 'initial-scale=1,maximum-scale=1,viewport-fit=cover', 1),
    ],
    'src/ui/reglages/reglages.js': [("'Empreinte ou code du téléphone à l\\'ouverture", "'Face ID, Touch ID ou code de l\\'iPhone à l\\'ouverture", 1)],
    'src/ui/reglages/notifications.js': [('Notifications bloquées par Android : autorisez-les dans les réglages du téléphone.</div>',
        'Notifications pas encore autorisées sur cet iPhone. <button class="link" data-a="iosNotif">Les autoriser</button></div>', 1),
        ("  staleDays: v =>", "  iosNotif: () => { BR.askNotif(); return true; },\n  staleDays: v =>", 1)],
    'src/ui/ia/page.js': [("Chiffrée par le coffre-fort d'Android, avec une clé qui ne peut pas en sortir.", "Gardée dans le trousseau de l'iPhone, qui ne la transmet à aucun autre appareil.", 1)],
    'src/ui/historique/reconstitution.js': [("where = 'Téléchargements'", "where = 'Fichiers, dossier Solde'", 1), ("(where || 'Téléchargements')", "(where || 'Fichiers, dossier Solde')", 1)],
    'src/ui/android/reponse.js': [
        ("Dans l'app de votre banque, tirez le volet et touchez la tuile Solde : une carte s'ouvre par-dessus, un champ par compte. Vous recopiez le chiffre que vous avez sous les yeux, c'est enregistré.",
         "Dans l'app de votre banque, lancez « Saisir un solde » : iOS demande le compte et le montant par-dessus, sans ouvrir Solde. Vous recopiez le chiffre que vous avez sous les yeux, c'est enregistré.", 1),
        ("Pour l\\'ajouter : tirez le volet, touchez le crayon, glissez la tuile Solde.",
         "Où le placer : le bouton Action (Réglages de l\\'iPhone › Bouton Action › Raccourci), le Centre de contrôle, ou « Dis Siri, saisir un solde dans Solde ».", 1),
        ("<span class=\"grow\">Ajouter la tuile Solde au volet<span class=\"sub\">Android vous demande de confirmer</span></span>", "<span class=\"grow\">Ajouter le raccourci</span>", 1),
        ("« Fixer la semaine ». Glissez-en un pour l'épingler.", "« Fixer la semaine ».", 1),
    ],
    'src/ui/reglages/mise-a-jour-app.js': [
        ("const REPO = 'minivoltrush/Solde-app'", "const REPO = '" + DEPOT + "'", 1),
        (">Installer</button>", ">Voir la version</button>", 1),
        # une copie iPhone est signée par le compte Apple de la personne : rien à comparer
        ("  if (!s.sha) return '';", "  if (!s.sha) return '<div class=\"mut\" style=\"font-size:13px;line-height:1.45\">Copie installée avec votre compte Apple. N\\'installez Solde que depuis ' + REPO_URL.slice(8) + '.</div>';", 1),
    ],
    'src/ui/aide/fonctions.js': [
        ("dans l\\'app de votre banque, tirez le volet et touchez la tuile Solde. Une carte s\\'ouvre par-dessus,", "dans l\\'app de votre banque, lancez « Saisir un solde » (bouton Action, Centre de contrôle ou Siri). iOS le demande par-dessus,", 1),
        ("Pour ajouter la tuile : Réglages › Notifications, Saisie rapide.", "Pour le placer : Réglages › Notifications, Saisie rapide.", 1),
        ("dans le dépôt minivoltrush/Solde-app : chaque version y est compilée et signée automatiquement. N\\'installez l\\'APK que depuis ses releases.", "dans le dépôt " + DEPOT + " : chaque version y est compilée automatiquement. N\\'installez Solde que depuis ses releases, ou depuis votre propre Xcode.", 1),
        ("« Installer » ouvre sa page sur GitHub ;", "« Voir la version » ouvre sa page sur GitHub ;", 1),
        ("les cours et Claude passent par le code Android, limité", "les cours et Claude passent par le code natif, limité", 1),
        (" Android peut espacer ces lectures pour la batterie.", " iOS décide du moment exact et les espace pour la batterie.", 1),
        ("enregistre le diagramme dans Images › Solde et ouvre le partage ;", "ouvre le partage (« Enregistrer l\\'image » la met dans Photos) ;", 1),
        ("environ tous les quarts d\\'heure, téléphone allumé seulement ;", "environ toutes les demi-heures ;", 1),
        ("prochaines opérations, un titre, un compte, patrimoine, mise à jour rapide.", "un titre, un compte, patrimoine, mise à jour rapide. Reste à vivre et semaine existent aussi pour l\\'écran verrouillé.", 1),
    ],
}
# phrases entières retirées ou réécrites dans l'Aide (de tel début à telle fin, bornes comprises)
PHRASES = {'src/ui/aide/fonctions.js': [
    ("'Réglages › Journal des versions dit si votre copie est l\\'officielle", "ne lui confiez pas vos données.', ", "'Sur iPhone, c\\'est votre compte Apple qui signe la copie : iOS n\\'ouvre qu\\'une app signée pour votre appareil. Avec un compte gratuit, la signature se renouvelle tous les 7 jours ; vos données restent.', "),
    ("'Android refuse d\\'installer une mise à jour", "sans que vous la désinstalliez.', ", ""),
]}
LIGNES_IOS = ['iPhone : première version, avec widgets, écran verrouillé, Face ID et saisie par Siri ou le bouton Action.', 'iPhone : vos données d\\\'Android se reprennent par une sauvegarde (Réglages › Sauvegarde et export).']
# ce qui a le droit de rester : code et commentaires, anciennes versions du journal
RESTE = re.compile(r"AndroidBridge|/\*.*?\*/|//[^\n]*", re.S)
MOTS = re.compile(r"[^\n]{0,60}(Android\b|Téléchargements|\btuile\b|\bvolet\b|\bAPK\b|Play Protect|Keystore)[^\n]{0,60}")

def lire(p): return open(p, encoding='utf-8').read()
def ecrire(p, t): open(p, 'w', encoding='utf-8').write(t)
def stop(m): sys.exit('ADAPTER : ' + m)

def main():
    shutil.rmtree(TMP, ignore_errors=True); shutil.copytree(SRC, TMP)
    ui = [os.path.join(d, f) for d, _, F in os.walk(os.path.join(TMP, 'src', 'ui')) for f in F]
    vus = {a: 0 for a, _ in COMMUN}
    for p in ui:
        t = lire(p); o = t
        if p.endswith('journal-des-versions.js'): continue
        for a, b in COMMUN: vus[a] += t.count(a); t = t.replace(a, b)
        if t != o: ecrire(p, t)
    for a, n in vus.items():
        if not n: stop('texte commun introuvable : ' + a)
    for f, L in TEXTES.items():
        p = os.path.join(TMP, f); t = lire(p)
        for a, b, n in L:
            k = t.count(a)
            if (n is None and not k) or (n is not None and k != n): stop('%s : « %s » trouvé %d fois (attendu : %s)' % (f, a[:90], k, n or 'une au moins'))
            t = t.replace(a, b)
        for deb, fin, b in PHRASES.get(f, []):
            i = t.find(deb); j = t.find(fin, i)
            if i < 0 or j < 0: stop('%s : phrase introuvable, « %s »' % (f, deb[:90]))
            t = t[:i] + b + t[j + len(fin):]
        ecrire(p, t)
    # le contrôle du code Java n'a pas d'objet ici : celui du code Swift est dans test/pont.py
    p = os.path.join(TMP, 'test/invariants.js'); t = lire(p); i = t.index('  /* 10. Sécurité Android'); ecrire(p, t[:i] + t[t.index('  if (known.n)', i):])
    # journal des versions : les lignes propres à l'iPhone, dans l'entrée de la version reprise
    p = os.path.join(TMP, 'src/ui/reglages/journal-des-versions.js'); t = lire(p); a = 'const LOG = [\n'
    i = t.index(a); j = t.index("']],\n", i); ecrire(p, t[:j] + "', '" + "', '".join(LIGNES_IOS) + t[j:])
    # ce qui n'existe que sur iPhone : le signe moins absent du clavier décimal, les gestes
    p = os.path.join(TMP, 'src/ui/socle/demarrage.js'); ecrire(p, lire(os.path.join(ICI, 'ios', 'web-ios.js')).rstrip('\n') + '\n' + lire(p))
    p = os.path.join(TMP, 'src/style.css'); ecrire(p, lire(p).rstrip('\n') + '\n' + lire(os.path.join(ICI, 'ios', 'web-ios.css')))
    reste = []
    for p in ui:
        if p.endswith('journal-des-versions.js'): continue
        reste += [os.path.relpath(p, TMP) + ' : …' + m.group(0) + '…' for m in MOTS.finditer(RESTE.sub('', lire(p)))]
    if reste: stop('des mots d\'Android restent à l\'écran :\n' + '\n'.join(reste))
    r = subprocess.run([sys.executable, 'build.py'], cwd=TMP, capture_output=True, text=True)
    if r.returncode: stop('build.py : ' + r.stderr)
    if 'file:' in lire(os.path.join(TMP, 'web', 'index.html')): stop('file: reste dans la politique de contenu')
    shutil.rmtree(WEB, ignore_errors=True); shutil.copytree(os.path.join(TMP, 'web'), WEB)
    # la version de l'app iPhone est celle de l'interface reprise
    p = os.path.join(ICI, 'project.yml'); ecrire(p, re.sub(r'(MARKETING_VERSION: )"[\d.]+"', r'\g<1>"' + lire(os.path.join(SRC, 'VERSION')).split()[0] + '"', lire(p)))
    if '--garder' not in sys.argv: shutil.rmtree(TMP)
    print('interface iPhone :', len(os.listdir(WEB)), 'fichiers, Solde', lire(os.path.join(SRC, 'VERSION')).split()[0])

main()

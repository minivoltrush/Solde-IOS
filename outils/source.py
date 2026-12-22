#!/usr/bin/env python3
"""La source de Solde pour SideStore et AltStore (source.json de la release) : l'app s'installe et se met à jour depuis le magasin.
   python3 outils/source.py 4.3.13 Solde.ipa > source.json ; --notes : les nouveautés de la dernière entrée du journal."""
import datetime, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
t = open(R + '/ios/Solde/web/app.js', encoding='utf-8').read(); i = t.index('const LOG = ['); e = t[i:t.index(']]', i)]
L = [x.replace("\\'", "'") for x in re.findall(r"'((?:[^'\\]|\\.)*)'", e[e.index('[', e.index('[', 14) + 1):])]
notes = '\n'.join('- ' + x for x in L if not x.startswith('◇'))
if '--notes' in sys.argv: print(notes); sys.exit()
v, ipa = sys.argv[1:3]; u = 'https://github.com/minivoltrush/Solde-IOS'; ic = 'https://raw.githubusercontent.com/minivoltrush/Solde-IOS/main/ios/Solde/Assets.xcassets/AppIcon.appiconset/icone.png'
print(json.dumps({'name': 'Solde', 'identifier': 'io.github.minivoltrush.solde.source', 'iconURL': ic, 'website': u, 'apps': [{
    'name': 'Solde', 'bundleIdentifier': 'io.github.minivoltrush.solde', 'developerName': 'minivoltrush', 'subtitle': 'Reste à vivre jusqu\'à la paie', 'iconURL': ic, 'tintColor': '#2236D9',
    'localizedDescription': 'Ce qu\'il vous reste jusqu\'à la prochaine paie. Tout reste sur l\'iPhone.',
    'versions': [{'version': v, 'date': datetime.date.today().isoformat(), 'localizedDescription': notes, 'downloadURL': u + '/releases/latest/download/Solde.ipa', 'size': os.path.getsize(ipa), 'minOSVersion': '17.0'}],
    'appPermissions': {'entitlements': ['com.apple.security.application-groups'], 'privacy': {
        'NSFaceIDUsageDescription': 'Déverrouiller Solde.', 'NSCameraUsageDescription': 'Photographier un relevé à reprendre dans Solde.',
        'NSPhotoLibraryAddUsageDescription': 'Enregistrer dans Photos l\'image que vous partagez.', 'NSLocalNetworkUsageDescription': 'Afficher vos données sur votre PC, relié au partage de connexion de cet iPhone.'}}}], 'news': []}, ensure_ascii=False, indent=1))

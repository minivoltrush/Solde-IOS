# Solde pour iPhone : contexte du projet

Portage iPhone de **Solde-app** (`minivoltrush/Solde-app`, Android). iPhone seulement (`TARGETED_DEVICE_FAMILY = 1`), iOS 17 au moins. L'interface et les calculs sont ceux de Solde-app, repris tels quels ; ce dépôt n'écrit que la coquille native et l'adaptation des textes.

## Règles

- Répondre en français, court et direct. Les règles de travail et de produit de Solde-app (`CLAUDE.md` là-bas) valent ici : ton, direction artistique, fonctions rejetées, « le calcul doit faire foi ».
- **Ne jamais modifier `solde/` ni `ios/Solde/web/` à la main** : le premier est une copie, le second est généré. Un changement de produit se fait dans Solde-app, puis se reprend. Un changement propre à l'iPhone va dans `outils/adapter.py`, `ios/web-ios.js` ou `ios/web-ios.css`.
- La version est celle de Solde-app (`solde/VERSION`) ; le numéro de build est celui de la compilation.
- **Aucun secret dans le dépôt**, aucun certificat, aucune donnée réelle (`solde/test/golden/etat.json` est fictif). L'IPA sort non signé : chacun le signe avec son compte.
- **Clés** (Claude, miroir) : trousseau seulement (`Coffre.swift`), jamais rendues à la page (4 derniers caractères au plus), jamais dans l'App Group ni les fichiers.
- **La page n'a aucun réseau** ; `Reseau.permis` est la liste fermée, redirections comprises. Le pont ne répond qu'à la fenêtre principale de `solde-web://app`.
- Entrées dans l'app (widget, `solde://`, notification, Siri) : `Action.permise`, liste blanche identique à `MainActivity.runAction`.
- CI : actions épinglées par commit, jeton en lecture sauf pour publier, aucun déclenchement par pull request.

## Suivre une version de Solde-app

```
python3 outils/reprendre.py ../solde-app   # copie src/, build.py et les tests Node dans solde/
python3 outils/adapter.py --garder         # textes iPhone, ios/Solde/web/, version du projet (build/adapte gardé pour les tests)
(cd build/adapte && node test/run.js)      # « 0 échecs »
python3 test/pont.py                       # « PONT : tout va bien » (Playwright)
```

- `adapter.py` s'arrête si un texte à remplacer a changé, ou si un mot d'Android reste à l'écran : corriger son entrée (`COMMUN`, `TEXTES`, `PHRASES`).
- `LIGNES_IOS` : les lignes propres à l'iPhone, ajoutées à l'entrée du journal de la version reprise. À vider ou réécrire à chaque reprise.
- `pont.py` liste les appels du pont absents ici : un nouvel appel de Solde-app s'ajoute dans `pont.js` **et** `Pont.swift` (le test vérifie qu'ils sont d'accord).
- Une règle changée en Java (cours de la veille, récap, actions, protocole du miroir) se reporte en Swift ; les fichiers disent à quoi ils correspondent.

## Tests

- Partout : `test/run.js` (calculs), `test/pont.py` (la vraie page avec un faux natif, dans Chrome).
- Sur Mac, et à chaque push par GitHub Actions : `node test/miroir.js` (le serveur du miroir, 65 vérifications, le PC joué par le test), `ios/Tests` (règles natives, widgets dessinés en images), `ios/TestsUI` (app lancée dans le simulateur). L'artefact `captures` contient les images et `erreurs.txt`.
- Ce que le simulateur ne vérifie pas : Face ID réel, réveils en arrière-plan, partage de connexion, signature par SideStore. À essayer sur un iPhone.

## Carte

| Dossier | Contenu |
| --- | --- |
| `solde/` | copie exacte de Solde-app (`VERSION` : numéro et commit) |
| `outils/` | reprise, adaptation, source pour SideStore, banc du miroir |
| `ios/Commun/` | app et widgets : App Group (`Groupe`), montants, cours Yahoo, résumé des widgets (`Resume`), Siri (`Intentions`) |
| `ios/Solde/` | l'app : `App` (lancement), `Ecran` (page, bords, clavier, verrou, retour), `Pont` + `pont.js`, `Reserve` (données), `Coffre` (trousseau), `Reseau`, `Fichiers`, `Notifs`, `Fond` (réveils), `Miroir` (PC), `Zebra` (collections) |
| `ios/Widgets/` | `Vues` (dessins, d'après `WidgetKit.java`) et `Widgets` (réglages, rafraîchissement) |
| `project.yml` | projet Xcode, pour XcodeGen ; `Solde.xcodeproj` n'est jamais committé |

### Décisions

- **Le pont garde le nom `AndroidBridge`** : la page n'a pas à savoir où elle tourne. Appel avec réponse : `window.prompt('solde', …)`, intercepté par `Pont.swift` (seul moyen synchrone de WKWebView) ; sans réponse : `messageHandlers.solde`.
- **Données en double** : iOS peut vider `localStorage`. Chaque écriture part aussi dans un fichier (`Reserve`), numérotée (`solde.ios.n`) ; au lancement, le côté le plus avancé fait foi.
- **Bords et clavier** : `Toile` annule `safeAreaInsets`, la page reçoit les marges par `soldeInsets(haut, bas, clavier)`, comme sur Android.
- **Notifications** : iOS ne laisse pas écrire le texte au moment de l'envoi. Le plan est posé d'avance (50 jours sur les 64 qu'iOS garde) et refait à chaque changement.
- **App Group** : SideStore et AltStore le renomment ; `Groupe.nom` lit `ALTAppGroups`. Sans lui, l'app marche et les widgets restent vides.
- **Synchronisation bancaire** (Enable Banking) non portée : en pause dans Solde-app (`SY_ON = false`).

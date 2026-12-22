# Solde pour iPhone

**Combien je peux dépenser jusqu'à ma prochaine paie**, et où en est mon patrimoine. C'est [Solde](https://github.com/minivoltrush/Solde-app) (Android) portée sur iPhone : mêmes écrans, mêmes calculs, mêmes données. Tout reste sur le téléphone, sans compte ni serveur.

iPhone sous iOS 17 ou plus. Pas de version iPad ni Mac.

## Installer

Apple n'autorise pas l'installation d'un fichier téléchargé comme sur Android : l'app doit être signée avec **votre** compte Apple. Trois façons :

| | Il faut | Durée d'une signature | Coût |
| --- | --- | --- | --- |
| **A. SideStore** | un PC ou un Mac, une seule fois | 7 jours, renouvelée depuis l'iPhone | gratuit |
| **B. Xcode** | un Mac | 7 jours, à relancer depuis le Mac | gratuit |
| **C. Compte développeur** | A ou B, avec un compte payant | 1 an | 99 $ par an |

Avec un compte gratuit, [Apple limite](https://developer.apple.com/support/compare-memberships) à 3 apps installées ainsi par iPhone et 10 identifiants par semaine ; Solde en prend deux (l'app et ses widgets). Une signature expirée n'efface rien : l'app ne s'ouvre plus tant qu'elle n'est pas renouvelée.

### A. Avec SideStore, sans Mac

1. Installez SideStore en suivant [son guide](https://docs.sidestore.io/docs/installation/prerequisites) : l'outil iloader sur le PC, l'app LocalDevVPN sur l'iPhone, un câble USB. Le PC ne sert plus ensuite.
2. Sur l'iPhone : **Réglages › Général › VPN et gestion de l'appareil**, faites confiance à votre compte ; puis **Réglages › Confidentialité et sécurité › Mode développeur**, activez-le (l'iPhone redémarre).
3. Dans SideStore, onglet **Sources**, ajoutez :
   `https://github.com/minivoltrush/Solde-IOS/releases/latest/download/source.json`
   puis installez Solde. Ou téléchargez `Solde.ipa` depuis la [dernière version](../../releases/latest) et ouvrez-le avec SideStore (onglet **My Apps**, bouton **+**).
4. Avant 7 jours, ouvrez SideStore avec LocalDevVPN connecté et touchez le compteur de jours de Solde. SideStore essaie aussi de le faire seul.

Si SideStore demande quoi faire des extensions, **gardez-les** : ce sont les widgets.

### B. Avec un Mac et Xcode

```
brew install xcodegen
git clone https://github.com/minivoltrush/Solde-IOS && cd Solde-IOS
xcodegen && open Solde.xcodeproj
```

1. Dans Xcode, **Settings › Accounts**, ajoutez votre compte Apple.
2. Pour chacune des cibles **Solde** et **SoldeWidgets**, onglet **Signing & Capabilities**, choisissez votre équipe (« Personal Team »).
3. Si Xcode dit que l'identifiant est déjà pris, remplacez `io.github.minivoltrush` par un nom à vous partout dans `project.yml`, `ios/Commun/Groupe.swift` et `ios/Solde/Fond.swift`, puis relancez `xcodegen`.
4. Branchez l'iPhone, activez son mode développeur (étape A.2), choisissez-le en haut de la fenêtre, puis **Produit › Exécuter** (⌘R).

### C. Avec un compte développeur

Mêmes étapes que A ou B, avec un compte du programme Apple Developer : la signature tient un an. Il ouvre aussi TestFlight (**Product › Archive**, puis **Distribute App**) pour installer sans câble et partager l'app.

## Reprendre ses données d'Android

1. Sur Android : **Réglages › Sauvegarde et export › Exporter**, et envoyez-vous le fichier (Drive, mail, câble).
2. Sur l'iPhone, enregistrez-le dans l'app Fichiers.
3. Dans Solde iPhone : **Réglages › Sauvegarde et export › Importer**.

La clé Claude ne voyage jamais dans une sauvegarde : il faut la saisir de nouveau. Les deux téléphones ne se synchronisent pas.

## Ce qui change par rapport à Android

| | Sur iPhone |
| --- | --- |
| Notification du jour | Posée jusqu'à 50 jours à l'avance, puis un rappel d'ouvrir l'app. Saisie des soldes dans la notification : appui long, puis le nom du compte. |
| Tuile de saisie rapide | « Saisir un solde » dans Siri, l'app Raccourcis et le bouton Action, sans ouvrir Solde. Sous iOS 18, un bouton « Mes soldes » dans le Centre de contrôle. |
| Widgets | Les six d'Android, plus trois sur l'écran verrouillé (reste à vivre, semaine, mise à jour). iOS décide de la fréquence des cours. |
| Alertes de cours, récap du vendredi | Vérifiés quand iOS réveille l'app, sans garantie d'heure. Le récap arrive toujours à 18 h 05, avec ses chiffres si l'app a pu les lire. |
| Verrou | Face ID, Touch ID ou code ; contenu caché dans le sélecteur d'apps. |
| Fichiers exportés | App Fichiers, **Sur mon iPhone › Solde**. |
| Vers le PC | Même lien que sur Android, par le partage de connexion (Wi-Fi ou câble), Solde ouverte à l'écran. |
| Synchronisation bancaire | Absente : elle est en pause sur Android aussi. |

## Vérifier sa copie

Les notes de chaque version donnent le SHA-256 de `Solde.ipa`, compilée par GitHub à partir de ce code. Elle est publiée sans signature : c'est votre compte qui la signe.

## Vie privée

La page de l'app n'a aucun accès au réseau. Le code natif ne contacte que Yahoo Finance (cours), GitHub (versions), Frankfurter (change), OpenFIGI (ISIN), l'Insee (inflation), les sites des banques si vous activez leurs logos, et Claude si vous donnez votre clé. Cette clé est dans le trousseau de l'iPhone et n'est jamais rendue à la page.

## Pour le code

[CLAUDE.md](CLAUDE.md) décrit l'architecture, les tests et comment suivre une nouvelle version de Solde-app.

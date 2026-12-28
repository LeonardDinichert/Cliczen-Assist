# Cliczen Assistance

L’application par laquelle les clients de [Cliczen](https://www.cliczen.ch/) demandent de l’aide informatique.
*The app Cliczen’s clients use to ask for IT support. [English below](#english).*

## Télécharger

| Ordinateur | Fichier |
|---|---|
| Windows 10 ou 11 (64 bits) | [**Cliczen-Assistance-Setup.exe**](../../releases/latest/download/Cliczen-Assistance-Setup.exe) |
| Mac, Intel ou Apple | [**Cliczen-Assistance-Mac.pkg**](../../releases/latest/download/Cliczen-Assistance-Mac.pkg) |

Ces liens donnent toujours la dernière version. Les précédentes sont dans [Releases](../../releases), avec leur empreinte SHA-256.

## Installer à la main

1. Ouvrez le fichier et suivez les étapes. Il faut un compte administrateur.
2. L’application s’ouvre. Entrez les **5 chiffres** donnés par Cliczen, puis le nom de la personne.
3. Faites un essai : `Ctrl + Maj + F1` sur Windows, `Ctrl + Option + Cmd + A` sur Mac.

Si le système dit ne pas connaître l’éditeur, vérifiez que le fichier vient bien de cette page. Sur Mac : **Réglages Système → Confidentialité et sécurité → Ouvrir quand même**.

Au premier usage, le Mac demande l’accès au micro (pour dicter) et à l’enregistrement de l’écran (pour les captures). Après avoir autorisé l’écran, l’application doit redémarrer.

## Installer avec NinjaOne

L’ordinateur se relie alors tout seul : aucun code à taper.

1. **Windows** : ajoutez `Cliczen-Assistance-Setup.exe` comme installation, avec le paramètre `/S`, en tant que *System*. **Mac** : le `.pkg`, sans paramètre.
2. Créez un champ d’appareil de type texte `cliczenFingerprint`, que les scripts peuvent écrire et que l’API peut lire.
3. Ajoutez les scripts du dossier [`ninjaone`](ninjaone) et lancez-les **chaque jour**, en tant que *System* :

| Script | Paramètre |
|---|---|
| `inscrire-windows.ps1` | `-ServerUrl https://assist.cliczen.ch` |
| `installer-mac.sh` | `--server-url https://assist.cliczen.ch` |

Code de sortie `0` : tout va bien. `2` : paramètre manquant ou script lancé sans droits d’administrateur. `3` : outil NinjaOne introuvable. `6` : champ `cliczenFingerprint` absent ou non modifiable. Un autre code : appelez Cliczen.

## Désinstaller

Windows : **Paramètres → Applications → Cliczen Assistance → Désinstaller**. Mac : quittez l’application depuis la barre des menus, puis mettez-la à la corbeille.

---

## English

**Download:** [Windows 10 or 11, 64-bit](../../releases/latest/download/Cliczen-Assistance-Setup.exe) · [Mac, Intel or Apple](../../releases/latest/download/Cliczen-Assistance-Mac.pkg). These links always give the latest version.

**By hand:** open the file as an administrator, then type the **5 digits** given by Cliczen and the person’s name. To try it: `Ctrl + Shift + F1` on Windows, `Ctrl + Option + Cmd + A` on Mac. If the system does not know the publisher, check that the file came from this page; on a Mac, use **System Settings → Privacy & Security → Open Anyway**. The app is in English on a computer in English, and the language can be changed in its settings.

**With NinjaOne:** install the `.exe` with `/S` as *System* (the `.pkg` needs no parameter), create a text device field `cliczenFingerprint` that scripts can write and the API can read, then run the script of the [`ninjaone`](ninjaone) folder every day as *System*, with the parameter shown in the table above. The computer signs in by itself.

© Cliczen. Tous droits réservés. All rights reserved.

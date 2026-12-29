# Cliczen Assist

L’application par laquelle les clients de [Cliczen](https://www.cliczen.ch/) demandent de l’aide informatique.
*The app Cliczen’s clients use to ask for IT support. [English below](#english).*

## Télécharger

| Ordinateur | Fichier |
|---|---|
| Windows 10 ou 11 (64 bits) | [**Cliczen-Assistance-Setup-1.0.1.1.exe**](../../releases/download/v1.0.1.1/Cliczen-Assistance-Setup-1.0.1.1.exe) |
| Mac, Intel ou Apple | [**Cliczen-Assistance-Mac-1.0.1.pkg**](../../releases/download/v1.0.1/Cliczen-Assistance-Mac-1.0.1.pkg) |

La version est dans le nom du fichier. Cette page propose toujours la dernière. Les précédentes sont dans [Releases](../../releases), avec leur empreinte SHA-256.

## Installer à la main

1. Ouvrez le fichier et suivez les étapes. Il faut un compte administrateur.
2. L’ordinateur doit aussi être relié à Cliczen, par le script de NinjaOne ci-dessous. Sans lui, l’application demande un code : n’en cherchez pas, appelez Cliczen.
3. Faites un essai : `Ctrl + Maj + F1` sur Windows, `Ctrl + Option + Cmd + A` sur Mac.

Si le système dit ne pas connaître l’éditeur, vérifiez que le fichier vient bien de cette page. Sur Mac : **Réglages Système → Confidentialité et sécurité → Ouvrir quand même**.

Au premier usage, le Mac demande l’accès au micro (pour dicter) et à l’enregistrement de l’écran (pour les captures). Après avoir autorisé l’écran, l’application doit redémarrer.

## Installer avec NinjaOne

**À régler une seule fois.** Ensuite, NinjaOne installe l’application sur tous les ordinateurs de l’organisation et les relie à Cliczen : aucun code à taper, rien à faire sur chaque poste. Un ordinateur éteint, ou ajouté plus tard, est traité dès qu’il est en ligne.

Essayez d’abord sur un seul ordinateur.

1. **Le champ** : créez un champ d’appareil de type texte `cliczenFingerprint`, que les scripts peuvent écrire et que l’API peut lire.
2. **L’application** : ajoutez une automatisation d’installation, en tant que *System*. **Windows** : `Cliczen-Assistance-Setup-1.0.1.1.exe`, avec le paramètre `/S`, et `inscrire-windows.ps1` comme *Post-script* (onglet *Additional Settings*). **Mac** : le `.pkg`, sans paramètre, avec `inscrire-mac.sh` comme *Post-script*.
3. **Le lien avec Cliczen** : ajoutez d’abord à la bibliothèque les scripts du dossier [`ninjaone`](ninjaone), en tant que *System* :

| Script | Paramètre |
|---|---|
| `inscrire-windows.ps1` | aucun |
| `inscrire-mac.sh` | aucun |

4. **La stratégie** (*policy*) des ordinateurs concernés, dans *Scheduled automations* : l’installation **une fois**, le script **chaque jour**.

**Pourquoi chaque jour ?** Le script ne réinstalle rien. NinjaOne le lance tout seul, en arrière-plan : il remplace la clé secrète de l’ordinateur, pour qu’une clé copiée ne serve pas longtemps. Personne n’est déconnecté.

### Mettre à jour

Les ordinateurs ne cherchent pas les nouvelles versions eux-mêmes : c’est vous qui décidez quand les envoyer.

- **Windows** : dans l’automatisation d’installation, remplacez le `.exe` par le nouveau, et planifiez-la **chaque semaine**. Un ordinateur déjà à jour ne fait rien.
- **Mac** : dans l’automatisation d’installation, remplacez le `.pkg` par le nouveau, puis lancez-la **une fois**.

Si l’application est ouverte, elle se ferme puis revient toute seule. Les messages en cours d’écriture sont gardés ; une dictée en cours est perdue.

### Codes de sortie du script

Code de sortie `0` : tout va bien. `2` : paramètre manquant ou script lancé sans droits d’administrateur. `3` : outil NinjaOne introuvable. `6` : champ `cliczenFingerprint` absent ou non modifiable. Un autre code : appelez Cliczen.

## Désinstaller

Windows : **Paramètres → Applications → Cliczen Assist → Désinstaller**. Mac : quittez l’application depuis la barre des menus, puis mettez-la à la corbeille.

---

## English

**Download:** [Windows 10 or 11, 64-bit](../../releases/download/v1.0.1.1/Cliczen-Assistance-Setup-1.0.1.1.exe) · [Mac, Intel or Apple](../../releases/download/v1.0.1/Cliczen-Assistance-Mac-1.0.1.pkg). The version is in the file name, and this page always offers the latest one.

**By hand:** open the file as an administrator. The computer must also be linked to Cliczen, by the NinjaOne script below. Without it, the app asks for a code: do not look for one, call Cliczen. To try it: `Ctrl + Shift + F1` on Windows, `Ctrl + Option + Cmd + A` on Mac. If the system does not know the publisher, check that the file came from this page; on a Mac, use **System Settings → Privacy & Security → Open Anyway**. The app is in English on a computer in English, and the language can be changed in its settings.

**With NinjaOne:** set it up once, and NinjaOne installs the app on every computer of the organisation and links it to Cliczen, including computers that are off now or added later. Try it on one computer first.

1. Create a text device field `cliczenFingerprint` that scripts can write and the API can read.
2. Add an installation automation, run as *System*: the `.exe` with `/S` for Windows, the `.pkg` with no parameter for Mac. Their *Post-script* (tab *Additional Settings*) links the computer: `inscrire-windows.ps1` or `inscrire-mac.sh`, to add to the library first (step 3).
3. Add the scripts of the [`ninjaone`](ninjaone) folder, run as *System*, with no parameter.
4. In the policy of these computers, under *Scheduled automations*: the installation **once**, the script **every day**.

The daily script does not reinstall anything. NinjaOne runs it by itself, in the background: it replaces the computer’s secret key, so that a copied key soon stops working. Nobody is signed out.

**Updates:** computers do not look for new versions themselves; you decide when to send them. Windows: replace the `.exe` in the installation automation and schedule it **every week**; a computer that is up to date does nothing. Mac: replace the `.pkg` in the installation automation, then run it **once**. If the app is open, it closes and comes back by itself; messages being written are kept, a dictation in progress is lost.

© Cliczen. Tous droits réservés. All rights reserved.

# Installation et configuration

Ce dépôt ne contient **aucun binaire et aucun fichier de jeu** : il contient la configuration,
les scripts de lancement et la méthode de mesure. Il faut donc apporter soi-même :

1. **Une build console du jeu** (dossier extrait) contenant au minimum `game_scarlett_master.exe`,
   `shaders.rpf`, `levels.rpf`, `data.rpf`, `audio.rpf` — environ 209 Go.
2. **Un runtime** capable de l'exécuter : `jaxe.exe` + son dossier `fidelityfx\`. La version
   mesurée ici est `v2026.12.01.1`. Ce dépôt ne le distribue pas (plusieurs runtimes de cette
   famille ont fait l'objet de retraits DMCA) : à récupérer par tes propres moyens.

## Arborescence attendue

```
C:\dev\jaxe\extracted\        runtime
    jaxe.exe
    jaxe.ps1                  lanceur graphique d'origine (F1 = réglages)
    jaxe.ini
    fidelityfx\               FSR + frame generation
    cache\                    shaders et pipelines compilés (1,4 Go chez moi)
    data\                     données internes du runtime (sauvegardes du jeu)
    logs\

C:\gta\build\    jeu
    game_scarlett_master.exe
    shaders.rpf  levels.rpf  data.rpf  audio.rpf  ...
```

Les chemins sont libres : les scripts les détectent, ou acceptent `-JaxeRoot` / `-GameDir`.

## Installation en 4 étapes

### 1. Vérifier la machine

```powershell
cd C:\dev\xbox-build-pc-notes\launch
.\verifier.ps1
```

Il vérifie la présence du runtime, l'intégrité de la build, la RAM, la VRAM, le pilote, l'espace
disque, le plan d'alimentation, VBS et HAGS. Tout ce qui est rouge doit être corrigé avant d'aller
plus loin ; les avertissements sont des limites connues, pas des erreurs.

### 2. Précompiler les shaders (une fois, puis après chaque mise à jour du jeu ou du pilote)

```powershell
cd C:\dev\jaxe\extracted
.\jaxe.exe shaders "C:\gta\build\shaders.rpf" "C:\gta\build\game_scarlett_master.exe"
```

C'est long (plusieurs minutes, une seule fois). Sans cette étape, le jeu compile à la volée pendant
la partie : les 10 premières minutes sont un diaporama et les mesures ne veulent rien dire.
Le cache se retrouve dans `cache\` et grossit à chaque zone visitée.

### 3. Lancer

```powershell
cd C:\dev\xbox-build-pc-notes\launch
.\run-jaxe.ps1
```

Options utiles :

| Commande | Effet |
| --- | --- |
| `.\run-jaxe.ps1` | configuration de référence (Medium, Series S, 1080p, FSR 4, 30 fps) |
| `.\run-jaxe.ps1 -FrameGen` | ajoute la génération d'images (~13 réelles → ~28 affichées) |
| `.\run-jaxe.ps1 -DryRun` | affiche la configuration appliquée sans rien lancer |
| `.\run-jaxe.ps1 -Console series-x` | profil Series X (plus joli, **deux fois moins d'images en voiture**) |
| `.\run-jaxe.ps1 -Extra @{ JAXE_AMBIENT='1.0' }` | surcharge une variable, tout le reste inchangé |
| `.\run-jaxe.ps1 -JaxeRoot D:\jaxe -GameDir D:\build` | chemins explicites |

Le lanceur d'origine (`jaxe Launcher.cmd`, ou `jaxe.ps1`) reste utilisable : il écrit ses réglages
dans `jaxe.ini` et propose les mêmes options en fenêtre. Les deux ne doivent pas tourner ensemble.

### 4. Attendre le monde

Le jeu affiche un écran de chargement **1 à 4 minutes**, parfois sans fenêtre visible. C'est normal.
En dessous de 500 draws par image, on est dans un menu : inutile de juger les performances avant
que le monde soit là.

## Les réglages qui comptent vraiment

Sur cette machine, 90 % du résultat tient dans cinq choix. Le reste (`docs/jaxe-reglages-reference.txt`,
109 variables) est du réglage fin de mémoire et de threads, déjà optimisé.

| Réglage | Valeur retenue | Pourquoi |
| --- | --- | --- |
| **Console** | Series S | Series X divise les images par deux en voiture (même build : 16,5 contre 30 de médiane) |
| **Qualité** | Auto → Medium (12 Go VRAM) | High est fait pour 16 Go ; Low pour 8 Go |
| **Upscaler** | FSR 4, qualité Auto | FSR 3.1 en secours si le pilote ne propose pas FSR 4 (RX 6000/7000 avec pilote 2026) |
| **FrameRate** | Locked 30 | plafond 33,3 ms : évite les à-coups, ne coûte rien |
| **Frame Gen** | Off (ou On si tu préfères l'image fluide) | double les images **affichées**, pas les images calculées : la réactivité ne change pas |

`JAXE_AMBIENT=0.75` règle la lumière ambiante de substitution (le runtime remplace l'éclairage
global par une moyenne). La monter à `1.0` éclaircit les ombres de 33 % — testé, sans gain de
performance, effet visuel discuté (voir Dépannage).

## Mesurer honnêtement

```powershell
cd C:\dev\jaxe
.\stats-jaxe.ps1 -Logs 'logs\direct.log' -LastMinutes 30 -MinDraws 1000
```

La comparaison ne vaut qu'**à nombre de draws égal** : au même endroit, le nombre de draws varie
de ±40 à 50 % selon ce qui est chargé. Le script classe les fenêtres de mesure par tranche de
1000 draws et donne la médiane de chaque tranche. Deux runs ne se comparent que tranche par tranche.

Repères sur cette machine (médiane en ms par image, plus bas = mieux) :

| draws | jaxe | VictoryX | AnyXboxX |
| --- | --- | --- | --- |
| 3 000 | 51,8 | 123,3 | ~78 |
| 4 000 | 53,2 | 138,1 | ~78 |
| 5 000 | 60,8 | 186,1 | — |

## Dépannage

| Symptôme | Cause | Solution |
| --- | --- | --- |
| Rien ne s'ouvre, puis sortie immédiate | shaders non compilés, ou `JAXE_FSR_4K` non nul en Series S | étape 2, et `JAXE_FSR_4K=0` |
| Fenêtre noire 1 à 4 min | chargement du monde | attendre, ne pas tuer le processus |
| Diaporama les 10 premières minutes | compilation à la volée | précompiler (étape 2), laisser le cache grossir |
| Textures noires, maillages qui explosent | copies CPU qui écrasent les écritures GPU | garder `JAXE_WC_KEEP_STORES=1` et `JAXE_WC_NO_BACK=1` |
| À-coups de 200 ms en voiture (moins de 24 Go de RAM) | mémoire du jeu renvoyée sur le disque | `JAXE_FILE_PHYSICAL=1` |
| Crash du pilote sur une scène précise | shader qui fait planter le compilateur | ajouter son hash à `JAXE_SKIP_PIPELINES` |
| Zones noires avec un motif en pointillés sur les personnages | bug de rendu de cette famille de runtimes (« screen-door »), pas la résolution | testé avec `JAXE_AMBIENT=1.0` : pas de gain net. Aucun réglage connu ne le corrige |
| Image floue | upscaler en Performance | monter la qualité FSR, ou `-Console series-x` (au prix des images) |
| Frame Gen : traînées sur les bords et le HUD | interpolation | `JAXE_FRAMEGEN_HUDLESS=1` (déjà actif), ou couper le Frame Gen |

## Désinstallation

Rien n'est installé dans Windows : supprimer les dossiers suffit. Le jeu et le runtime sont
autonomes ; les seules traces système sont le plan d'alimentation et HAGS, modifiables dans
Windows. `verifier.ps1` liste l'état actuel si tu veux revenir en arrière.

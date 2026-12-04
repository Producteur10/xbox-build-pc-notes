# Build console exécutée sur PC — notes de mesure

Ce dépôt ne contient **aucun binaire, aucune ressource de jeu**. Uniquement des scripts de
mesure, des configurations de lancement et les résultats obtenus, pour servir de point de
comparaison à d'autres machines.

## Démarrage rapide

```powershell
cd launch
.\verifier.ps1      # ce qui manque / ce qui va limiter
.\run-jaxe.ps1      # lance avec la config de reference
.\run-jaxe.ps1 -FrameGen   # idem + generation d'images
```

Guide complet (installation, premier lancement, dépannage) : **[docs/installation.md](docs/installation.md)**.
Configuration annotée, variable par variable : **[docs/jaxe-reglages-reference.txt](docs/jaxe-reglages-reference.txt)**.

## Machine de référence

| | |
| --- | --- |
| CPU | Intel i5-12400F (6 cœurs / 12 threads) |
| RAM | 32 Go DDR4-3200 |
| GPU | Radeon RX 7700 XT 12 Go |
| OS | Windows 11, pilote AMD 2026 |

## Méthode

Sans méthode, les chiffres de ce genre de projet ne veulent rien dire : le nombre de draws
varie de ±40 à 50 % au même endroit selon ce qui est chargé. Règles appliquées ici :

1. **Comparer à nombre de draws égal**, jamais au chronomètre. `tools/stats-jaxe.ps1` classe
   les fenêtres de mesure par tranche de 1000 draws et donne la médiane de chaque tranche.
2. **Une seule variable à la fois**, 60 s minimum en jeu, puis retour en arrière si le gain
   n'apparaît pas dans la tranche correspondante.
3. **Le monde met 1 à 4 minutes à apparaître.** En dessous de 500 draws par image, on mesure
   des menus, pas le jeu.
4. Ignorer toute mesure prise pendant une compilation de shaders à la volée (cache froid) :
   elle mesure le compilateur, pas le jeu.

## Résultats

Médianes par tranche de draws, en ms par image (plus bas = mieux).

| Moteur | 3 000 draws | 4 000 | 5 000 | Remarque |
| --- | --- | --- | --- | --- |
| AnyXboxX (Windows) | ~78 ms | ~78 ms | — | 12,8 fps, 720p |
| **jaxe (Windows)** | **51,8 ms** | **53,2 ms** | **60,8 ms** | 19,3 / 18,8 / 16,4 fps |
| VictoryX (Windows) | 123,3 ms | 138,1 ms | 186,1 ms | 8,1 fps réels, ~16 affichés |

Avec Frame Gen activé dans jaxe : ~13,3 images réelles par seconde, **~28 images affichées**
(l'interpolation ajoute une image sur deux, elle ne réduit pas le temps de calcul).

## Ce qui n'apporte rien (mesuré, puis annulé)

- Threads de traduction 10/6/6 au lieu de 6/3/3 : pire.
- `JAXE_PROCESS_PRIORITY=high` : légèrement pire.
- `JAXE_CARD_BUFFERS_MIN_MB=4`, `JAXE_WINDOW_KB=1024`, `COPIES_IN_PLACE`, `DIRECT_WRITES` : neutre.
- Patch LOD (lodScale 0.35) dans une copie de l'exe du jeu : aucun effet à draws égaux
  (60,7 → 61,2 ms à 5 000 draws, 60,1 → 64,0 à 6 000). Le « −33 % de draws » annoncé au départ
  était un artefact de fenêtres non comparables. La distance de LOD est de toute façon figée
  au chargement par le titre, donc `settings.xml` et l'écriture en mémoire ne changent rien.
- VictoryX : pré-compilation complète (25 793 shaders, 2 609 pipelines), cache chaud, 4 threads
  de traduction. La préparation CPU monte à 110 ms par image sur 6 cœurs : le runtime est taillé
  pour un 16 cœurs, pas pour cette machine.

## Netteté : la résolution interne est imposée par le profil

Sur le profil Series S, le titre rend en 720p puis l'upscaler produit du 1080p. Quatre tentatives
pour rendre plus grand, toutes mesurées :

| Essai | Résultat |
| --- | --- |
| `JAXE_FFX_SCALE=1.0` | crash du titre au démarrage (avec et sans frame generation) |
| `JAXE_RENDER_SCALE=0.85` | accepté, **sans effet** : rendu toujours 1280×720 |
| mod VI-Ultrawide chargé | chargé, **sans effet** sur la résolution interne |
| `JAXE_OUTPUT=2560x1440` | crash au démarrage (le titre ne connaît que le mode de son profil) |
| Profil **Series X** | rendu 1920×1080 → sortie 4K, image nettement plus nette, mais 9 304 draws : 155 ms par image, **6,4 fps**. Sans Frame Gen : 7,0 fps (142 ms), donc le coût n'est pas l'interpolation |

`JAXE_FFX_SCALE` et `JAXE_RENDER_SCALE` sont des réducteurs bornés à 1,0, pas des multiplicateurs.
Le seul profil qui rend plus grand est Series X, au prix des fps en voiture (16,5 contre 30 de
médiane). La Super Resolution virtuelle AMD ne contourne pas ça : le crash de `JAXE_OUTPUT=2560x1440`
survient alors que la fenêtre est bien rapportée en 1920×1080, donc le blocage vient du profil
émulé, pas de la taille de l'écran.

## Où est le mur

Le GPU ne travaille que 2 à 3 ms par image ; la préparation CPU en consomme 32 à 41, plus
8 à 15 ms de copies. Le plafond est donc la **traduction CPU**, pas le rendu : aucun réglage
graphique ne le déplace, et monter les threads ne fait qu'ajouter de la contention.

La seule marche au-dessus connue est Linux + RADV avec mémoire unifiée (mapping direct, plus de
copies par image) : 25 à 30 fps attendus, au prix d'un second disque.

## Scripts

| Fichier | Rôle |
| --- | --- |
| `launch/verifier.ps1` | état de la machine et de la build avant de lancer |
| `launch/run-jaxe.ps1` | lancement direct, config de référence, `-FrameGen`, `-Extra`, `-DryRun` |
| `tools/stats-jaxe.ps1` | comparaison A/B de journaux jaxe à draws égaux |
| `tools/stats-vx.ps1` | même chose pour les journaux VictoryX |
| `docs/installation.md` | installation, premier lancement, dépannage |
| `docs/jaxe-reglages-reference.txt` | les 109 variables de la config de référence, annotées |
| `docs/anyxboxx-changements.md` | historique des essais AnyXboxX et de leurs annulations |

Les chemins (`C:\dev\jaxe`, `C:\gta\...`) sont ceux de la machine de référence : à adapter.
Les scripts sont en PowerShell 5.1, encodés UTF-8 avec BOM.

## Licence

Scripts sous MIT. Les moteurs cités (jaxe, VictoryX, AnyXboxX) ne sont pas distribués ici et
appartiennent à leurs auteurs ; plusieurs ont déjà fait l'objet de retraits DMCA, ce dépôt ne les
redistribue donc ni en binaire ni en source.
| Profil **Series X** + exe LOD patché | refusé par le runtime : `FSR at 4K is unavailable for this retail game build` (build inconnue) |

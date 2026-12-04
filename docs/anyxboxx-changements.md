# AnyXboxX - VRAM : ce qui a ete change

Date : 01/12/2026

## Point de restauration Windows
- Sequence 335 : "AnyXboxX avant VRAM" (01/12/2026 18:16)
- Sequence 334 : "AnyXboxX avant optimisation" (01/12/2026 17:44)
- Restauration : Demarrer > "Creer un point de restauration" > Restaurer > choisir 335.

## Sauvegardes
- Bureau\Backup_VRAM\config\settings.toml        (reglages du lanceur)
- Bureau\Backup_VRAM\config\settings-joue.xml    (reglages du jeu, sauvegarde jouee)
- Bureau\Backup_VRAM\config\settings-bak.xml     (reglages du jeu, sauvegarde d'origine)
- Bureau\Backup_VRAM\config\lancer.ps1, banc.ps1 (scripts avant modification)
- Bureau\Backup_Optimisation\                   (sauvegarde complete + scripts, 01/12 17:44)
- %LOCALAPPDATA%\victory\data\7952987A.bak-20261201   (sauvegarde d'origine du jeu)

## Changements systeme
| Changement | Avant | Apres | Annulation |
| --- | --- | --- | --- |
| HAGS (planification GPU materielle) | 2 (actif) | 0 (inactif) | reglages-windows.ps1 -HagsOn, ou cle HwSchMode=2 puis redemarrage |
| Plan d'alimentation | Haute performance | Performances optimales | powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c |
| Chrome / widgets / AMDRSSrcExt fermes | ouverts | fermes | relancer Chrome |

## Changements de lancement (lancer.ps1 / banc.ps1)
| Variable | Avant | Apres | Annulation |
| --- | --- | --- | --- |
| Profil | windows-nvidia (mesure NVIDIA) | defaults | -Profile windows-nvidia |
| VICTORY_GPU_DETILE | 1 | coupe par defaut | -GpuDetile |
| VICTORY_TEXTURE_BUDGET_MB | non pose | 5120 | retirer -Extra ... |
| VICTORY_TEXTURE_ROOM_PERCENT | 90 | 75 | retirer -Extra ... |
| VICTORY_FRAMEGEN | non pose | desactive par defaut (1 seulement avec -FrameGen) | -FrameGen |

Tout est reversible : aucune suppression, aucun fichier deplace sans copie.

## Profil AMD cree (2026-12-01)
- Fichier : C:\dev\AnyXboxX\crates\anyxboxx-launcher\profiles.toml, profil `windows-amd`
  (etait vide / "unmeasured", il est maintenant "measured" avec les valeurs ci-dessus).
- Tests mis a jour : crates\anyxboxx-launcher\src\profile.rs (2 tests exigeaient un profil vide).
  Resultat : 28 tests passent.
- Annulation : remettre `status = "unmeasured"`, vider [profile.env], restaurer les 2 tests d'origine
  (copie dans Bureau\Backup_Optimisation\scripts n'inclut pas les sources ; le depot est sous git).
## Correctifs du 2026-12-02 (portes depuis VIctory-xmem)
| Changement | Mesure | Annulation |
| --- | --- | --- |
| Patch LOD dans la memoire du titre (detail.rs) : lodScale 0.35 / smallCull 2.5 / vehicleLodBias 0.5 | GPU median 47,9 -> 22,1 ms ; mediane 8,9 -> 14,5 fps ; 1210 draws observes | lancer.ps1 -NoLod (ou retirer VICTORY_LOD_SCALE, VICTORY_SMALL_CULL, VICTORY_VEHICLE_LOD_BIAS) |
| VICTORY_CARD_POOL=1 : buffers device-local <=256 Kio en heaps partages de 4 Mio | 113 blocs / 452 Mo au lieu de ~2 Go ; VRAM 9,6 -> 9,3 Go ; textures en attente 10 116 -> 1 215 | retirer l'override, ou VICTORY_CARD_POOL=0 |
| VICTORY_READBACK_POOL=1 : recyclage des buffers de lecture texture | created 63 / reused 112 926 au lieu de 83 545 creations / 0 reutilisation ; 106 s d'allocations economisees ; p10 3,7 -> 7,6 fps ; max 19,5 | retirer l'override |
| Code source : third_party/victory/crates/victory-loader/src/detail.rs (nouveau), cable dans lib.rs + apps/victory/src/run.rs ; third_party/victory/crates/victory-gpu/src/card_pool.rs (nouveau), cable dans lib.rs + 4 sites de host.rs | 3 tests unitaires detail passent, build release OK | git checkout -- third_party/victory (le depot a un bundle de sauvegarde : C:\dev\AnyXboxX-backup) |

Note : le patch LOD reduit la distance des modeles detailles (382 m au lieu de 1000 m) = pop-in visible.
Le jeu remet lodScale a 1.0 environ 10 s apres le lancement ; un thread de garde le remet a 0.35.
## Correction du 2026-12-02 (apres le patch LOD)
| Changement | Mesure (1280x720, ~3200 draws, 12 min) | Annulation |
| --- | --- | --- |
| Profil par defaut de lancer.ps1 : defaults -> windows-nvidia | defaults 8,0 fps / prep 67 ms / retour 33 ms VS windows-nvidia 13,7 fps / prep 39 ms / retour 6 ms | lancer.ps1 -Profile defaults |
| banc.ps1 mesure toujours windows-nvidia par defaut | identique au lanceur depuis cette date | -Defaults pour comparer a l'ancien reglage |

Pourquoi : le profil windows-nvidia active VICTORY_RELAY=2, VICTORY_WIDE_BACK=1,
VICTORY_JOIN_COPIES=1, VICTORY_RELAY_COPY=1, VICTORY_CARD_STEPS=2, etc. Avant le patch LOD, le GPU
etait le mur et ce profil paraissait neutre/faux ; maintenant que le GPU est divise par deux, ce sont
les copies et le relais qui font la difference (retour 33 -> 6 ms, preparation 67 -> 39 ms).
## Bilan final des mesures (2026-12-02, 1280x720, ~3200 draws, 12 min/essai)
| Config | fps med | p10 | max | prep | GPU | retour |
| --- | --- | --- | --- | --- | --- | --- |
| Avant (stable, sans LOD) | 8,7-8,9 | 3,7-3,8 | 17,1 | 39,9 | 47,9 | 9,3 |
| LOD seul | 14,5 | 3,7 | 16,4 | 38,8 | 22,1 | 10,4 |
| LOD + card_pool + readback_pool | 13,5-13,7 | 7,6 | 19,5 | 38,6 | 28,1 | 6,1 |
| Idem, profil defaults | 8,0 | 4,7 | 13,2 | 67,1 | 52,2 | 33,4 |
| Config finale confirmee (sans surcharge) | 12,8 | 6,8 | 21,9 | 40,4 | 28,4 | 6,9 |
| + VICTORY_LAZY_BACK=1 (essaye, NON retenu) | 13,4 | 6,9 | 18,8 | 38,0 | 28,3 | 6,9 |

VICTORY_LAZY_BACK=1 : +5 % de mediane mais max plus bas et p10 identique = dans le bruit. Non active.
Le mur restant est la preparation CPU (~40 ms par image, 44 Mo copies) : c'est le modele memoire de
l'emulateur sur Windows, que VIctory-xmem supprime sous Linux avec RADV patche (mapping direct).
## 2026-12-03 - jaxe : LOD applique par exe patche

- `C:\gta\build\game_scarlett_master-lod.exe` = copie de l'exe du jeu avec
  lodScale 0.35 (383 m au lieu de 1000), smallCullThreshold 2.5, vehicleLodBias 0.5.
  L'original `game_scarlett_master.exe` n'est pas modifie.
- Mesure, meme spawn, camera immobile, 60 s : draws 9 200 -> 6 120 (-33,5 %), 67,3 -> 60,0 ms.
- Le raccourci `Bureau\jaxe rapide.cmd` lance desormais l'exe patche.
- Pour revenir en arriere : lancer `C:\dev\jaxe\run-direct.ps1 -Game C:\gta\build\game_scarlett_master.exe`
- Pour un LOD plus doux (moins de pop-in) : `C:\dev\jaxe\patch-lod.ps1 -Lod 0.5` puis relancer.
- Sans effet, verifie : reglage de `data\7952987A\storage\settings\settings.xml` (ignore par le titre)
  et ecriture en memoire apres demarrage (distance figee au chargement).
## CORRECTION 2026-12-03 (annule la section "jaxe : LOD applique par exe patche")

Le patch LOD sur une copie de l'exe NE CHANGE RIEN sur jaxe. A draws egaux : 60,7 ms (original)
contre 61,2 ms (patche) a 5 000 draws, 60,1 contre 64,0 a 6 000, 65,1 contre 69,3 a 9 000.
Le "-33,5 % de draws" annonce precedemment etait un artefact : les deux fenetres de 60 s ne
contenaient pas le meme contenu.
Le raccourci du Bureau repointe sur l'exe ORIGINAL. `game_scarlett_master-lod.exe` est inutile
(supprimable). `JAXE_PROCESS_PRIORITY=high` est aussi sans gain (legerement pire).
Meilleure config = reference : Series S, 1080p, FSR 4, qualite Auto, threads 6/3/3, priorite par defaut.
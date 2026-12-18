[English](README.md) | [Español](README.es.md) | **Français**

# ch14-multifile : les programmes du chapitre 14

Complément du [chapitre 14, Projets multi-fichiers et bibliothèques](../../14-multi-file-projects.fr.md) : une petite bibliothèque de jeu, `libgame`, et un tout petit jeu, Catch, qui l'utilise.

```sh
$ python3 make_assets.py                    # assets/ (versionné)
$ make                                      # bin/catch.v32 (et bin/catchOpt.v32 quand v32opt est installé)
$ make lib                                  # seulement la bibliothèque : obj/libgame.v32a
$ make size                                 # le programme lié comparé à la bibliothèque entière
$ make DEFS=-DSTAR_SPEED=5 clean all        # une chute plus rapide : -D appartient à la compilation
```

| Chemin | Ce que c'est |
|---|---|
| `lib/` | `libgame` : `pad.c` (l'instantané de la manette), `text.c` (texte dans la police du BIOS), `sprite.c` (planches de sprites), `rng.c` (un générateur de nombres aléatoires), chacun avec son en-tête ; `util.h` (utilitaires `static inline`) ; `libgame.h` (le tout en un seul fichier d'inclusion). Aucune indication de cartouche |
| `src/` | le jeu : `cartridge.h` (les indications, à un seul endroit), `rules.c` et `rules.h` (les règles et le dessin), `main.c` (la boucle) |
| `assets/` | `sheet.png` et `catch.wav`, écrits par `make_assets.py` |
| `Makefile` | la compilation écrite à la main : un objet par source, la bibliothèque sous forme d'archive de bibliothèque, l'édition de liens, les fichiers de dépendances |
| `demos/` | de petits fichiers que le chapitre compile pour examiner les objets, les archives et les erreurs d'édition de liens ; la plupart ne sont pas destinés à devenir une cartouche (voir le chapitre) |

Les commandes : LEFT et RIGHT sur la manette 0 déplacent le vaisseau ; A lance une nouvelle partie après GAME OVER.

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

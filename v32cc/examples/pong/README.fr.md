[English](README.md) | [Español](README.es.md) | **Français**

# pong : le programme du chapitre 10

Complément du [chapitre 10, Tutoriel : Pong](../../10-tutorial-pong.fr.md).

```sh
$ python3 make_assets.py                                                      # assets/ (versionné)
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh           # bin/pong.v32
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910             # captures d'écran
```

| Fichier | Ce que c'est |
|---|---|
| `pong1.c` à `pong3.c` | les étapes : les raquettes ; une balle ; le jeu complet sans son, pause ni effets |
| `pong.c` | le jeu terminé |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | la texture et la table de régions, l'instantané de la manette (de ch08-input), le gestionnaire de sons (de ch09-sound) |
| `make_assets.py` | écrit `assets/pong.png` et les quatre fichiers WAV |
| `demo.script`, `oneplayer.script`, `twoplayer.script`, `pong1.script`, `pong2.script` | scripts `v32shot` |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

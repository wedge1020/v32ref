[English](README.md) | [Español](README.es.md) | **Français**

# snake : le programme du chapitre 11

Complément du [chapitre 11, Tutoriel : Snake](../../11-tutorial-snake.fr.md).

```sh
$ python3 make_assets.py                                                      # assets/ (versionné)
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh        # bin/snake.v32
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400   # une capture d'écran, avec une carte mémoire
$ python3 cardtool.py dump card.memc                                          # ce que le jeu a écrit sur la carte
```

| Fichier | Ce que c'est |
|---|---|
| `snake1.c` à `snake3.c` | les étapes : le tampon circulaire et la direction ; la nourriture, la croissance et la vitesse ; le jeu complet sans la carte |
| `snake.c` | le jeu terminé |
| `scores.h` | la table des meilleurs scores et le code de la carte mémoire |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | la texture et la table de régions, l'instantané de la manette (de ../pong), le gestionnaire de sons (de ../pong), les indications de son |
| `make_assets.py` | écrit `assets/snake.png` et les quatre fichiers WAV |
| `cardtool.py` | vide le contenu d'un fichier de carte mémoire ; fabrique une carte étrangère, endommagée ou plus récente pour les tests |
| `snake1.script`, `snake2.script`, `wall.script`, `pause.script`, `reload.script` | scripts `v32shot` |
| `save.script` | l'exécution de sauvegarde : nécessite `v32cc -D DEMO_SAVES=1` (les parties de l'ordinateur entrent dans la table) |

`-D WRAP_WALLS=1` fait que le plateau se referme sur lui-même. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

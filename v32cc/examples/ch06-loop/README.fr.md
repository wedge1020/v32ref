[English](README.md) | [Español](README.es.md) | **Français**

# ch06-loop : les programmes du chapitre 6

Complément du [chapitre 6, Boucle de jeu et timing](../../06-game-loop-and-timing.fr.md).

```sh
$ python3 make_assets.py                                                    # assets/sprites.png, pour ball.c
$ v32cc ball.c -o obj/ball.asm --rom-xml obj/ball.xml && ./Make.sh          # bin/ball.v32
$ v32orun --bios StandardBios.v32 --cart bin/ball.v32 -f 600 -b             # cycles par trame
```

| Fichier | Ce qu'il montre |
|---|---|
| `hud.h` | deux utilitaires de texte (`draw_int`, `draw_float`) |
| `loop.c` | la forme d'une boucle de jeu : mise à jour, dessin, `end_frame()` |
| `budget.c` | le compteur de cycles, et une charge de travail que vous modifiez avec UP et DOWN |
| `overrun.c` | plus de travail que n'en contient une trame : deux trames par passage |
| `timers.c` | trames et secondes, un compte à rebours, un texte clignotant, la date et l'heure |
| `random.c` | `rand` et `srand` : les premières valeurs, les graines, les intervalles, un histogramme de dés |
| `states.c` | une machine à états titre / jeu / fin de partie avec une énumération et des `switch` |
| `states_table.c` | la même, avec une table de pointeurs de fonctions |
| `ball.c`, `make_assets.py` | la démo complète : une balle qui rebondit, avec écran titre, pause sur START, compte à rebours et fin de partie |
| `noendframe.c`, `afterframe.c`, `busywait.c` | les pièges : un `end_frame()` manquant, dessiner après lui, une attente active |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

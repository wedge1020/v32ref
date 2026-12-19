[English](README.md) | [Español](README.es.md) | **Français**

# snake : le programme du chapitre 11

Complément du [chapitre 11, Tutoriel : Snake](../../11-tutorial-snake.fr.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (versionné)
$ V32BASIC snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh     # bin/snake.v32
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc                    # une carte mémoire vide
$ v32sim -M card.memc bin/snake.v32                                              # jouer, avec les meilleurs scores conservés
```

| Fichier | Ce que c'est |
|---|---|
| `snake1.bas` | étape 1 : la grille, le serpent sous forme de tampon circulaire, la direction |
| `snake2.bas` | étape 2 : une grille d'occupation, la nourriture, la croissance, le score et la vitesse |
| `snake.bas` | le jeu terminé : menus, un joueur contrôlé par l'ordinateur, saisie du nom, meilleurs scores sur la carte mémoire, son |
| `make_assets.py` | écrit `assets/snake.png` et les quatre fichiers WAV |

Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat card.memc`.

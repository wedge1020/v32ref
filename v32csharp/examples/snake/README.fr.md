[English](README.md) | [Español](README.es.md) | **Français**

# snake : le programme du chapitre 13

Complément du [chapitre 13, Tutoriel : Snake](../../13-tutorial-snake.fr.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (versionné)
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ v32sim -M card.memc bin/snake.v32    # jouer en conservant les scores (card.memc : voir le chapitre)
```

| Fichier | Ce que c'est |
|---|---|
| `snake1.cs`, `snake2.cs` | les étapes : un serpent qui se dirige ; la pomme, la grille d'occupation, le score et la vitesse |
| `snake.cs` | le jeu terminé : menus, un joueur ordinateur, saisie du nom, meilleurs scores sur la carte mémoire, son |
| `make_assets.py` | écrit `assets/snake.png` et les quatre fichiers WAV |

Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat card.memc`.

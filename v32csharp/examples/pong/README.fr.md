[English](README.md) | [Español](README.es.md) | **Français**

# pong : le programme du chapitre 12

Complément du [chapitre 12, Tutoriel : Pong](../../12-tutorial-pong.fr.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (versionné)
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ v32sim -r --fast --max-frames=10000 --input='UP@20,START@40-41' bin/pong.v32    # un match ordinateur contre ordinateur
```

| Fichier | Ce que c'est |
|---|---|
| `pong1.cs`, `pong2.cs` | les étapes : le terrain et deux raquettes ; une balle, les rebonds et le score, pour deux joueurs |
| `pong.cs` | le jeu terminé : l'écran titre, un joueur contrôlé par l'ordinateur, le son, la pause et les effets |
| `make_assets.py` | écrit `assets/pong.png` et les quatre fichiers WAV |

Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

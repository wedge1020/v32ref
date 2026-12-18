[English](README.md) | [Español](README.es.md) | **Français**

# scroller : le programme du chapitre 12

Complément du [chapitre 12, Tutoriel : Scroller](../../12-tutorial-scroller.fr.md). Il s'agit de **Starfall**, le jeu spécifié dans [starfall.md](../../../starfall.fr.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (versionné)
$ v32basic scroller.bas -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh   # bin/scroller.v32
$ v32sim -r --fast --max-frames=6000 --input='START@100-102,A@110-6000,START@700-701,START@760-761' \
         --screenshot-at=100-5900/50,705,740 --screenshot-file=/tmp/bas-%d.png bin/scroller.v32
```

La dernière commande est l'exécution que le chapitre compare avec la version C, capture d'écran par capture d'écran.

| Fichier | Ce que c'est |
|---|---|
| `scroller1.bas` à `scroller3.bas` | les étapes : caméra, parallaxe et sol ; le vaisseau et ses tirs ; les vagues, les ennemis et les règles, sans son ni écrans |
| `scroller.bas` | le jeu terminé : l'étape 3 plus la musique et les effets, l'écran titre, la pause, le niveau 2 et l'écran de fin |
| `assets/layout.bi`, `assets/terrain1.bi`, `assets/terrain2.bi` | générés par `make_assets.py` : les textures et un `SPRITEDEF` pour chaque image ; les deux cartes sous forme de `DATA` |
| `make_assets.py` | écrit `assets/` : `sheet.png`, `backdrop.png`, les cinq fichiers WAV et les trois fichiers `.bi` |

Les étapes 1 à 3 ne produisent aucun son. Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

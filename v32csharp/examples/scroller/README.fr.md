[English](README.md) | [Español](README.es.md) | **Français**

# scroller : le programme du chapitre 14

Complément du [chapitre 14, Tutoriel : un scroller](../../14-tutorial-scroller.fr.md). Il s'agit de **Starfall**, le jeu spécifié dans [starfall.md](../../../starfall.fr.md).

```sh
python3 -I make_assets.py                                    # assets/ and Terrain.cs (committed)
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh      # bin/scroller.v32
v32sim -r --fast --max-frames=5700 \
       --input='START@30-31,A@60-9000,UP@200-230,DOWN@500-520,RIGHT@700-900,UP@1100-1140,START@4000-4001,A@4100-9000' \
       --screenshot-at=40-5400/10 --screenshot-file=/tmp/cs-%d.png bin/scroller.v32
```

La dernière commande est l'une des exécutions que le chapitre compare avec la version C++, capture d'écran par capture d'écran.

| Fichier | Ce que c'est |
|---|---|
| `steps/step1.cs` à `steps/step3.cs` | les étapes : caméra, parallaxe et sol ; les acteurs, la réserve, le vaisseau et ses tirs ; les vagues, les ennemis et les règles, sans son ni écrans |
| `scroller.cs` | le jeu terminé : les lignes de cartouche et `Main` |
| `Art.cs`, `Level.cs`, `Actors.cs`, `Ship.cs`, `Enemies.cs`, `World.cs`, `Scenes.cs` | le reste du jeu terminé |
| `Terrain.cs` | généré par `make_assets.py` : les deux cartes, une chaîne par rangée |
| `make_assets.py` | écrit `assets/` (`sheet.png`, `backdrop.png`, les cinq fichiers WAV) et `Terrain.cs` |

Les étapes 1 à 3 ne produisent aucun son ; construisez-les depuis `steps/`. Options : `-DGODMODE` rend le vaisseau intouchable, `-DSHOW_STATS` affiche le tas et les cycles sous le score. Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

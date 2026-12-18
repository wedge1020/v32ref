[English](README.md) | [Español](README.es.md) | **Français**

# scroller : le programme du chapitre 12

Complément du [chapitre 12, Tutoriel : un scroller](../../12-tutorial-scroller.fr.md). Il s'agit de **Starfall**, le jeu spécifié dans [starfall.md](../../../starfall.fr.md), écrit comme le C tout simple le suggère.

```sh
$ python3 -I make_assets.py                                                   # assets/ (versionné)
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh   # bin/scroller.v32
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

| Fichier | Ce que c'est |
|---|---|
| `scroller1.c` à `scroller8.c` | les étapes : caméra et parallaxe ; le sol ; le vaisseau ; les tirs ; niveaux, vagues et drones ; chars et tirs ennemis ; collisions et dégâts ; son et musique |
| `scroller.c` | le jeu terminé : l'étape 8 plus les écrans (titre, jeu avec pause, fin) |
| `levels.h` | les vagues, les deux niveaux : des tables constantes |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | textures et utilitaires pour les sprites et le texte ; l'instantané de la manette (de ../snake) ; le gestionnaire de sons (adapté de ../pong et ../ch09-sound : canaux d'effets libres, musique en boucle avec pause) ; les cinq indications de son |
| `layouts.c` | ne fait pas partie du jeu : trois dispositions d'une réserve (*pool*) et deux façons de passer un emplacement, compilées pour que le chapitre puisse compter leurs instructions |
| `make_assets.py` | écrit `assets/` : `sheet.png`, `backdrop.png` et les cinq fichiers WAV (identiques octet pour octet à ceux de la version C++), ainsi que les fichiers générés `layout.h`, `terrain1.h`, `terrain2.h` |

Les étapes 1 à 7 ne produisent aucun son et se passent de `sounds.h`. Compilez et lancez une étape à la fois : `Make.sh` est réécrit pour chaque programme que vous compilez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

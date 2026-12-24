[English](README.md) | [Español](README.es.md) | **Français**

# ch13-data : les programmes du chapitre 13

Complément du [chapitre 13, Données, cartes de tuiles et carte mémoire](../../13-data-tilemaps-and-saves.fr.md).

```sh
$ python3 make_assets.py                     # assets/tiles.png, tiled_tiles.png et level.txt (versionnés)
$ python3 maptool.py assets/level.txt        # assets/level.bin, level.csv, level_rows.h, level_packed.h, level_rle.h (versionnés)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh     # bin/tilemap.v32
$ v32cc -D MAP_FORMAT=2 tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh         # une carte Tiled, assets/level.tmx, lue par #tilemap (nécessite v32cc 20261224-dev ou plus récent)
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh  # le seul programme hébergé ici
$ python3 cardtool.py dump card.memc         # ce que contient un fichier de carte mémoire (la disposition de save.h)
```

`Make.sh` est réécrit pour chaque programme que vous compilez : compilez et lancez donc un programme à la fois (le [chapitre 10](../../10-tutorial-pong.fr.md#comment-lire-ce-chapitre) explique pourquoi).

| Fichier | Ce que c'est |
|---|---|
| `where.c` | affiche l'adresse d'un objet de chaque sorte : données `const`, `embedded`, globales, une locale `static`, une locale, `malloc` |
| `tables.c` | des tables en ROM à l'œuvre : une animation sous forme de table de (largeur, images), une courbe de saut, une liste de niveaux sous forme de table de structures |
| `embed.c` | `embedded` et `#embed` côte à côte, sur le même niveau, avec une vérification qu'ils concordent |
| `tilemap.c` | un jeu de plates-formes sur une carte de 100 x 9 tuiles : attributs de tuiles, collision par consultation, seules les colonnes visibles sont dessinées, pièces ramassées dans une surcouche en RAM d'un mot par colonne |
| `tiled.c` | une carte dessinée dans un éditeur de cartes (`assets/level.tmx`, deux couches) utilisée avec `#tilemap` : une couche dessinée, l'autre dessinée et solide |
| `maps.h` | la carte dans quatre formats derrière une seule fonction, `tile_at( col, row )` ; choisissez-en un avec `-D MAP_FORMAT=0` à `3` |
| `pad.h`, `show.h` | l'instantané de la manette (copié de `../snake`) et la console texte du chapitre 5 (copiée de `../ch05-language`) |
| `save.h` | la bibliothèque de sauvegarde : une signature, trois emplacements, avec pour chacun version, longueur et somme de contrôle, migration de la version 1 à la version 2 |
| `slots.c` | une liste d'emplacements et un tout petit jeu qui y sauvegarde ; `-D TEST_HOOKS=1` ajoute des touches qui écrivent un emplacement à l'ancien format et en endommagent un |
| `files.c` | la même tâche avec les fichiers de la bibliothèque C sur la carte (`--hosted`, `<v32card.h>`) |
| `cardtool.py` | examine l'intérieur d'un fichier de carte écrit selon la disposition de `save.h` et en fabrique de délicats : un emplacement en version 1, un emplacement endommagé, un emplacement plus récent, la carte d'un autre jeu, une disposition inconnue |
| `make_assets.py`, `maptool.py` | les graphismes et le niveau ; le convertisseur de niveaux (texte ou CSV vers les quatre formats) |
| `assets/` | `tiles.png`, `level.txt` (la carte que vous modifiez) et ce que `maptool.py` en tire ; `level.tmx` (la carte de `tiled.c`, pour un éditeur de cartes) et son image `tiled_tiles.png` |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

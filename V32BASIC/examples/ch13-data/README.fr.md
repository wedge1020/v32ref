[English](README.md) | [Español](README.es.md) | **Français**

# ch13-data : les programmes du chapitre 13

Complément du [chapitre 13, Données, inclusions et sauvegardes](../../13-data-includes-and-saves.fr.md).

```sh
$ V32BASIC data.bas -o obj/data.vbin --rom-xml=obj/data.xml && ./Make.sh        # bin/data.v32
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc                    # une carte mémoire vide
$ v32sim -M card.memc bin/data.v32
$ V32BASIC room.bas -o obj/room.vbin --rom-xml=obj/room.xml && ./Make.sh        # bin/room.v32
```

| Fichier | Ce que c'est |
|---|---|
| `data.bas` | deux labyrinthes parcourus avec la croix directionnelle ; le meilleur temps de chacun est conservé sur la carte mémoire |
| `mazes.bi` | les labyrinthes, sous forme de `DATA` placés chacun sous une étiquette ; `data.bas` l'inclut avec `'$INCLUDE` |
| `room.bas` | une salle lue dans une carte Tiled avec `TILEMAP` : deux calques, le second solide |
| `assets/room.tmx`, `room.png` | la carte et ses tuiles |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat card.memc`.

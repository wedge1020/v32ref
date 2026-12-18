[English](README.md) | [Español](README.es.md) | **Français**

# ch07-graphics : les programmes du chapitre 7

Complément du [chapitre 7, Le graphisme](../../07-graphics.fr.md).

```sh
$ python3 make_assets.py                                                    # assets/sheet.png, tiles.png, font.png
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh          # bin/demo.v32
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g           # commandes GPU ; STATUS contient gpu_dropped
```

| Fichier | Ce qu'il montre |
|---|---|
| `make_assets.py` | écrit les trois textures dans `assets/` |
| `gfx.h` | les indications `#texture`, les tables de régions, des utilitaires pour les rectangles et le texte, `get_remaining_pixels` |
| `sprite.h` | une structure `Sprite`, la table, `add_sprite`, `move_sprite`, `draw_sprite` |
| `regions.c` | une texture, une grande région et douze petites |
| `hotspot.c` | trois points d'ancrage sur les mêmes pixels, sans et avec rotation |
| `transforms.c` | les quatre commandes de dessin, les retournements, ce que chaque commande ignore |
| `anim.c` | l'animation par cycle de régions |
| `color.c` | la couleur multiplicative, les modes de mélange, les rectangles |
| `text.c` | `print_at`, les nombres, le texte centré et agrandi, une texture de police, la table de la police du BIOS |
| `layers.c` | l'ordre de dessin |
| `sprites.c` | une table de sprites |
| `budget.c` | quand les pixels du GPU viennent à manquer (UP / DOWN modifient la charge) |
| `demo.c` | tout ensemble : une carte de tuiles, des sprites, une teinte, un flash, deux sortes de texte |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

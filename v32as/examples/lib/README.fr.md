[English](README.md) | [Español](README.es.md) | **Français**

# Fichiers d'inclusion partagés des exemples v32as

| Fichier | Contenu | Où l'inclure avec `%include` |
|---|---|---|
| [hw.inc](hw.inc) | Des noms (`SCREEN_W`, `COLOR_RED`, `BIOS_TEXTURE`, ...) et de petites macros (`DEFINE_REGION`, `SELECT_TEXTURE`, `DRAW`, `CLEAR`, `TINT`, `SELECT_PAD`, `HELD`, `PRESSED`). Aucun code propre. | Au début. |
| [text.asm](text.asm) | Les routines `_print_string`, `_print_int`, `_print_centered` (police du BIOS). | Après votre code. |
| [draw.asm](draw.asm) | La routine `_fill_rect` (une région du BIOS d'un pixel, agrandie). | Après votre code. |

Les exemples les incluent par un chemin relatif au fichier qui les inclut
(`%include "../lib/hw.inc"`), si bien qu'aucune option `-I` n'est nécessaire. Ils sont
expliqués au [chapitre 6](../../06-preprocessor-and-macros.fr.md) et au
[chapitre 8](../../08-graphics.fr.md).

[English](README.md) | [Español](README.es.md) | **Français**

# Fichiers d'inclusion partagés des exemples v32sim

Des copies de trois fichiers du [`lib/` des exemples v32as](../../../v32as/examples/lib/README.fr.md), pour que les exemples v32sim se compilent de façon autonome.

| Fichier | Contenu | Où l'inclure avec `%include` |
|---|---|---|
| [hw.inc](hw.inc) | Des noms (`SCREEN_W`, `COLOR_DARKBLUE`, `BIOS_TEXTURE`, ...) et de petites macros (`CLEAR`, `SELECT_PAD`, `HELD`, `PRESSED`, ...). Aucun code propre. | Au début. |
| [text.asm](text.asm) | Les routines `_print_string`, `_print_int`, `_print_centered` (police du BIOS). | Après votre code. |
| [draw.asm](draw.asm) | La routine `_fill_rect` (un rectangle plein dessiné avec la texture du BIOS). | Après votre code. |

Ils sont expliqués dans la série v32as, au [chapitre 6](../../../v32as/06-preprocessor-and-macros.fr.md#une-bibliothèque-de-jeu).

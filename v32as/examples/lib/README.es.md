[English](README.md) | **Español** | [Français](README.fr.md)

# Archivos de inclusión compartidos de los ejemplos de v32as

| Archivo | Qué es | Dónde hacer su `%include` |
|---|---|---|
| [hw.inc](hw.inc) | Nombres (`SCREEN_W`, `COLOR_RED`, `BIOS_TEXTURE`, ...) y pequeñas macros (`DEFINE_REGION`, `SELECT_TEXTURE`, `DRAW`, `CLEAR`, `TINT`, `SELECT_PAD`, `HELD`, `PRESSED`). No tiene código propio. | Al principio. |
| [text.asm](text.asm) | Rutinas `_print_string`, `_print_int`, `_print_centered` (fuente de la BIOS). | Después de tu código. |
| [draw.asm](draw.asm) | Rutina `_fill_rect` (una región de un píxel de la BIOS ampliada). | Después de tu código. |

Los ejemplos los incluyen mediante una ruta relativa al archivo que los incluye
(`%include "../lib/hw.inc"`), así que no hace falta ninguna opción `-I`. Se
explican en el [capítulo 6](../../06-preprocessor-and-macros.es.md) y en el
[capítulo 8](../../08-graphics.es.md).

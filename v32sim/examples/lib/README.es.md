[English](README.md) | **Español** | [Français](README.fr.md)

# Archivos de inclusión compartidos de los ejemplos de v32sim

Copias de tres archivos de la [carpeta `lib/` de los ejemplos de v32as](../../../v32as/examples/lib/README.es.md), para que los ejemplos de v32sim se compilen por sí solos.

| Archivo | Qué es | Dónde hacer su `%include` |
|---|---|---|
| [hw.inc](hw.inc) | Nombres (`SCREEN_W`, `COLOR_DARKBLUE`, `BIOS_TEXTURE`, ...) y pequeñas macros (`CLEAR`, `SELECT_PAD`, `HELD`, `PRESSED`, ...). No tiene código propio. | Al principio. |
| [text.asm](text.asm) | Rutinas `_print_string`, `_print_int`, `_print_centered` (fuente de la BIOS). | Después de tu código. |
| [draw.asm](draw.asm) | Rutina `_fill_rect` (un rectángulo relleno dibujado con la textura de la BIOS). | Después de tu código. |

Se explican en la serie de v32as, [capítulo 6](../../../v32as/06-preprocessor-and-macros.es.md#una-biblioteca-de-juego).

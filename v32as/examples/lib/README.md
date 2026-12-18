**English** | [Español](README.es.md) | [Français](README.fr.md)

# Shared include files for the v32as examples

| File | What | Where to `%include` it |
|---|---|---|
| [hw.inc](hw.inc) | Names (`SCREEN_W`, `COLOR_RED`, `BIOS_TEXTURE`, ...) and small macros (`DEFINE_REGION`, `SELECT_TEXTURE`, `DRAW`, `CLEAR`, `TINT`, `SELECT_PAD`, `HELD`, `PRESSED`). No code of its own. | At the top. |
| [text.asm](text.asm) | Routines `_print_string`, `_print_int`, `_print_centered` (BIOS font). | After your code. |
| [draw.asm](draw.asm) | Routine `_fill_rect` (a zoomed one-pixel BIOS region). | After your code. |

The examples include them by a path relative to the including file
(`%include "../lib/hw.inc"`), so no `-I` option is needed. They are
explained in [chapter 6](../../06-preprocessor-and-macros.md) and
[chapter 8](../../08-graphics.md).

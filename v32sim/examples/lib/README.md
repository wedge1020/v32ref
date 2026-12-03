# Shared include files for the v32sim examples

Copies of two files of the [v32as examples' `lib/`](../../../v32as/examples/lib/), so that the v32sim examples build on their own.

| File | What | Where to `%include` it |
|---|---|---|
| [hw.inc](hw.inc) | Names (`SCREEN_W`, `COLOR_DARKBLUE`, `BIOS_TEXTURE`, ...) and small macros (`CLEAR`, `SELECT_PAD`, `HELD`, `PRESSED`, ...). No code of its own. | At the top. |
| [text.asm](text.asm) | Routines `_print_string`, `_print_int`, `_print_centered` (BIOS font). | After your code. |

They are explained in the v32as series, [chapter 6](../../../v32as/06-preprocessor-and-macros.md#a-game-library).

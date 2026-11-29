; unused.asm: a routine nobody calls: in an archive it is left out of the program
%include "../../lib/hw.inc"

global _flash

; _flash: clear the screen to white. Clobbers R0.
_flash:
    CLEAR COLOR_WHITE
    ret

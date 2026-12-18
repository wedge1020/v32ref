; score.asm: three numbers shown through a macro from an %include file (chapter 17)
%include "score.inc"

_start:
    mov   R1, [0x1000]
    SHOW  0, R1
    mov   R1, [0x1001]
    SHOW  10, R1
    mov   R1, [0x1002]
    SHOW  20, R1
    hlt

; _show: the number in R0 at column R2 (here: stored in the word 0x1100 + R2)
_show:
    iadd  R2, 0x1100
    mov   [R2], R0
    ret

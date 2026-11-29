; macros.asm: mistakes inside macros and include files (meant to fail)  ; v32ref: expect-fail
%include "shapes.inc"
_main:
    PLOT  10
    SWAP  5, R1
    PLOT  10, 20
    hlt

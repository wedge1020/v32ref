; inmacro.asm: an error found by the assembler, inside a macro expansion (meant to fail)  ; v32ref: expect-fail
%include "shapes.inc"
_main:
    BADREG R1
    hlt

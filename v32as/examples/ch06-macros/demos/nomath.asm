; nomath.asm: the assembler has no expressions (this file is meant to fail)  ; v32ref: expect-fail
%define A 4
%define B 5
_main:
    mov   R0, A+B

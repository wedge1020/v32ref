; typos.asm: five common mistakes, one per line (this file is meant to fail)  ; v32ref: expect-fail
_main:
    mov   R0, 5
    mov   R1, R16
    jmp   _nowhere
    mov   R2, R0, R1
main2:
    iadd  R0 1
    mov   R3, 0777
    hlt

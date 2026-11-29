; octal.asm: the octal trap. A leading zero means octal in v32as and decimal in the official assembler.
_main:
    mov   R0, 010
    mov   R1, 0777
    mov   R2, 10
    hlt

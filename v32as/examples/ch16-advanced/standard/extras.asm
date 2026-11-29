; extras.asm: v32as extensions, each refused by --standard (and by the official assembler)
_main:
    mov   R0, 0b1010            ; binary number
    mov   R1, 2Ah               ; h-suffix hexadecimal
    mov   R2, #42               ; # decimal
    mov   R3, _data+1           ; label + constant
    mov   R4, IP                ; internal register
    hlt
_data:
    integer 1, 2

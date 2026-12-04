; shift.asm: shifts by 4, 32 and 33 (v32sim chapter 17).
; Vircon32's SHL takes any count, but the console's C++ code does a plain host shift, and in C++ a shift by
; 32 or more is undefined: the result depends on the computer the emulator runs on. The results go to
; RAM words 0x100 to 0x105 for v32sim --dump and the oracle's refrun to compare.

_main:
    mov   R0, 1
    shl   R0, 4                 ; 16 on any machine
    mov   [0x100], R0
    mov   R0, 1
    mov   R1, 32
    shl   R0, R1                ; undefined in the emulator's C++
    mov   [0x101], R0
    mov   R0, 1
    mov   R1, 33
    shl   R0, R1
    mov   [0x102], R0
    mov   R0, -1
    mov   R1, -4                ; a negative count shifts the other way
    shl   R0, R1
    mov   [0x103], R0
    mov   R0, 1
    mov   R1, -33
    shl   R0, R1
    mov   [0x104], R0
    mov   R0, 0x12345678
    mov   [0x105], R0           ; a marker: the program got this far
    hlt

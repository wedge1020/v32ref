; late.asm: when is a %define expanded? (a demo for -E -P)
%define COUNT   3
%define LIMIT   COUNT          ; stored as the text "COUNT"
%xdefine FROZEN COUNT          ; expanded now: stored as "3"
%undef  COUNT
%define COUNT   5
_main:
    mov   R0, LIMIT            ; late binding: LIMIT -> COUNT -> 5
    mov   R1, FROZEN           ; still 3
%define LO(x) ((x) & 0xFFFF)
    mov   R3, %eval(LO(0x12345))

; nocard.asm: what happens when a program reads the memory card with no card inserted
;
; Run it WITHOUT -M: the read is a CPU error (InvalidMemoryRead). Never do this: check
; MEM_Connected first (see savecard.asm).
%title   "Ch14: no card"
%version 1.0

_main:
    wait                            ; (so that the cartridge has run a frame)
    mov   R0, [0x30000000]          ; read the first word of the card, with no check
    out   GPU_ClearColor, R0
_loop:
    wait
    jmp   _loop

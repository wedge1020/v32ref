; clear.asm: the smallest useful cartridge, a screen of one colour
;
; Nothing is included: the port names (GPU_ClearColor, GPU_Command, ...)
; and GPUCommand_ClearScreen are known to the assembler itself.
;
; The next two lines describe the cartridge. They change nothing in the program;
; v32as reads them only when it is asked for the ROM definition (--rom-xml).
%title   "Clear"
%version 1.0

_main:
    mov   R0, 0xFF400000            ; colour 0xAABBGGRR: opaque, blue = 0x40
    out   GPU_ClearColor, R0        ; remember it as "the clear colour"

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; fill the screen with it
    wait                            ; stop until the next frame begins
    jmp   _frame                    ; and do it all again

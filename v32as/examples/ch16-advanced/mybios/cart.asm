; cart.asm: a cartridge to try the minimal BIOS with. Blue screen; with -DFAIL it divides by zero first.
%title   "Ch16: test cartridge"
%version 1.0

_main:
    mov   R0, 0xFF800000                ; blue
    out   GPU_ClearColor, R0
%ifdef FAIL
    mov   R1, 1
    mov   R2, 0
    idiv  R1, R2                        ; CPU error 6: the BIOS error vector takes over
%endif
_frame:
    out   GPU_Command, GPUCommand_ClearScreen
    wait
    jmp   _frame

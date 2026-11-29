; main.asm: the main program of a two-file project (the routines it calls live in other objects)
;
;   v32as -C main.asm            -> main.v32ob
;   v32asld ... main.v32ob libgfx.a
%include "../../lib/hw.inc"

extern _draw_box                    ; defined in box.asm: R0 = x, R1 = y, R2 = w, R3 = h, R4 = colour
extern _show_number                 ; defined in number.asm: R0 = x, R1 = y, R2 = value
global _main                        ; (not required: the linker starts at the first word anyway)

_main:
    CLEAR COLOR_DARKBLUE
    mov   R0, 40                    ; a framed box ...
    mov   R1, 40
    mov   R2, 200
    mov   R3, 100
    mov   R4, COLOR_YELLOW
    call  _draw_box
    mov   R0, 60                    ; ... a second one inside the first ...
    mov   R1, 60
    mov   R2, 160
    mov   R3, 60
    mov   R4, COLOR_RED
    call  _draw_box
    mov   R0, 80                    ; ... and a number on top
    mov   R1, 80
    mov   R2, [_answer]
    call  _show_number
_idle:
    wait
    jmp   _idle

_answer:
    integer 42

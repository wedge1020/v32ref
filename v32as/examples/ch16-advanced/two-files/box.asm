; box.asm: _draw_box, a coloured box with a 4-pixel black frame, built on the shared _fill_rect
;
; _fill_rect (from lib/draw.asm) is included HERE and is local to this object: another object
; may include its own copy, or define a different routine with the same name.
%include "../../lib/hw.inc"

global _draw_box

; _draw_box: R0 = x, R1 = y, R2 = width, R3 = height, R4 = colour (0xAABBGGRR). Keeps every register.
_draw_box:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    mov   R4, COLOR_BLACK
    call  _fill_rect                ; the whole rectangle in black: this will be the frame
    iadd  R0, 4                     ; now 4 pixels in from each side ...
    iadd  R1, 4
    isub  R2, 8
    isub  R3, 8
    mov   R4, [SP]                  ; ... the colour we pushed on entry ...
    call  _fill_rect                ; ... for the inside
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

%include "../../lib/draw.asm"

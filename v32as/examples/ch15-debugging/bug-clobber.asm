; bug-clobber.asm: a routine that destroys its caller's register (build with -DFIXED for the fix)
;
; Six yellow squares should appear in a row. With the bug, only the first one does.
%include "../lib/hw.inc"
%title   "Ch15: clobbered register"
%version 1.0

_main:
    CLEAR COLOR_DARKBLUE
    mov   R1, 0                     ; R1 = the number of the cell being drawn
_cells:
    call  _draw_cell
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, 6
    jt    R2, _cells
_idle:
    wait
    jmp   _idle

; _draw_cell: R1 = cell number (0 to 5). Draws a 60 x 60 square at x = 20 + 100 * R1, y = 150.
%ifdef FIXED
; Preserves every register (the convention of chapter 4).
_draw_cell:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    mov   R0, R1
    imul  R0, 100
    iadd  R0, 20                    ; x
    mov   R1, 150                   ; y
    mov   R2, 60                    ; width
    mov   R3, 60                    ; height
    mov   R4, COLOR_YELLOW
    call  _fill_rect
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
%else
; BUG: it uses R1 for the y coordinate, and R1 is the caller's counter. It does not say so, either.
_draw_cell:
    mov   R0, R1
    imul  R0, 100
    iadd  R0, 20                    ; x
    mov   R1, 150                   ; y  <- overwrites the cell number
    mov   R2, 60                    ; width
    mov   R3, 60                    ; height
    mov   R4, COLOR_YELLOW
    call  _fill_rect
    ret
%endif

%include "../lib/draw.asm"

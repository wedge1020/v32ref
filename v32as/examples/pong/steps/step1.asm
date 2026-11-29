; step1.asm: Pong, step 1: an empty court
%include "../../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; dark blue (0xAABBGGRR: blue is 0x28)
%define COLOR_DASH      0xFF606060  ; the dashed centre line

; ---------------------------------------------------------------------------
; The program
; ---------------------------------------------------------------------------
_main:
_frame:
    call  _draw
    wait                            ; sleep until the next frame starts
    jmp   _frame

; _draw: clear the screen and draw the court. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    pop   R0
    ret

; _draw_court: a dashed centre line, 4 x 12 pixel dashes every 24 pixels.
; Preserves every register.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y of the dash
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; width
    mov   R3, 12                    ; height
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (preserves R1, so y survives)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; still on the screen?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"

; hud.asm: score, lives, the level name (and an optional budget read-out)
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE" at (10, 6) and the score as six digits at (70, 6); one life icon
; (region REG_LIFE, centered) per life left, at x = 300 + 26 * i, y = 16; the level name
; right-aligned to end at x = 630. Text last: the BIOS font is another texture.
; Preserves all registers.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_LIFE
    mov   R3, [VAR_LIVES]
    mov   R1, 300                   ; x of the first icon
.life:
    mov   R0, R3
    ile   R0, 0                     ; none left to draw?
    jt    R0, .lives_done
    mov   R2, 16
    DRAW  R1, R2
    iadd  R1, 26
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 10
    mov   R1, 6
    mov   R2, _str_score
    mov   R3, 1
    mov   R4, COLOR_WHITE
    call  _draw_text
    mov   R0, 70
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    mov   R2, [VAR_LEVELPTR]
    mov   R2, [R2+LV_NAME]
    mov   R3, 1
    call  _text_width
    mov   R1, 630
    isub  R1, R0
    mov   R0, R1
    mov   R1, 6
    mov   R4, COLOR_WHITE
    call  _draw_text
%ifdef SHOW_STATS
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, 2073600
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 10
    mov   R1, 30
    mov   R2, _str_cycles
    push  R3
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    pop   R3
    mov   R0, 80
    mov   R2, R3
    mov   R3, 6
    call  _draw_number
    mov   R0, 10
    mov   R1, 50
    mov   R2, _str_pixels
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    mov   R0, 80
    mov   R2, R4
    mov   R3, 7
    call  _draw_number
%endif
    POPALL R0, R1, R2, R3, R4
    ret

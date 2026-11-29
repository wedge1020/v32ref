; hud.asm: score, lives, progress bar and the L-button budget read-out
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE n", the lives as little ships (the ship region at half scale) and a
; progress bar. Text last: the BIOS font is a different texture. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_REGION REG_SHIP
    mov   R0, 0.5
    out   GPU_DrawingScaleX, R0     ; scale ports take floats and are GPU state: they stay
    out   GPU_DrawingScaleY, R0     ; set until we put them back
    mov   R3, [VAR_LIVES]
    mov   R1, LIFE_X0               ; x of the first (rightmost) little ship
.life:
    mov   R0, R3
    ile   R0, 0                     ; no lives left to draw?
    jt    R0, .lives_done
    mov   R2, 8
    DRAW_ZOOMED R1, R2
    isub  R1, 24
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 1.0
    out   GPU_DrawingScaleX, R0
    out   GPU_DrawingScaleY, R0

    mov   R0, [VAR_CAMERA]          ; progress bar along the top edge: width = 640 * camera / LEVEL_LEN
    imul  R0, SCREEN_W
    idiv  R0, LEVEL_LEN
    mov   R2, R0
    mov   R0, 0
    mov   R1, 0
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    mov   R0, 8                     ; the score
    mov   R1, 8
    mov   R2, _str_score
    call  _print_string
    mov   R2, [VAR_SCORE]
    call  _print_int
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; _draw_debug: while L is held, print how much of this frame's budget has been used so
; far: CPU cycles (of 250000) and GPU pixels (of 2073600). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_debug:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_PAD 0
    HELD  R0, INP_GamepadButtonL
    jf    R0, .done
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, PIXEL_BUDGET
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 8
    mov   R1, 336
    mov   R2, _str_cycles
    call  _print_string
    mov   R2, R3
    call  _print_int
    mov   R0, 200
    mov   R2, _str_pixels
    call  _print_string
    mov   R2, R4
    call  _print_int
.done:
    POPALL R0, R1, R2, R3, R4
    ret

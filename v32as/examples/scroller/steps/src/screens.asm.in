; screens.asm: text helpers, the title screen and the end screen
; ---------------------------------------------------------------------------
; The BIOS font: texture -1 holds one 10 x 20 glyph per character code, and the region
; number IS the character. Text at scale n is drawn zoomed and every glyph is 10 * n wide.
; All the routines leave the BIOS texture selected: the caller selects its own again.
; ---------------------------------------------------------------------------

; _text_width: R2 = string, R3 = scale -> R0 = its width in pixels. Preserves all but R0.
_text_width:
    PUSHALL R1, R2
    mov   R0, 0
.count:
    mov   R1, [R2]
    jf    R1, .done
    iadd  R0, 1
    iadd  R2, 1
    jmp   .count
.done:
    imul  R0, R3
    imul  R0, CHAR_W
    POPALL R1, R2
    ret

; ---------------------------------------------------------------------------
; _draw_text: R0 = x, R1 = y (top-left), R2 = string, R3 = scale (a whole number),
; R4 = colour. Scale 1 uses the plain draw command, a larger one the zoomed command
; (a zoomed draw costs 15% more pixels). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_text:
    PUSHALL R0, R2, R5, R6, R7
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_MultiplyColor, R4
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleX, R5     ; scale and colour are GPU state: put back below
    out   GPU_DrawingScaleY, R5
    mov   R7, GPUCommand_DrawRegion
    mov   R5, R3
    ieq   R5, 1
    jt    R5, .plain
    mov   R7, GPUCommand_DrawRegionZoomed
.plain:
    mov   R5, R3
    imul  R5, CHAR_W                ; R5 = how far each character advances
    out   GPU_DrawingPointY, R1
.char:
    mov   R6, [R2]
    jf    R6, .done
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R0
    out   GPU_Command, R7
    iadd  R0, R5
    iadd  R2, 1
    jmp   .char
.done:
    mov   R5, COLOR_WHITE
    out   GPU_MultiplyColor, R5
    mov   R5, 1.0
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    POPALL R0, R2, R5, R6, R7
    ret

; _draw_text_centered: R1 = y, R2 = string, R3 = scale, R4 = colour: centred on the screen.
; Preserves all registers.
_draw_text_centered:
    push  R0
    call  _text_width
    imul  R0, -1
    iadd  R0, SCREEN_W
    idiv  R0, 2                     ; x = (640 - width) / 2
    call  _draw_text
    pop   R0
    ret

; _draw_number: R0 = x, R1 = y, R2 = value, R3 = digits: the value in white at scale 1,
; padded with zeros on the left to that many digits. Preserves all registers.
_draw_number:
    PUSHALL R2, R3, R4, R5
    mov   R4, R3                    ; R4 = digits left to split off
.split:
    mov   R5, R2
    imod  R5, 10
    iadd  R5, '0'
    push  R5                        ; the last digit first: the stack reverses them
    idiv  R2, 10
    isub  R4, 1
    jt    R4, .split
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_DrawingPointY, R1
.draw:
    pop   R5
    out   GPU_SelectedRegion, R5
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, CHAR_W
    isub  R3, 1
    jt    R3, .draw
    POPALL R2, R3, R4, R5
    ret

; ---------------------------------------------------------------------------
; The title screen: the backdrop scrolls at camera speed 1.0 and START or A begins.
; ---------------------------------------------------------------------------
_title_enter:
    push  R0
    mov   R0, 0.0
    mov   [VAR_CAMERA], R0
    pop   R0
    ret

_title_update:
    push  R0
    mov   R0, [VAR_CAMERA]
    fadd  R0, 1.0
    mov   [VAR_CAMERA], R0
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jt    R0, .begin
    in    R0, INP_GamepadButtonA
    ieq   R0, 1
    jf    R0, .done
.begin:
    mov   R0, 0
    mov   [VAR_SCORE], R0
    mov   [VAR_LEVEL], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0         ; the switch happens at the start of the next frame
.done:
    pop   R0
    ret

_title_draw:
    PUSHALL R0, R1
    call  _draw_background
    CENTER_TEXT 110, _str_title, 4, COLOR_YELLOW
    CENTER_TEXT 200, _str_help, 1, COLOR_WHITE
    mov   R0, [VAR_FRAME]
    idiv  R0, 30
    and   R0, 1                     ; it blinks: shown while (frame / 30) is even
    jt    R0, .done
    CENTER_TEXT 260, _str_press, 1, COLOR_WHITE
.done:
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; The end screen: YOU WIN or GAME OVER, the score, and START for the title
; ---------------------------------------------------------------------------
_end_enter:
    ret

_end_update:
    push  R0
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jf    R0, .done
    mov   R0, STATE_TITLE
    mov   [VAR_PENDING], R0
.done:
    pop   R0
    ret

_end_draw:
    PUSHALL R0, R1, R2, R3, R4
    CLEAR COLOR_BLACK               ; nothing else draws here, so this screen needs the clear
    mov   R2, _str_over
    mov   R0, [VAR_WON]
    jf    R0, .headline
    mov   R2, _str_win
.headline:
    mov   R1, 110
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _draw_text_centered
    CENTER_TEXT 190, _str_score, 1, COLOR_WHITE
    mov   R0, 290                   ; (640 - 6 digits * 10) / 2
    mov   R1, 215
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    CENTER_TEXT 280, _str_press, 1, COLOR_WHITE
    POPALL R0, R1, R2, R3, R4
    ret

_nothing:
    ret

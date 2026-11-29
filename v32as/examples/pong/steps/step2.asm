; step2.asm: Pong, step 2: paddles and two gamepads
%include "../../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; dark blue (0xAABBGGRR: blue is 0x28)
%define COLOR_DASH      0xFF606060  ; the dashed centre line

%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels per frame
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2

; ---------------------------------------------------------------------------
; RAM variables (one word each; the stack lives at the top of RAM, far away)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] top edge of each paddle, in pixels (index = player 0 or 1)

; ---------------------------------------------------------------------------
; The program
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    call  _update
    call  _draw
    wait                            ; sleep until the next frame starts
    jmp   _frame

; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; the assembler has no "V_PADDLE_Y + 1"; %eval makes the number
    pop   R0
    ret

; _update: one frame of game logic. Preserves every register.
_update:
    call  _update_paddles
    ret

; _read_dir: R0 = gamepad number (0 or 1)  ->  R0 = -1 (Up), 0 or +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 while Up is held
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret

; _move_paddle: R0 = player (0 or 1), R1 = direction (-1, 0, +1), R2 = speed.
; Moves the paddle and keeps it on the screen. Preserves every register.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * speed
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = the paddle's y ([reg+number] = array element)
    iadd  R3, R4
    imax  R3, 0                     ; clamp: not above the top ...
    imin  R3, PADDLE_MAX_Y          ; ... and not below the bottom
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret

; _update_paddles: both human players. Preserves every register.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; player 0 = gamepad 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, 1                     ; player 1 = gamepad 1
    call  _read_dir
    mov   R1, R0
    mov   R0, 1
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    POPALL R0, R1, R2
    ret

; _draw: clear the screen and draw everything. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    call  _draw_paddles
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

; _draw_paddles: two white bars. Preserves every register.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (preserves R2..R4, so they are set only once)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"

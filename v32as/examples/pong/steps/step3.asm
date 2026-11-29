; step3.asm: Pong, step 3: a ball that bounces off the walls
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

%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; floats: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... and 175.0
%define BALL_MAX_X      %eval(float(SCREEN_W - BALL_SIZE))    ; 630.0: the largest x that fits
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0

; ---------------------------------------------------------------------------
; RAM variables (one word each; the stack lives at the top of RAM, far away)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] top edge of each paddle, in pixels (index = player 0 or 1)
%define V_BALL_X        0x02        ; FLOAT: left edge of the ball, in pixels
%define V_BALL_Y        0x03        ; FLOAT: top edge of the ball
%define V_BALL_VX       0x04        ; FLOAT: velocity, in pixels per frame
%define V_BALL_VY       0x05        ; FLOAT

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
    mov   R0, BALL_START_X          ; a float literal: the assembler stores its bit pattern
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 5.0
    mov   [V_BALL_VX], R0
    mov   R0, 2.0
    mov   [V_BALL_VY], R0
    pop   R0
    ret

; _update: one frame of game logic. Preserves every register.
_update:
    call  _update_paddles
    call  _update_ball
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

; _update_ball: move the ball; for now it bounces off all four edges.
; Preserves every register.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- x axis: position += velocity, then bounce ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0                   ; x < 0 ?
    jf    R2, _update_ball_not_left
    mov   R0, 0.0                   ; put it back exactly on the edge ...
    fsgn  R1                        ; ... and flip the velocity
    jmp   _update_ball_x_done
_update_ball_not_left:
    mov   R2, R0
    fgt   R2, BALL_MAX_X            ; x > 630 ?
    jf    R2, _update_ball_x_done
    mov   R0, BALL_MAX_X
    fsgn  R1
_update_ball_x_done:
    mov   [V_BALL_X], R0
    mov   [V_BALL_VX], R1
    ; --- y axis: the same ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    POPALL R0, R1, R2
    ret

; _draw: clear the screen and draw everything. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
    call  _draw_paddles
    call  _draw_ball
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

; _draw_ball: the ball is a float position; the GPU wants whole pixels, so convert (cfi
; truncates toward zero). Preserves every register.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; float -> integer
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"

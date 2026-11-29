; square.asm: a square that you move with the d-pad of gamepad 0
%include "../lib/hw.inc"
%title   "Hello, square"
%version 1.0

; RAM variables (one word each, from address 0 upward)
%define VAR_X       0x00            ; left edge of the square, in pixels
%define VAR_Y       0x01            ; top edge

; constants
%define SIZE        40              ; the square is 40 x 40 pixels
%define SPEED       4               ; pixels per frame
%define MAX_X       600             ; SCREEN_W - SIZE
%define MAX_Y       320             ; SCREEN_H - SIZE

_main:
    mov   R0, 300                   ; start roughly in the middle
    mov   [VAR_X], R0
    mov   R0, 160
    mov   [VAR_Y], R0

_frame:
    ; ---- update ----
    SELECT_PAD 0                    ; the INP_Gamepad* ports now describe pad 0
    mov   R5, [VAR_X]               ; R5 = x, R6 = y for the rest of the frame
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0                     ; R0 = 1 while Left is held, else 0
    jf    R0, _no_left
    isub  R5, SPEED
_no_left:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _no_right
    iadd  R5, SPEED
_no_right:
    in    R0, INP_GamepadUp
    igt   R0, 0
    jf    R0, _no_up
    isub  R6, SPEED
_no_up:
    in    R0, INP_GamepadDown
    igt   R0, 0
    jf    R0, _no_down
    iadd  R6, SPEED
_no_down:

    imax  R5, 0                     ; keep the square on the screen
    imin  R5, MAX_X
    imax  R6, 0
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    ; ---- draw ----
    CLEAR COLOR_DARKBLUE
    mov   R0, R5                    ; _fill_rect: R0 = x, R1 = y, R2 = w, R3 = h, R4 = colour
    mov   R1, R6
    mov   R2, SIZE
    mov   R3, SIZE
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    wait
    jmp   _frame

%include "../lib/draw.asm"

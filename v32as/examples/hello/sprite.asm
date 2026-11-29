; sprite.asm: a ship sprite from a PNG that you fly with the d-pad
%include "../lib/hw.inc"
%title   "Hello, sprite"
%version 1.0
%texture TEX_SHIP "assets/ship.png"     ; TEX_SHIP becomes texture number 0

; RAM variables
%define VAR_X       0x00            ; where the ship's centre is, in pixels
%define VAR_Y       0x01

; regions of TEX_SHIP
%define REGION_PLAIN    0           ; the ship
%define REGION_FLAME    1           ; the ship with its engine lit

%define SPEED       4
%define MIN_X       16              ; half a sprite: the hotspot is the centre
%define MAX_X       624             ; SCREEN_W - 16
%define MIN_Y       16
%define MAX_Y       344             ; SCREEN_H - 16

_main:
    ; define the two regions once; they stay defined for the whole run
    SELECT_TEXTURE TEX_SHIP
    DEFINE_REGION REGION_PLAIN, 0,  0, 31, 31, 16, 16   ; left half of the image
    DEFINE_REGION REGION_FLAME, 32, 0, 63, 31, 16, 16   ; right half

    mov   R0, 320
    mov   [VAR_X], R0
    mov   R0, 180
    mov   [VAR_Y], R0

_frame:
    ; ---- update ----
    SELECT_PAD 0
    mov   R5, [VAR_X]
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0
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

    imax  R5, MIN_X
    imin  R5, MAX_X
    imax  R6, MIN_Y
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    ; the engine burns while Up is held: "held" is 1 or 0, which is the region number
    in    R7, INP_GamepadUp
    igt   R7, 0                     ; R7 = 0 (REGION_PLAIN) or 1 (REGION_FLAME)

    ; ---- draw ----
    CLEAR COLOR_DARKBLUE
    SELECT_TEXTURE TEX_SHIP         ; (CLEAR does not change it; kept for clarity)
    out   GPU_SelectedRegion, R7
    DRAW  R5, R6

    wait
    jmp   _frame

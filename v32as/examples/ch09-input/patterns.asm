; patterns.asm: chapter 9 -- held / pressed / released / auto-repeat, and a d-pad velocity
;
;   Pad 1 only.  Left: a menu (Up / Down with auto-repeat, A toggles), counters of A presses
;   and X releases.  Bottom left: hold B to charge, let go to fire.  Right: the d-pad
;   accelerates a ball; it slows down by itself.
;   Build:  v32as --build-scripts -o obj/patterns.vbin patterns.asm && ./Make.sh
%include "../lib/hw.inc"
%include <v32as.inc>
%title   "Chapter 9: input patterns"
%version 1.0

; ---------------------------------------------------------------------------
%define REPEAT_DELAY  20                ; frames held before the repeat starts
%define REPEAT_RATE   6                 ; then one repeat every this many frames
%define N_ITEMS       5
%define MAX_CHARGE    90                ; frames: 1.5 seconds
%define CHARGE_SCALE  2                 ; pixels of bar per frame of charge

; the ball: positions and velocities in 1/16 pixel (fixed point), integers
%define ARENA_X       360               ; the arena, in pixels
%define ARENA_Y       50
%define ARENA_W       260
%define ARENA_H       280
%define BALL_SIZE     12
%define ACCEL         5                 ; added to the velocity every frame a direction is held
%define FRICTION      2                 ; taken off every frame, towards 0
%define MAX_SPEED     64                ; 4 pixels per frame
%define LIMIT_X       %eval((ARENA_W - BALL_SIZE) * 16)
%define LIMIT_Y       %eval((ARENA_H - BALL_SIZE) * 16)

; RAM variables
%define CURSOR        0x00              ; selected menu item
%define FLAGS         0x01              ; N_ITEMS words: 0 or 1 (0x01..0x05)
%define A_PRESSES     0x08
%define X_RELEASES    0x09
%define LAST_SHOT     0x0A              ; the charge of the last shot
%define LAST_CHARGE   0x0F              ; the charge on the previous frame (0 when B is not held)
%define BX            0x0B              ; ball position and velocity (1/16 pixel)
%define BY            0x0C
%define VX            0x0D
%define VY            0x0E

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; REPEAT reg, tmp, port     reg = 1 on the frame the button goes down, and again every
;   REPEAT_RATE frames once it has been held for REPEAT_DELAY; else 0.  The port's own frame
;   counter is the timer: no variable is needed.  Clobbers tmp.
%macro REPEAT 3
    in    %1, %3
    mov   %2, %1
    ieq   %2, 1
    jt    %2, %%yes                     ; the first frame
    mov   %2, %1
    igt   %2, REPEAT_DELAY
    jf    %2, %%no                      ; not held long enough
    isub  %1, REPEAT_DELAY
    imod  %1, REPEAT_RATE
    ieq   %1, 0                         ; on every REPEAT_RATE-th frame after the delay
    jmp   %%done
%%yes:
    mov   %1, 1
    jmp   %%done
%%no:
    mov   %1, 0
%%done:
%endmacro

; ACCELERATE vel, minus_port, plus_port
;   One axis of the ball: the velocity (a RAM variable) goes down while `minus_port` is held,
;   up while `plus_port` is held, towards 0 by FRICTION when neither is, and stays within
;   +-MAX_SPEED.  Uses R0 and R1.
%macro ACCELERATE 3
    mov   R0, [%1]
    in    R1, %2
    igt   R1, 0
    jf    R1, %%not_minus
    isub  R0, ACCEL
%%not_minus:
    in    R1, %3
    igt   R1, 0
    jf    R1, %%not_plus
    iadd  R0, ACCEL
%%not_plus:
    in    R1, %2                        ; neither held: friction, towards 0 but never past it
    igt   R1, 0
    jt    R1, %%limit
    in    R1, %3
    igt   R1, 0
    jt    R1, %%limit
    mov   R1, R0
    ilt   R1, 0
    jt    R1, %%negative
    isub  R0, FRICTION
    imax  R0, 0
    jmp   %%limit
%%negative:
    iadd  R0, FRICTION
    imin  R0, 0
%%limit:
    CLAMP R0, -MAX_SPEED, MAX_SPEED
    mov   [%1], R0
%endmacro

; MOVE pos, vel, limit      pos += vel, kept in 0..limit; hitting a wall stops that axis.
%macro MOVE 3
    mov   R0, [%1]
    mov   R1, [%2]
    iadd  R0, R1
    mov   R1, R0
    ilt   R1, 0
    jf    R1, %%not_low
    mov   R0, 0
    mov   R1, 0
    mov   [%2], R1
%%not_low:
    mov   R1, R0
    igt   R1, %3
    jf    R1, %%not_high
    mov   R0, %3
    mov   R1, 0
    mov   [%2], R1
%%not_high:
    mov   [%1], R0
%endmacro

; TEXT x, y, "string": a literal, printed (see chapter 8)
%macro TEXT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %%str
    call  _print_string
    jmp   %%over
%%str:
    string %3
%%over:
%endmacro

; RECT x, y, w, h, color
%macro RECT 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
%endmacro

; ---------------------------------------------------------------------------
_main:
    mov   R0, 0
    mov   [CURSOR], R0
    mov   [A_PRESSES], R0
    mov   [X_RELEASES], R0
    mov   [LAST_SHOT], R0
    mov   [VX], R0
    mov   [VY], R0
    mov   R1, FLAGS                     ; five flags, all 0
    mov   R2, N_ITEMS
_clr:
    mov   [R1], R0
    iadd  R1, 1
    isub  R2, 1
    jt    R2, _clr
    mov   R0, 800                       ; the ball starts in the middle of the arena
    mov   [BX], R0
    mov   R0, 1200
    mov   [BY], R0
    mov   R0, 0
    out   INP_SelectedGamepad, R0       ; pad 1 (number 0): the BIOS may have left another one selected

_frame:
    ; ===== update =====================================================================
    ; --- the menu: auto-repeat on Up and Down ----------------------------------------
    REPEAT R0, R1, INP_GamepadDown
    jf    R0, _no_down
    mov   R0, [CURSOR]
    iadd  R0, 1
    imod  R0, N_ITEMS                   ; wraps from the last to the first
    mov   [CURSOR], R0
_no_down:
    REPEAT R0, R1, INP_GamepadUp
    jf    R0, _no_up
    mov   R0, [CURSOR]
    iadd  R0, %eval(N_ITEMS - 1)        ; + (N - 1) then mod N is "- 1" without a negative
    imod  R0, N_ITEMS
    mov   [CURSOR], R0
_no_up:
    ; --- A: pressed this frame (the port reads exactly 1) ---------------------------
    PRESSED R0, INP_GamepadButtonA
    jf    R0, _no_a
    mov   R1, [CURSOR]
    iadd  R1, FLAGS                     ; R1 = address of the flag of the selected item
    mov   R2, [R1]
    xor   R2, 1
    mov   [R1], R2
    mov   R0, [A_PRESSES]
    INC   R0
    mov   [A_PRESSES], R0
_no_a:
    ; --- X: released this frame (the port reads exactly -1) -----------------------------
    in    R0, INP_GamepadButtonX
    ieq   R0, -1
    jf    R0, _no_x
    mov   R0, [X_RELEASES]
    INC   R0
    mov   [X_RELEASES], R0
_no_x:
    ; --- B: charge while held (the port IS the charge), fire on release -------------------
    in    R0, INP_GamepadButtonB
    ieq   R0, -1
    jf    R0, _no_fire
    ; the charge was the value of the port on the last frame it was held: remember it
    mov   R0, [LAST_CHARGE]
    mov   [LAST_SHOT], R0
_no_fire:
    in    R0, INP_GamepadButtonB
    CLAMP R0, 0, MAX_CHARGE             ; <= 0 means not held: the charge is 0
    mov   [LAST_CHARGE], R0
    ; --- the ball: velocity from the d-pad, then position ---------------------------------
    ACCELERATE VX, INP_GamepadLeft, INP_GamepadRight
    ACCELERATE VY, INP_GamepadUp, INP_GamepadDown
    MOVE  BX, VX, LIMIT_X
    MOVE  BY, VY, LIMIT_Y

    ; ===== draw =======================================================================
    CLEAR COLOR_DARKBLUE
    TEXT  10, 6, "INPUT PATTERNS, PAD 1"
    ; the menu
    mov   R5, 0                         ; R5 = item index
_item:
    mov   R6, R5
    imul  R6, 24
    iadd  R6, 40                        ; R6 = y of this row
    mov   R0, [CURSOR]
    ieq   R0, R5
    jf    R0, _not_cursor
    TINT  COLOR_YELLOW
    mov   R0, 10
    mov   R1, R6
    mov   R2, _str_cursor
    call  _print_string
_not_cursor:
    mov   R0, R5
    iadd  R0, FLAGS
    mov   R0, [R0]                      ; R0 = this item's flag
    mov   R2, _str_off
    jf    R0, _show_flag
    mov   R2, _str_on
_show_flag:
    mov   R0, 30
    mov   R1, R6
    call  _print_string
    mov   R2, _names                    ; the item's name: _names[index]
    iadd  R2, R5
    mov   R2, [R2]
    mov   R0, 80
    call  _print_string
    TINT  COLOR_WHITE
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, N_ITEMS
    jt    R0, _item
    TEXT  10, 166, "UP/DOWN REPEAT, A TOGGLES"
    ; the counters
    TEXT  10, 200, "A PRESSED"
    mov   R0, 150
    mov   R1, 200
    mov   R2, [A_PRESSES]
    call  _print_int
    TEXT  10, 224, "X RELEASED"
    mov   R0, 150
    mov   R1, 224
    mov   R2, [X_RELEASES]
    call  _print_int
    ; charge
    TEXT  10, 262, "B: HOLD, RELEASE TO FIRE"
    mov   R2, [LAST_CHARGE]
    imul  R2, CHARGE_SCALE
    RECT  10, 290, R2, 16, COLOR_GREEN  ; the bar (width in R2: not R0..R1, see RECT)
    TEXT  10, 316, "LAST SHOT"
    mov   R0, 110
    mov   R1, 316
    mov   R2, [LAST_SHOT]
    call  _print_int
    ; the arena and the ball
    RECT  %eval(ARENA_X - 2), %eval(ARENA_Y - 2), %eval(ARENA_W + 4), 2, COLOR_GRAY
    RECT  %eval(ARENA_X - 2), %eval(ARENA_Y + ARENA_H), %eval(ARENA_W + 4), 2, COLOR_GRAY
    RECT  %eval(ARENA_X - 2), %eval(ARENA_Y - 2), 2, %eval(ARENA_H + 4), COLOR_GRAY
    RECT  %eval(ARENA_X + ARENA_W), %eval(ARENA_Y - 2), 2, %eval(ARENA_H + 4), COLOR_GRAY
    TEXT  360, 6, "D-PAD ACCELERATES THE BALL"
    mov   R0, [BX]
    idiv  R0, 16                        ; fixed point back to pixels
    iadd  R0, ARENA_X
    mov   R1, [BY]
    idiv  R1, 16
    iadd  R1, ARENA_Y
    RECT  R0, R1, BALL_SIZE, BALL_SIZE, COLOR_YELLOW
    wait
    jmp   _frame

_names:
    pointer _name_0, _name_1, _name_2, _name_3, _name_4
_name_0:    string "SOUND"
_name_1:    string "MUSIC"
_name_2:    string "SHAKE"
_name_3:    string "HINTS"
_name_4:    string "DEBUG"
_str_cursor: string ">"
_str_on:     string "[X]"
_str_off:    string "[ ]"

%include "../lib/text.asm"
%include "../lib/draw.asm"

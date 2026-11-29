; macros.asm: chapter 6 -- a square you move with the d-pad, written with macros
;
;   Hold A to go faster.  The row of swatches is unrolled by %rep from a colour table;
;   the movement code is one macro used twice (x axis, y axis).
;   Build:  v32as --build-scripts -o obj/macros.vbin macros.asm && ./Make.sh      (add -DSTART_SPEED=4 to change the speed)
%include "../lib/hw.inc"           ; names and small macros: at the TOP, it holds no code
%include <v32as.inc>               ; INC DEC CLAMP SWAP ...  (found beside the v32as program)
%include <control.inc>             ; IF / ELSE / ENDIF, WHILE / ENDWHILE
%title   "Chapter 6: macros"
%version 1.0

; ---------------------------------------------------------------------------
; Constants: expressions are computed here, by the preprocessor
; ---------------------------------------------------------------------------
%ifndef START_SPEED                ; the command line can set it: v32as -DSTART_SPEED=4
%define START_SPEED 2
%endif
%define FAST_SPEED  %eval(START_SPEED * 3)
%define PLAYER_SIZE 24
%define LIMIT_X     %eval(SCREEN_W - PLAYER_SIZE)
%define LIMIT_Y     %eval(SCREEN_H - PLAYER_SIZE)
%define SWATCH_N    8
%define SWATCH_W    %eval(SCREEN_W / SWATCH_N)

; RAM variables (one word each)
%define PLAYER_X    0x00
%define PLAYER_Y    0x01
%define FRAMES      0x02

; ---------------------------------------------------------------------------
; Macros of this program
; ---------------------------------------------------------------------------

; AXIS var, minus_port, plus_port, limit
;   Moves the variable `var` by R2 towards the pressed button and keeps it in 0..limit.
;   Needs R2 = the speed. Uses R0 and R1.
%macro AXIS 4
    mov   R0, [%1]
    HELD  R1, %2
    IF    R1
        isub  R0, R2
    ENDIF
    HELD  R1, %3
    IF    R1
        iadd  R0, R2
    ENDIF
    CLAMP R0, 0, %4
    mov   [%1], R0
%endmacro

; FILL x, y, w, h, color    draw a rectangle: a macro in front of the _fill_rect routine, so
;   that the arguments may be numbers or registers.  Uses R0-R4 and so cannot take them
;   as arguments (every argument is moved into place in order).
%macro FILL 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
%endmacro

_main:
    mov   R0, 308
    mov   [PLAYER_X], R0
    mov   R0, 170
    mov   [PLAYER_Y], R0
    mov   R0, 0
    mov   [FRAMES], R0

    mov   R10, 1                    ; R10 = 1 while the program is running (Start clears it)
    WHILE R10
        ; --- update: speed from the A button, then one AXIS per axis -----------------
        mov   R2, START_SPEED
        in    R0, INP_GamepadButtonA
        igt   R0, 0
        IF    R0
            mov   R2, FAST_SPEED
        ENDIF
        AXIS  PLAYER_X, INP_GamepadLeft, INP_GamepadRight, LIMIT_X
        AXIS  PLAYER_Y, INP_GamepadUp,   INP_GamepadDown,  LIMIT_Y
        mov   R0, [FRAMES]
        INC   R0
        mov   [FRAMES], R0
        PRESSED R0, INP_GamepadButtonStart
        IF    R0
            ZERO  R10                   ; leave the WHILE after this frame is drawn
        ENDIF

        ; --- draw ----------------------------------------------------------------------
        CLEAR COLOR_DARKBLUE
        mov   R0, 0
        mov   R1, 10
        mov   R2, _title
        call  _print_string
        ; the swatches: eight rectangles, unrolled at assembly time (no loop at run time)
%rep SWATCH_N
        FILL  %eval((%@ - 1) * SWATCH_W + 4), 300, %eval(SWATCH_W - 8), 40, [_swatch_colors + %eval(%@ - 1)]
%endrep
        mov   R0, [PLAYER_X]
        mov   R1, [PLAYER_Y]
        mov   R2, PLAYER_SIZE
        mov   R3, PLAYER_SIZE
        mov   R4, COLOR_YELLOW
        call  _fill_rect
        mov   R0, 10
        mov   R1, 340
        mov   R2, [FRAMES]
        call  _print_int
        wait
    ENDWHILE
    ; Start was pressed: say so and stay here
    CLEAR COLOR_DARKBLUE
    mov   R0, 0
    mov   R1, 170
    mov   R2, _stopped
    call  _print_string
_halted:
    wait
    jmp   _halted

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
_title:
    string "MOVE THE SQUARE: D-PAD, HOLD A FOR SPEED, START TO STOP"
_stopped:
    string "STOPPED. THE LOOP LEFT THE WHILE BLOCK."
_swatch_colors:
    integer COLOR_RED, COLOR_GREEN, COLOR_BLUE, COLOR_YELLOW
    integer COLOR_CYAN, COLOR_MAGENTA, COLOR_WHITE, COLOR_GRAY

; ---------------------------------------------------------------------------
; Routines: included AFTER the code, so that _main is the first thing in ROM
; ---------------------------------------------------------------------------
%include "../lib/text.asm"
%include "../lib/draw.asm"

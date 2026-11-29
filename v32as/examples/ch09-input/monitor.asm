; monitor.asm: chapter 9 -- every control of all four gamepad ports, as the ports report them
;
;   Each column is one pad: whether it is connected, then the raw value of its 11 ports
;   (a signed frame count) in green while held and grey while not.
;   Build:  v32as --build-scripts -o obj/monitor.vbin monitor.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 9: gamepad monitor"
%version 1.0

%define COLUMN_W   160
%define ROW_Y0     84
%define ROW_H      20

; ROW "NAME", port        print the name and the value of one port, in the column that starts at
;   x = R5, on the row that starts at y = R7; then R7 moves down by one row.
;   Uses R0-R2 and R6.  The text and number routines of lib/text.asm keep every other register.
%macro ROW 2
    in    R6, %2                        ; R6 = the raw value
    mov   R0, R6
    igt   R0, 0
    jt    R0, %%held
    TINT  COLOR_GRAY                    ; <= 0: not pressed
    jmp   %%print
%%held:
    TINT  COLOR_GREEN                   ; > 0: pressed
%%print:
    mov   R0, R5
    mov   R1, R7
    mov   R2, %%name
    call  _print_string
    mov   R0, R5
    iadd  R0, 70
    mov   R2, R6
    call  _print_int                    ; the number right of the name
    iadd  R7, ROW_H
    jmp   %%over
%%name:
    string %1
%%over:
%endmacro

_main:
_frame:
    CLEAR COLOR_DARKBLUE
    mov   R4, 0                         ; R4 = pad number 0..3
_pad:
    out   INP_SelectedGamepad, R4       ; the INP_Gamepad* ports now belong to this pad
    mov   R5, R4
    imul  R5, COLUMN_W
    iadd  R5, 8                         ; R5 = x of this pad's column
    TINT  COLOR_WHITE
    mov   R0, R5
    mov   R1, 10
    mov   R2, _str_pad
    call  _print_string
    mov   R2, R4
    iadd  R2, 1
    call  _print_int                    ; "PAD 1" .. "PAD 4": the number goes after the word
    in    R0, INP_GamepadConnected      ; a plain 0 or 1
    mov   R1, 34
    jt    R0, _is_connected
    TINT  COLOR_RED
    mov   R0, R5
    mov   R2, _str_no
    call  _print_string
    jmp   _rows
_is_connected:
    TINT  COLOR_CYAN
    mov   R0, R5
    mov   R2, _str_yes
    call  _print_string
_rows:
    mov   R7, ROW_Y0
    ROW   "LEFT",  INP_GamepadLeft
    ROW   "RIGHT", INP_GamepadRight
    ROW   "UP",    INP_GamepadUp
    ROW   "DOWN",  INP_GamepadDown
    ROW   "START", INP_GamepadButtonStart
    ROW   "A",     INP_GamepadButtonA
    ROW   "B",     INP_GamepadButtonB
    ROW   "X",     INP_GamepadButtonX
    ROW   "Y",     INP_GamepadButtonY
    ROW   "L",     INP_GamepadButtonL
    ROW   "R",     INP_GamepadButtonR
    iadd  R4, 1
    mov   R0, R4
    ilt   R0, 4
    jt    R0, _pad
    TINT  COLOR_WHITE
    mov   R0, 8
    mov   R1, 330
    mov   R2, _str_help
    call  _print_string
    wait
    jmp   _frame

_str_pad:  string "PAD "
_str_yes:  string "CONNECTED"
_str_no:   string "NOT CONNECTED"
_str_help: string "> 0: HELD FOR N FRAMES    <= 0: RELEASED FOR N FRAMES"

%include "../lib/text.asm"

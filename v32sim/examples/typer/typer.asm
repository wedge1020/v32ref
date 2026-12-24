; typer.asm: a line editor for the v32io keyboard (the program of chapter 10 of the
; v32sim series)
;
; The keyboard looks like a gamepad. Every key event flips the "strobe" (Left and Right
; take turns), Up held means a press and Down a release, and the seven buttons Start, A,
; B, X, Y, L, R carry the key's code (bit 0 to bit 6). Letters arrive as lower-case codes;
; Shift is a key of its own (codes 6 and 7).
;
; Type a line and press Enter: the program then "works on it" for BUSY_FRAMES frames,
; during which it does not read the keyboard at all. Keys typed then are lost, as they
; would be on the console. That is on purpose: chapter 10 shows it.
%include "../lib/hw.inc"
%title   "v32sim: typer"
%version 1.0

%define KBD_PORT     2           ; the gamepad port of the keyboard: the third gamepad
%define LINE_MAX     40          ; characters in a line
%define BUSY_FRAMES  30          ; frames spent on each line after Enter

%define KEY_LSHIFT   6
%define KEY_RSHIFT   7
%define KEY_BACK     8
%define KEY_ENTER    13

; RAM variables (word addresses)
%define VAR_STROBE   0x00        ; side of the last event: 0 none yet, 1 Left, 2 Right
%define VAR_SHIFT    0x01        ; 1 while a Shift key is down
%define VAR_LEN      0x02        ; characters in the line being typed
%define VAR_LINES    0x03        ; lines entered
%define VAR_KEYS     0x04        ; key presses seen (any key)
%define VAR_BUSY     0x05        ; frames of work left on the last line
%define LINE         0x10        ; the line being typed: LINE_MAX characters and a 0
%define LAST         0x40        ; the last line entered, the same way

_main:
    mov   R0, 0
    mov   [VAR_STROBE], R0
    mov   [VAR_SHIFT], R0
    mov   [VAR_LEN], R0
    mov   [VAR_LINES], R0
    mov   [VAR_KEYS], R0
    mov   [VAR_BUSY], R0
    mov   [LINE], R0
    mov   [LAST], R0
_frame:
    mov   R0, [VAR_BUSY]
    jt    R0, _frame_busy
    call  _read_key
    jmp   _frame_draw
_frame_busy:
    isub  R0, 1                     ; working: the keyboard is not read at all
    mov   [VAR_BUSY], R0
_frame_draw:
    call  _draw
    wait
    jmp   _frame

; _read_key: look at the keyboard (gamepad 2, the third) once; act on a new event.   Clobbers R0-R3.
_read_key:
    SELECT_PAD KBD_PORT
    mov   R1, 0                     ; the side the strobe is on now
    in    R0, INP_GamepadLeft
    igt   R0, 0
    jf    R0, _read_key_right
    mov   R1, 1
    jmp   _read_key_side
_read_key_right:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _read_key_side
    mov   R1, 2
_read_key_side:
    jf    R1, _read_key_done        ; no event has ever arrived
    mov   R0, [VAR_STROBE]
    ieq   R0, R1
    jt    R0, _read_key_done        ; same side as last time: nothing new
    mov   [VAR_STROBE], R1
    call  _key_code                 ; R2 = the code
    in    R0, INP_GamepadUp
    igt   R0, 0                     ; 1 = pressed, 0 = released
    call  _key_event
_read_key_done:
    ret

; _key_code: R2 = the 7-bit code on Start, A, B, X, Y, L, R.   Clobbers R0, R3.
_key_code:
    mov   R2, 0
    mov   R3, 1                     ; the value of the current bit
    in    R0, INP_GamepadButtonStart
    call  _key_bit
    in    R0, INP_GamepadButtonA
    call  _key_bit
    in    R0, INP_GamepadButtonB
    call  _key_bit
    in    R0, INP_GamepadButtonX
    call  _key_bit
    in    R0, INP_GamepadButtonY
    call  _key_bit
    in    R0, INP_GamepadButtonL
    call  _key_bit
    in    R0, INP_GamepadButtonR
    call  _key_bit
    ret
_key_bit:                           ; R2 += R3 if R0 > 0; R3 *= 2
    igt   R0, 0
    jf    R0, _key_bit_next
    iadd  R2, R3
_key_bit_next:
    imul  R3, 2
    ret

; _key_event: R2 = code, R0 = 1 pressed / 0 released.   Clobbers R0, R1, R3.
_key_event:
    mov   R1, R2
    ieq   R1, KEY_LSHIFT
    mov   R3, R2
    ieq   R3, KEY_RSHIFT
    or    R1, R3
    jf    R1, _key_event_not_shift
    mov   [VAR_SHIFT], R0           ; Shift: remember whether it is down
    ret
_key_event_not_shift:
    jf    R0, _key_event_done       ; other keys: only presses matter
    mov   R1, [VAR_KEYS]
    iadd  R1, 1
    mov   [VAR_KEYS], R1
    mov   R1, R2
    ieq   R1, KEY_ENTER
    jt    R1, _enter
    mov   R1, R2
    ieq   R1, KEY_BACK
    jt    R1, _backspace
    mov   R1, R2                    ; printable: 32 to 126
    ilt   R1, 32
    jt    R1, _key_event_done
    mov   R1, R2
    igt   R1, 126
    jt    R1, _key_event_done
    mov   R1, [VAR_SHIFT]           ; Shift + a..z: upper case
    jf    R1, _key_event_add
    mov   R1, R2
    ige   R1, 97
    jf    R1, _key_event_add
    mov   R1, R2
    ile   R1, 122
    jf    R1, _key_event_add
    isub  R2, 32
_key_event_add:
    mov   R1, [VAR_LEN]
    mov   R3, R1
    ige   R3, LINE_MAX
    jt    R3, _key_event_done       ; the line is full
    mov   R3, LINE
    iadd  R3, R1
    mov   [R3], R2
    mov   R0, 0
    mov   [R3+1], R0
    iadd  R1, 1
    mov   [VAR_LEN], R1
_key_event_done:
    ret

_backspace:
    mov   R1, [VAR_LEN]
    jf    R1, _backspace_done
    isub  R1, 1
    mov   [VAR_LEN], R1
    mov   R3, LINE
    iadd  R3, R1
    mov   R0, 0
    mov   [R3], R0
_backspace_done:
    ret

_enter:
    mov   R1, 0                     ; copy LINE to LAST, with its 0
_enter_copy:
    mov   R3, LINE
    iadd  R3, R1
    mov   R0, [R3]
    mov   R3, LAST
    iadd  R3, R1
    mov   [R3], R0
    iadd  R1, 1
    jt    R0, _enter_copy
    mov   R0, 0
    mov   [VAR_LEN], R0
    mov   [LINE], R0
    mov   R0, [VAR_LINES]
    iadd  R0, 1
    mov   [VAR_LINES], R0
    mov   R0, BUSY_FRAMES
    mov   [VAR_BUSY], R0
    ret

; _draw: the screen.   Clobbers R0-R2.
_draw:
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_help
    call  _print_string
    mov   R0, 20
    mov   R1, 60
    mov   R2, _text_prompt
    call  _print_string
    mov   R2, LINE
    call  _print_string
    mov   R2, [VAR_BUSY]
    jt    R2, _draw_no_cursor
    mov   R2, _text_cursor
    call  _print_string
_draw_no_cursor:
    mov   R0, 20
    mov   R1, 100
    mov   R2, _text_last
    call  _print_string
    mov   R2, LAST
    call  _print_string
    mov   R0, 20
    mov   R1, 140
    mov   R2, _text_lines
    call  _print_string
    mov   R2, [VAR_LINES]
    call  _print_int
    mov   R0, 20
    mov   R1, 160
    mov   R2, _text_keys
    call  _print_string
    mov   R2, [VAR_KEYS]
    call  _print_int
    mov   R2, [VAR_BUSY]
    jf    R2, _draw_done
    TINT  COLOR_RED                 ; BUSY in red (TINT uses R0, so before R0 is set)
    mov   R0, 20
    mov   R1, 200
    mov   R2, _text_busy
    call  _print_string
    TINT  COLOR_WHITE
_draw_done:
    ret

_text_help:
    string "TYPE A LINE AND PRESS ENTER"
_text_prompt:
    string "> "
_text_cursor:
    string "_"
_text_last:
    string "LAST: "
_text_lines:
    string "LINES "
_text_keys:
    string "KEYS  "
_text_busy:
    string "BUSY"

%include "../lib/text.asm"

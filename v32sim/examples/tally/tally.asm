; tally.asm: count frames, seconds and presses of A, and show them on the screen
; (the program of chapters 3 and 4 of the v32sim series)
%include "../lib/hw.inc"
%title   "v32sim: tally"
%version 1.0

; RAM variables (word addresses)
%define VAR_FRAMES   0x00       ; frames since the cartridge started
%define VAR_SECONDS  0x01       ; whole seconds (FPS frames each)
%define VAR_PRESSES  0x02       ; how many times A was pressed

%define FPS          60

_main:
    mov   R0, 0
    mov   [VAR_FRAMES], R0
    mov   [VAR_SECONDS], R0
    mov   [VAR_PRESSES], R0
_frame:
    call  _count_time
    call  _count_presses
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_time
    call  _print_string
    mov   R2, [VAR_SECONDS]
    call  _print_int
    mov   R0, 20
    mov   R1, 60
    mov   R2, _text_presses
    call  _print_string
    mov   R2, [VAR_PRESSES]
    call  _print_int
    wait
    jmp   _frame

; _count_time: frames + 1; every FPS frames, seconds + 1.   Clobbers R0, R1.
_count_time:
    mov   R0, [VAR_FRAMES]
    iadd  R0, 1
    mov   [VAR_FRAMES], R0
    imod  R0, FPS
    jt    R0, _count_time_done      ; not a whole second yet
    mov   R1, [VAR_SECONDS]
    iadd  R1, 1
    mov   [VAR_SECONDS], R1
_count_time_done:
    ret

; _count_presses: presses + 1 on the frame A goes down (gamepad 0).   Clobbers R0, R1.
_count_presses:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonA
    jf    R0, _count_presses_done
    mov   R1, [VAR_PRESSES]
    iadd  R1, 1
    mov   [VAR_PRESSES], R1
_count_presses_done:
    ret

_text_time:
    string "TIME    "
_text_presses:
    string "PRESSES "

%include "../lib/text.asm"

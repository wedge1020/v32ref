; hello.asm: text on the screen with the BIOS font
%include "../lib/hw.inc"
%title   "Hello, text"
%version 1.0

_main:
_frame:
    CLEAR COLOR_DARKBLUE            ; wipe the previous frame

    mov   R1, 150                   ; y of the first line
    mov   R2, _greeting
    call  _print_centered           ; centred on the 640-pixel screen

    mov   R0, 200                   ; x of the second line
    mov   R1, 200                   ; y
    mov   R2, _frames_label
    call  _print_string             ; returns R0 = the x after the text
    in    R2, TIM_FrameCounter      ; the number of frames since the cartridge started
    call  _print_int                ; draw it at (R0, R1), right after the label

    wait
    jmp   _frame

_greeting:
    string "Hello, Vircon32!"
_frames_label:
    string "frame counter: "

%include "../lib/text.asm"

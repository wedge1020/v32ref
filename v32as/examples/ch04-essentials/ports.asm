; ports.asm: talking to the hardware with in and out
%include "../lib/hw.inc"
%title   "Ports"
%version 1.0

_main:
_frame:
    ; ---- in: read the gamepad. Port INP_SelectedGamepad picks the pad first ----
    SELECT_PAD 0

    ; ---- out: choose the background from what the A button reads ----
    in    R4, INP_GamepadButtonA
    mov   R0, COLOR_DARKBLUE
    igt   R4, 0                     ; 1 while A is held
    jf    R4, _background_ready
    mov   R0, 0xFF004000            ; dark green while A is held
_background_ready:
    out   GPU_ClearColor, R0        ; two outs: set the colour ...
    out   GPU_Command, GPUCommand_ClearScreen   ; ... then give the command

    ; ---- show the raw values some ports return ----
    mov   R1, 40
    mov   R2, _text_frame
    in    R3, TIM_FrameCounter      ; frames since power-on, BIOS logo included
    call  _show

    mov   R1, 90
    mov   R2, _text_left
    in    R3, INP_GamepadLeft       ; a signed count of frames, not just 0 or 1
    call  _show

    mov   R1, 120
    mov   R2, _text_a
    in    R3, INP_GamepadButtonA
    call  _show

    mov   R1, 150
    mov   R2, _text_connected
    in    R3, INP_GamepadConnected  ; a plain 0 or 1
    call  _show

    mov   R1, 200
    mov   R2, _text_remaining
    in    R3, GPU_RemainingPixels   ; the GPU's pixel budget left for this frame
    call  _show

    wait
    jmp   _frame

; _show: draw "label value" at x = 40. In: R1 = y, R2 = label string, R3 = integer.
; Preserves every register.
_show:
    push  R0
    push  R2
    mov   R0, 40
    call  _print_string
    mov   R2, R3
    call  _print_int
    pop   R2
    pop   R0
    ret

_text_frame:     string "TIM_FrameCounter = "
_text_left:      string "INP_GamepadLeft = "
_text_a:         string "INP_GamepadButtonA = "
_text_connected: string "INP_GamepadConnected = "
_text_remaining: string "GPU_RemainingPixels = "

%include "../lib/text.asm"

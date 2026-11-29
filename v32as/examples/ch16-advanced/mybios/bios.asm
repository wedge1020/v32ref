; bios.asm: the smallest BIOS that does its two jobs: start a cartridge, and handle CPU errors
;
; A BIOS lives in the BIOS page, so it is assembled with -b (addresses from 0x10000000).
; The console starts the CPU at 0x10000004. When a CPU error happens the CPU puts the error
; data in R0-R3 and jumps to 0x10000000, the first word of the BIOS: the error vector.
%title   "Ch16: a minimal BIOS"
%version 1.0
%texture TEX_UNUSED "assets/texture.png"   ; a BIOS definition must hold exactly one texture ...
%sound   SND_UNUSED "assets/silence.wav"      ; ... and exactly one sound

%define VAR_ERROR_CODE  0x00            ; the error handler leaves what it was told here
%define VAR_ERROR_IP    0x01

; --- 0x10000000: the error vector (4 words) ---
    call  _error_handler
    wait                                ; the handler draws; the screen shows it at the end of the frame
    hlt                                 ; nothing more to do: the console stops

; --- 0x10000004: where the console starts the CPU ---
_start:
    mov   R0, 0xFF006000                ; dark green: "the BIOS is running"
    out   GPU_ClearColor, R0
    mov   R5, 30                        ; show the BIOS screen for 30 frames
_logo:
    out   GPU_Command, GPUCommand_ClearScreen
    wait
    isub  R5, 1
    jt    R5, _logo
    in    R0, CAR_Connected             ; is there a cartridge?
    jt    R0, _run_cart
_no_cart:
    mov   R0, 0xFF000060                ; dark red: no cartridge
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    wait
    jmp   _no_cart
_run_cart:
    call  0x20000000                    ; the first word of the cartridge program (it may return)
    hlt

; _error_handler: R0 = error code, R1 = address after the failing instruction.
; Record both in RAM (so a debugger can read them) and paint the screen red.
_error_handler:
    mov   [VAR_ERROR_CODE], R0
    mov   [VAR_ERROR_IP], R1
    mov   R0, 0xFF0000C0
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    ret

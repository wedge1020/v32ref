; cpu-errors.asm: provoke each CPU error on purpose; choose one with -DERR=n (0 to 10)
%include "../lib/hw.inc"
%title   "Ch15: CPU errors"
%version 1.0

%ifndef ERR
  %define ERR 1
%endif

_main:
    mov   R0, COLOR_DARKBLUE        ; a sign of life: if you see blue, the program started
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R5, 0x1234                ; some values to look for in the registers afterwards
    mov   R6, 0x5678
%if ERR == 0
    mov   R1, 0x00400000            ; one word past the end of RAM
    mov   R2, [R1]                  ; 0 InvalidMemoryRead
%elif ERR == 1
    mov   R1, 7
    mov   [_main], R1               ; 1 InvalidMemoryWrite: the cartridge is read-only
%elif ERR == 2
    in    R1, GPU_Command           ; 2 InvalidPortRead: GPU_Command is write-only
%elif ERR == 3
    mov   R1, 5
    out   GPU_RemainingPixels, R1   ; 3 InvalidPortWrite: GPU_RemainingPixels is read-only
%elif ERR == 4
    call  _recurse                  ; 4 StackOverflow: a call that never returns
%elif ERR == 5
    mov   SP, 0x003FFFFF            ; an empty stack (the BIOS has left a few words on it)
    ret                             ; 5 StackUnderflow: there is nothing to return to
%elif ERR == 6
    mov   R1, 10
    mov   R2, 0
    idiv  R1, R2                    ; 6 DivisionError
%elif ERR == 7
    mov   R1, 2.0
    acos  R1                        ; 7 ArcCosineError: acos needs -1.0 to 1.0
%elif ERR == 8
    mov   R1, 0.0
    mov   R2, 0.0
    atan2 R1, R2                    ; 8 ArcTangent2Error: both operands zero
%elif ERR == 9
    mov   R1, 0.0
    log   R1                        ; 9 LogarithmError: log of zero
%elif ERR == 10
    mov   R1, -2.0
    mov   R2, 0.5
    pow   R1, R2                    ; 10 PowerError: negative base, fractional exponent
%else
  %error "ERR must be 0 to 10"
%endif
_idle:
    wait
    jmp   _idle

_recurse:
    call  _recurse
    ret

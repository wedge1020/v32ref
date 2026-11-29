; checksum.asm: hand-written code written the "obvious" way, to see what v32opt makes of it
;
; Fills an array with 0, 3, 6, ... and adds it up, and measures how many CPU cycles the two
; routines took (TIM_CycleCounter). The result is shown on screen: the checksum and the cycles.
%include "../../lib/hw.inc"
%title   "Ch16: optimizer"
%version 1.0

%define N           64                  ; words in the array
%define VAR_SUM     0x00                ; the checksum
%define VAR_CYCLES  0x01                ; cycles used by _fill and _checksum
%define ARRAY       0x10                ; N words of RAM

_main:
    in    R5, TIM_CycleCounter          ; start of the measurement
    call  _fill
    call  _checksum
    in    R6, TIM_CycleCounter
    isub  R6, R5
    mov   [VAR_SUM], R0
    mov   [VAR_CYCLES], R6
_show:
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [VAR_SUM]
    call  _print_int
    mov   R0, 20
    mov   R1, 50
    mov   R2, _text_cycles
    call  _print_string
    mov   R2, [VAR_CYCLES]
    call  _print_int
    wait
    jmp   _show

; _fill: array[i] = 3 * i for i = 0 .. N-1. Clobbers R1 to R4.
_fill:
    mov   R1, 0                         ; i
_fill_loop:
    mov   R2, R1
    imul  R2, 3                         ; 3 * i
    mov   R3, ARRAY
    iadd  R3, R1                        ; the address of array[i]
    mov   [R3], R2
    iadd  R1, 1
    mov   R4, R1
    ilt   R4, N
    jt    R4, _fill_loop
    ret

; _checksum: returns R0 = the sum of the array. Clobbers R1 to R3.
_checksum:
    mov   R0, 0
    mov   R1, 0                         ; i
    mov   R0, 0                         ; (a habit: set it again to be safe)
_checksum_loop:
    mov   R3, ARRAY
    iadd  R3, R1
    mov   R2, [R3]                      ; array[i]
    iadd  R0, R2
    iadd  R1, 1
    mov   R3, R1
    ilt   R3, N
    jt    R3, _checksum_loop
    ret

_text_sum:
    string "SUM    = "
_text_cycles:
    string "CYCLES = "

%include "../../lib/text.asm"

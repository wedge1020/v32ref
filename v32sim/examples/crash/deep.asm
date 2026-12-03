; deep.asm: the sum 1 + 2 + ... + n, computed by a recursive routine.
; Its bug: it computes n - 1 into the wrong register, so every call gets the same n
; and the recursion never ends.
; (chapter 6 of the v32sim series: a stack overflow)
%include "../lib/hw.inc"
%title   "v32sim: deep"
%version 1.0

_main:
    CLEAR COLOR_DARKBLUE
    mov   R0, 10
    call  _sum                  ; R1 = 1 + 2 + ... + 10
    mov   R2, R1
    mov   R0, 20
    mov   R1, 20
    call  _print_int
    wait
    hlt

; _sum: R1 = 1 + 2 + ... + R0 (R0 >= 0).   Clobbers R0.
_sum:
    push  R0
    mov   R1, R0
    ieq   R1, 0                 ; n == 0?
    jt    R1, _sum_zero
    mov   R1, R0
    isub  R1, 1                 ; BUG: n - 1 goes to R1, but _sum takes n in R0
    call  _sum                  ; R1 = sum to n - 1
    pop   R0
    iadd  R1, R0
    ret
_sum_zero:
    pop   R0
    mov   R1, 0
    ret

%include "../lib/text.asm"

; bug-compare.asm: a comparison destroys its first operand (build with -DFIXED for the fix)
;
; Adds 1 + 2 + ... + 10 and shows "SUM = 55". With the bug the loop never ends.
%include "../lib/hw.inc"
%title   "Ch15: compare destroys"
%version 1.0

%define VAR_RESULT  0x00        ; the sum

_main:
    mov   R0, 10
    call  _sum_to
    mov   [VAR_RESULT], R0
_show:
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [VAR_RESULT]
    call  _print_int
    wait
    jmp   _show

; _sum_to: R0 = n, returns R0 = 1 + 2 + ... + n. Clobbers R1, R2 and R3.
_sum_to:
    mov   R1, 0                     ; the running total
    mov   R2, 1                     ; the next number to add
_sum_loop:
    iadd  R1, R2
    iadd  R2, 1
%ifdef FIXED
    mov   R3, R2
    ile   R3, R0                    ; R3 = (R2 <= n); R2 survives
    jt    R3, _sum_loop
%else
    ile   R2, R0                    ; BUG: R2 = 0 or 1 now, the counter is gone
    jt    R2, _sum_loop
%endif
    mov   R0, R1
    ret

_text_sum:
    string "SUM = "

%include "../lib/text.asm"

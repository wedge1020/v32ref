; sum.asm: add the numbers 1..N and show the result (the program used for the debugger sessions)
%include "../lib/hw.inc"
%title   "Ch15: sum"
%version 1.0

; RAM variables
%define VAR_RESULT   0x00       ; the sum, written by _sum_to
%define VAR_COUNT    0x01       ; how many numbers were added (also written by _sum_to)

%define LIMIT        10

_main:
    mov   R0, LIMIT
    call  _sum_to               ; R0 = 1 + 2 + ... + LIMIT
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

; _sum_to: R0 = n   returns R0 = 1 + 2 + ... + n.   Clobbers R1; keeps every other register.
_sum_to:
    push  R2
    push  R3
    mov   R1, 0                 ; the running total
    mov   R2, 1                 ; the next number to add
_sum_loop:
    iadd  R1, R2
    mov   [VAR_COUNT], R2
    iadd  R2, 1
    mov   R3, R2
    ile   R3, R0                ; R3 = (next <= n); a comparison overwrites its first operand
    jt    R3, _sum_loop
    mov   R0, R1
    pop   R3
    pop   R2
    ret

_text_sum:
    string "SUM = "

%include "../lib/text.asm"

; bug-stack.asm: an early exit that skips the pop (build with -DFIXED for the fix)
;
; _find returns the index of the first word of a table that equals R0, or -1. It pushes R2 to keep
; the caller's register, and has two ways out. With the bug, the early one forgets to pop.
%include "../lib/hw.inc"
%title   "Ch15: unbalanced stack"
%version 1.0

%define VAR_FOUND   0x00        ; the index _find returned

_main:
    CLEAR COLOR_DARKBLUE
    mov   R2, 3                     ; a value the caller wants to keep
    mov   R0, 30                    ; look for 30 ...
    call  _find                     ; ... R0 = index, or -1
    mov   [VAR_FOUND], R0
    CLEAR COLOR_GREEN
_idle:
    wait
    jmp   _idle

; _find: R0 = value to look for, returns R0 = its index in _table, or -1 if it is not there.
; Keeps every other register.
_find:
    push  R2
    push  R3
    mov   R2, 0                     ; index
_find_loop:
    mov   R3, _table
    iadd  R3, R2
    mov   R3, [R3]                  ; table[index]
    ieq   R3, R0
    jt    R3, _find_found
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, 5
    jt    R3, _find_loop
    mov   R0, -1
    jmp   _find_done
_find_found:
    mov   R0, R2
%ifndef FIXED
    ret                             ; BUG: leaves from the middle, with R3 and R2 still on the stack
%endif
_find_done:
    pop   R3
    pop   R2
    ret

_table:
    integer 10, 20, 30, 40, 50

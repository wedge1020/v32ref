; routines.asm: call, ret, the stack and a register convention
%include "../lib/hw.inc"
%title   "Routines and the stack"
%version 1.0

_main:
    mov   R5, 77                    ; a value that must survive every call below

_frame:
    CLEAR COLOR_DARKBLUE

    ; ---- a routine with an argument and a result: R0 in, R0 out ----
    mov   R0, 12
    call  _square                   ; R0 = 12 * 12
    mov   R3, R0
    mov   R1, 20
    mov   R2, _text_square
    call  _show

    ; ---- a routine that calls a routine: the stack remembers both returns ----
    mov   R0, 3
    call  _sum_of_squares           ; R0 = 3*3 + 4*4
    mov   R3, R0
    mov   R1, 50
    mov   R2, _text_sumsq
    call  _show

    ; ---- the convention at work: nothing but R0 was touched by those calls ----
    mov   R3, R5
    mov   R1, 80
    mov   R2, _text_kept
    call  _show

    ; ---- the stack pointer: it moves down on push, up on pop ----
    mov   R3, SP                    ; SP is just a register (R15)
    mov   R1, 130
    mov   R2, _text_sp
    call  _show

    push  R5
    push  R5
    push  R5
    mov   R3, SP
    mov   R1, 160
    mov   R2, _text_sp3
    call  _show
    pop   R5                        ; undo the three pushes
    pop   R5
    pop   R5

    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _square: square a number
;   in:  R0 = n (integer)
;   out: R0 = n * n
;   clobbers: nothing else
; ---------------------------------------------------------------------------
_square:
    imul  R0, R0
    ret

; ---------------------------------------------------------------------------
; _sum_of_squares: n*n + (n+1)*(n+1)
;   in:  R0 = n
;   out: R0 = the sum
;   clobbers: nothing else (R1 and R2 are saved and restored)
; ---------------------------------------------------------------------------
_sum_of_squares:
    push  R1                        ; we want R1 and R2 as scratch: keep the caller's
    push  R2
    mov   R1, R0                    ; R1 = n
    call  _square                   ; R0 = n*n
    mov   R2, R0                    ; R2 = n*n
    mov   R0, R1
    iadd  R0, 1                     ; R0 = n + 1
    call  _square                   ; R0 = (n+1)*(n+1)
    iadd  R0, R2
    pop   R2                        ; pop in the reverse order of the pushes
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _show: draw "label value" at x = 40
;   in:  R1 = y, R2 = address of the label string, R3 = integer
;   out: nothing.  Preserves every register.
; ---------------------------------------------------------------------------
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

_text_square:   string "_square(12) = "
_text_sumsq:    string "_sum_of_squares(3) = 3*3 + 4*4 = "
_text_kept:     string "R5, set once at start-up, still = "
_text_sp:       string "SP = "
_text_sp3:      string "SP after three pushes = "

%include "../lib/text.asm"

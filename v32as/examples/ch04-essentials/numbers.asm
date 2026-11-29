; numbers.asm: integers, floats and what a register really holds
%include "../lib/hw.inc"
%title   "Numbers"
%version 1.0

%define LABEL_X     40              ; where every line starts
%define LINE_H      30              ; vertical distance between lines

_main:
_frame:
    CLEAR COLOR_DARKBLUE

    ; ---- integer arithmetic: whole numbers only ----
    mov   R3, 7
    idiv  R3, 2                     ; integer division: 3, the remainder is dropped
    mov   R1, 20
    mov   R2, _text_idiv
    call  _show

    mov   R3, -7
    idiv  R3, 2                     ; rounds toward zero, not down
    mov   R1, 50
    mov   R2, _text_idiv_neg
    call  _show

    mov   R3, 7
    imod  R3, 3                     ; the remainder
    mov   R1, 80
    mov   R2, _text_imod
    call  _show

    ; ---- float arithmetic: the same bits, other instructions ----
    mov   R3, 7.0                   ; the assembler writes the bit pattern of a float
    fdiv  R3, 2.0                   ; 3.5
    fmul  R3, 100.0                 ; 350.0
    cfi   R3                        ; convert Float to Integer: 350
    mov   R1, 130
    mov   R2, _text_float
    call  _show

    mov   R3, 10
    cif   R3                        ; convert Integer to Float: 10 becomes 10.0
    fmul  R3, 0.25                  ; 2.5
    cfi   R3                        ; back to an integer: the fraction is cut off
    mov   R1, 160
    mov   R2, _text_cif
    call  _show

    ; ---- the mistake: an integer instruction on a float, and the reverse ----
    mov   R3, 1.5                   ; R3 holds the bits 0x3FC00000 ...
    mov   R1, 210
    mov   R2, _text_bits
    call  _show                     ; ... and _print_int shows them as an integer

    mov   R3, 3
    fadd  R3, 1.0                   ; float add applied to the integer 3
    mov   R1, 240
    mov   R2, _text_mix
    call  _show

    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _show: draw "label value" on one line
;   in:  R1 = y, R2 = address of the label string, R3 = integer to print
;   out: nothing.  Preserves every register.
; ---------------------------------------------------------------------------
_show:
    push  R0
    push  R2
    mov   R0, LABEL_X
    call  _print_string             ; R0 = x just after the label
    mov   R2, R3
    call  _print_int
    pop   R2
    pop   R0
    ret

_text_idiv:     string "7 / 2 (idiv) = "
_text_idiv_neg: string "-7 / 2 (idiv) = "
_text_imod:     string "7 mod 3 (imod) = "
_text_float:    string "7.0 / 2.0 * 100.0, as integer = "
_text_cif:      string "10 -> 10.0 * 0.25 = 2.5, as integer = "
_text_bits:     string "the integer view of 1.5 = "
_text_mix:      string "3 + 1.0, floats added to an int = "

%include "../lib/text.asm"

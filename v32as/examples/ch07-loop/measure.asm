; measure.asm: chapter 7 -- how many cycles does it cost?  Reads TIM_CycleCounter around
;   a few operations and prints the result.  The same numbers sit in RAM (--dump).
;   Build:  v32as --build-scripts -o obj/measure.vbin measure.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 7: cycle meter"
%version 1.0

%define RESULTS   0x20                  ; RESULTS[i] = the cycles of test i
%define NTESTS    8

; TIME_BEGIN / TIME_END slot: the cycles spent by the instructions between the two
; macros are stored in RESULTS[slot].  `in` itself costs a cycle, so the difference of
; the two readings is one more than the cost of what lies between them.
%macro TIME_BEGIN 0
    in    R10, TIM_CycleCounter
%endmacro
%macro TIME_END 1
    in    R9, TIM_CycleCounter
    isub  R9, R10
    isub  R9, 1
    mov   [%eval(RESULTS + %1)], R9
%endmacro

_main:
    ; test 0: nothing at all (the meter's own overhead must come out as 0)
    TIME_BEGIN
    TIME_END 0

    ; test 1: one macro, CLEAR (mov + out + out)
    TIME_BEGIN
    CLEAR COLOR_BLACK
    TIME_END 1

    ; test 2: DEFINE_REGION, seven ports written
    TIME_BEGIN
    DEFINE_REGION 1, 0, 0, 31, 31, 16, 16
    TIME_END 2

    ; test 3: a filled rectangle through the routine, with its argument set-up
    TIME_BEGIN
    mov   R0, 10
    mov   R1, 10
    mov   R2, 100
    mov   R3, 50
    mov   R4, COLOR_RED
    call  _fill_rect
    TIME_END 3

    ; test 4: a 5-character string
    TIME_BEGIN
    mov   R0, 0
    mov   R1, 0
    mov   R2, _hello
    call  _print_string
    TIME_END 4

    ; test 5: an integer of 5 digits
    TIME_BEGIN
    mov   R0, 0
    mov   R1, 0
    mov   R2, 12345
    call  _print_int
    TIME_END 5

    ; test 6: clear 100 words with a loop
    TIME_BEGIN
    mov   R1, 0x100
    mov   R2, 100
    mov   R3, 0
_clear_loop:
    mov   [R1], R3
    iadd  R1, 1
    isub  R2, 1
    jt    R2, _clear_loop
    TIME_END 6

    ; test 7: clear the same 100 words with SETS (one cycle per word)
    TIME_BEGIN
    mov   R13, 0x100                    ; DR = destination
    mov   R12, 0                        ; SR = the value
    mov   R11, 100                      ; CR = how many words
    sets
    TIME_END 7

_frame:
    CLEAR COLOR_DARKBLUE
    mov   R0, 10                        ; the table of results, one line per test
    mov   R1, 10
    mov   R6, _labels                   ; R6 = the current label, R3 = the current result
    mov   R3, RESULTS
    mov   R4, NTESTS
_row:
    push  R0
    mov   R2, R6
    call  _print_string                 ; the label of the test ...
    mov   R0, 400
    mov   R2, [R3]
    call  _print_int                    ; ... and its cycles
    iadd  R1, 24
    pop   R0
    iadd  R3, 1
_skip:                                  ; advance R6 to the next label (past the 0 word)
    mov   R5, [R6]
    iadd  R6, 1
    jt    R5, _skip
    isub  R4, 1
    jt    R4, _row
    mov   R0, 10
    mov   R2, _total
    call  _print_string
    in    R2, TIM_CycleCounter          ; cycles so far in THIS frame
    mov   R0, 400
    call  _print_int
    wait
    jmp   _frame

_hello:  string "HELLO"
_total:  string "THE FRAME SO FAR"
_labels:
    string "NOTHING"
    string "CLEAR MACRO"
    string "DEFINE_REGION"
    string "FILL RECT + SETUP"
    string "PRINT 5 CHARS"
    string "PRINT 5 DIGITS"
    string "CLEAR 100, LOOP"
    string "CLEAR 100, SETS"

%include "../lib/text.asm"
%include "../lib/draw.asm"

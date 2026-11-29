; bench.asm: measure what things cost, instead of guessing
;
; Every measurement reads TIM_CycleCounter before and after the code under test and keeps the
; difference in RAM; the program then lists the results on screen. All times are CPU cycles.
%include "../../lib/hw.inc"
%title   "Ch16: cycle costs"
%version 1.0

%define SRC         0x1000              ; 256 words of source data
%define DST         0x2000              ; 256 words of destination
%define N           256

; the results table: one RAM word per test (address = test number), in the order of _names below
%define T_EMPTY     0x00
%define T_COPY_LOOP 0x01
%define T_COPY_MOVS 0x02
%define T_FILL_LOOP 0x03
%define T_FILL_SETS 0x04
%define T_SUM_UP    0x05
%define T_SUM_DOWN  0x06
%define T_SUM_UNROLL 0x07
%define T_MUL       0x08
%define T_SHIFT     0x09
%define T_REG       0x0A
%define T_MEM       0x0B
%define TESTS       12

; TIMER_START: remember the cycle counter. TIMER_STOP slot: store the cycles spent in between
; (the `in` that reads the counter at the end is not charged to the code under test).
%macro TIMER_START 0
    in    R10, TIM_CycleCounter
%endmacro
%macro TIMER_STOP 1
    in    R9, TIM_CycleCounter
    isub  R9, R10
    isub  R9, 1
    mov   [%1], R9
%endmacro

_main:
    ; nothing under test: the cost of the measurement itself
    TIMER_START
    TIMER_STOP T_EMPTY

    ; copy 256 words with a loop: 6 instructions per word
    TIMER_START
    mov   R1, SRC
    mov   R2, DST
    mov   R3, N
.copy_loop:
    mov   R4, [R1]
    mov   [R2], R4
    iadd  R1, 1
    iadd  R2, 1
    isub  R3, 1
    jt    R3, .copy_loop
    TIMER_STOP T_COPY_LOOP

    ; the same copy with movs: three setup moves, then movs itself costs one cycle per word
    TIMER_START
    mov   SR, SRC
    mov   DR, DST
    mov   CR, N
    movs
    TIMER_STOP T_COPY_MOVS

    ; fill 256 words with a loop ...
    TIMER_START
    mov   R2, DST
    mov   R3, N
    mov   R4, 7
.fill_loop:
    mov   [R2], R4
    iadd  R2, 1
    isub  R3, 1
    jt    R3, .fill_loop
    TIMER_STOP T_FILL_LOOP

    ; ... and with sets
    TIMER_START
    mov   SR, 7
    mov   DR, DST
    mov   CR, N
    sets
    TIMER_STOP T_FILL_SETS

    ; add the numbers 1 to 100, counting UP: add, increment, compare, branch
    TIMER_START
    mov   R0, 0
    mov   R1, 1
.sum_up:
    iadd  R0, R1
    iadd  R1, 1
    mov   R2, R1
    ile   R2, 100
    jt    R2, .sum_up
    TIMER_STOP T_SUM_UP

    ; the same, counting DOWN to zero: the counter itself is the loop condition
    TIMER_START
    mov   R0, 0
    mov   R1, 100
.sum_down:
    iadd  R0, R1
    isub  R1, 1
    jt    R1, .sum_down
    TIMER_STOP T_SUM_DOWN

    ; counting down, four additions per pass (unrolled): 25 passes
    TIMER_START
    mov   R0, 0
    mov   R1, 100
.sum_unroll:
%rep 4
    iadd  R0, R1
    isub  R1, 1
%endrep
    jt    R1, .sum_unroll
    TIMER_STOP T_SUM_UNROLL

    ; one hundred multiplications, and one hundred shifts
    TIMER_START
    mov   R0, 1
%rep 100
    imul  R0, 3
%endrep
    TIMER_STOP T_MUL
    TIMER_START
    mov   R0, 1
%rep 100
    shl   R0, 1
%endrep
    TIMER_STOP T_SHIFT

    ; one hundred register moves, and one hundred loads from RAM
    TIMER_START
%rep 100
    mov   R1, R2
%endrep
    TIMER_STOP T_REG
    TIMER_START
%rep 100
    mov   R1, [SRC]
%endrep
    TIMER_STOP T_MEM

_show:
    CLEAR COLOR_DARKBLUE
    mov   R3, 0                         ; test number
    mov   R1, 20                        ; y of the row
_row:
    mov   R2, _names
    iadd  R2, R3                        ; the address of pointer number R3 in the table
    mov   R2, [R2]                      ; the pointer: the address of the name
    mov   R0, 20
    call  _print_string
    mov   R2, [R3]                      ; the result of test R3 (the table starts at address 0)
    mov   R0, 300
    call  _print_int
    iadd  R1, 22
    iadd  R3, 1
    mov   R4, R3
    ilt   R4, TESTS
    jt    R4, _row
    wait
    jmp   _show

_names:
    pointer _n_empty
    pointer _n_copy_loop
    pointer _n_copy_movs
    pointer _n_fill_loop
    pointer _n_fill_sets
    pointer _n_sum_up
    pointer _n_sum_down
    pointer _n_sum_unroll
    pointer _n_mul
    pointer _n_shift
    pointer _n_reg
    pointer _n_mem
_n_empty:       string "EMPTY"
_n_copy_loop:   string "COPY 256, LOOP"
_n_copy_movs:   string "COPY 256, MOVS"
_n_fill_loop:   string "FILL 256, LOOP"
_n_fill_sets:   string "FILL 256, SETS"
_n_sum_up:      string "SUM 1..100, UP"
_n_sum_down:    string "SUM 100..1, DOWN"
_n_sum_unroll:  string "SUM, UNROLLED X4"
_n_mul:         string "100 X IMUL"
_n_shift:       string "100 X SHL"
_n_reg:         string "100 X MOV REG"
_n_mem:         string "100 X MOV LOAD"

%include "../../lib/text.asm"

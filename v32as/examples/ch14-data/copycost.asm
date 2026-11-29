; copycost.asm: what copying ROM to RAM costs, with MOVS and with a loop
;
; Copies the 960-word tilemap into RAM twice (MOVS, then a hand-written loop), reads
; TIM_CycleCounter around each copy, checks the result with CMPS and prints the numbers.
%include "../lib/hw.inc"
%title   "Ch14: the cost of a copy"
%version 1.0

%define MAP_WORDS    960
%define RAM_COPY     0x100          ; the destination in RAM
%define V_MOVS_TIME  0x00           ; cycles the MOVS copy took
%define V_LOOP_TIME  0x01           ; cycles the loop copy took
%define V_SAME       0x02           ; CMPS result: 0 means the copies are equal

; PRINT_AT x, y, string: draw a string (a label) with its top-left corner at (x, y)
%macro PRINT_AT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    call  _print_string
%endmacro

_main:
    ; 1. with MOVS: three registers and one instruction
    in    R6, TIM_CycleCounter
    mov   SR, _map
    mov   DR, RAM_COPY
    mov   CR, MAP_WORDS
    movs
    in    R7, TIM_CycleCounter
    isub  R7, R6
    mov   [V_MOVS_TIME], R7

    ; 2. with a loop: load, store, advance, count, branch: 6 instructions a word
    in    R6, TIM_CycleCounter
    mov   R1, _map
    mov   R2, RAM_COPY
    mov   R3, MAP_WORDS
_copy:
    mov   R0, [R1]
    mov   [R2], R0
    iadd  R1, 1
    iadd  R2, 1
    isub  R3, 1
    jt    R3, _copy
    in    R7, TIM_CycleCounter
    isub  R7, R6
    mov   [V_LOOP_TIME], R7

    ; 3. is the copy equal to the original? CMPS: 0 when all words match
    mov   DR, _map
    mov   SR, RAM_COPY
    mov   CR, MAP_WORDS
    cmps  R0
    mov   [V_SAME], R0

_frame:
    CLEAR 0xFF301810
    PRINT_AT 40, 40, _str_title
    PRINT_AT 40, 100, _str_movs
    mov   R0, 240
    mov   R1, 100
    mov   R2, [V_MOVS_TIME]
    call  _print_int
    PRINT_AT 40, 130, _str_loop
    mov   R0, 240
    mov   R1, 130
    mov   R2, [V_LOOP_TIME]
    call  _print_int
    PRINT_AT 40, 180, _str_same
    mov   R0, 240
    mov   R1, 180
    mov   R2, [V_SAME]
    call  _print_int
    wait
    jmp   _frame

_map:
    datafile "assets/map.bin"       ; 960 words

_str_title:
    string   "COPYING 960 WORDS (CYCLES)"
_str_movs:
    string   "MOVS:"
_str_loop:
    string   "LOOP:"
_str_same:
    string   "CMPS (0 = EQUAL):"

%include "../lib/text.asm"

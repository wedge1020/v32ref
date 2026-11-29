; datafile.asm: a binary file included in the cartridge with `datafile`
;
; assets/scores.bin (written by make_assets.py) holds little-endian 32-bit words:
;
;     word 0       the number of records
;     then, per record: an integer (the score) and a float (a speed factor)
;
; The assembler copies the file into the program, word for word, at the label in
; front of the directive. The program lists the records.
%include "../lib/hw.inc"
%title   "Ch14: datafile"
%version 1.0

%define RECORD_SIZE 2               ; words per record: score, speed

; PRINT_AT x, y, string: draw a string (a label) with its top-left corner at (x, y)
%macro PRINT_AT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    call  _print_string
%endmacro

_main:
_frame:
    CLEAR 0xFF301810
    PRINT_AT 40,  20, _str_rank
    PRINT_AT 100, 20, _str_score
    PRINT_AT 220, 20, _str_speed

    mov   R3, _scores
    mov   R4, [R3]                  ; word 0 of the file: how many records follow
    iadd  R3, 1                     ; R3 = the first record
    mov   R5, 70                    ; R5 = y of the line
    mov   R6, 1                     ; R6 = rank
_record:
    mov   R0, 40
    mov   R1, R5
    mov   R2, R6
    call  _print_int
    mov   R0, 100
    mov   R1, R5
    mov   R2, [R3]                  ; the score: an integer
    call  _print_int
    mov   R2, [R3 + 1]              ; the speed: the same word read as a float
    mov   R7, 100.0
    fmul  R2, R7
    cfi   R2                        ; a percentage
    mov   R0, 220
    mov   R1, R5
    call  _print_int
    PRINT_AT 255, R5, _str_percent  ; (the macro puts R5 into R1)
    iadd  R3, RECORD_SIZE
    iadd  R5, 30
    iadd  R6, 1
    isub  R4, 1
    jt    R4, _record

    ; the size of the file, worked out at run time from two labels
    PRINT_AT 40, 260, _str_words
    mov   R2, _scores_end
    mov   R3, _scores
    isub  R2, R3                    ; label - label: words between them
    mov   R0, 160
    mov   R1, 260
    call  _print_int

    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
_scores:
    datafile "assets/scores.bin"
_scores_end:

_str_rank:
    string   "RANK"
_str_score:
    string   "SCORE"
_str_speed:
    string   "SPEED"
_str_percent:
    string   "%"
_str_words:
    string   "WORDS:"

%include "../lib/text.asm"

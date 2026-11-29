; decisions.asm: compare + jt/jf, and loops: a bar chart drawn from a table
%include "../lib/hw.inc"
%title   "Decisions and loops"
%version 1.0

%define BAR_COUNT   10
%define BAR_W       40
%define BAR_STEP    60              ; distance from one bar to the next
%define FIRST_X     50
%define BASE_Y      330             ; the bars stand on this line
%define LIMIT       100             ; taller than this = red

_main:
_frame:
    CLEAR COLOR_DARKBLUE

    mov   R5, _heights              ; R5 = address of the current height
    mov   R6, 0                     ; R6 = bar number
    mov   R7, 0                     ; R7 = the tallest height seen so far
    mov   R8, 0                     ; R8 = how many bars are over LIMIT

_bar_loop:
    mov   R9, [R5]                  ; R9 = this bar's height

    ; if (height > tallest) tallest = height
    mov   R0, R9
    igt   R0, R7                    ; R0 = 1 if R9 > R7, else 0
    jf    R0, _not_taller           ; jump when the answer is "no"
    mov   R7, R9
_not_taller:

    ; colour = (height > LIMIT) ? red : cyan
    mov   R4, COLOR_CYAN
    mov   R0, R9
    igt   R0, LIMIT
    jf    R0, _colour_chosen
    mov   R4, COLOR_RED
    iadd  R8, 1                     ; count it
_colour_chosen:

    ; draw: x = FIRST_X + bar * BAR_STEP, the top edge at BASE_Y - height
    mov   R0, R6
    imul  R0, BAR_STEP
    iadd  R0, FIRST_X
    mov   R1, BASE_Y
    isub  R1, R9
    mov   R2, BAR_W
    mov   R3, R9
    call  _fill_rect                ; preserves every register

    iadd  R5, 1                     ; next height
    iadd  R6, 1                     ; next bar
    mov   R0, R6
    ilt   R0, BAR_COUNT             ; more bars to draw?
    jt    R0, _bar_loop             ; yes: go round again

    ; the summary lines
    mov   R0, 50
    mov   R1, 20
    mov   R2, _text_tallest
    call  _print_string             ; R0 = x after the text
    mov   R2, R7
    call  _print_int

    mov   R0, 50
    mov   R1, 50
    mov   R2, _text_over
    call  _print_string
    mov   R2, R8
    call  _print_int

    wait
    jmp   _frame

_heights:
    integer 30, 80, 140, 60, 200, 120, 90, 160, 40, 100
_text_tallest:  string "tallest bar: "
_text_over:     string "bars taller than 100 (red): "

%include "../lib/text.asm"
%include "../lib/draw.asm"

; sine.asm: lookup tables generated while assembling
;
; The assembler has no sin(), but it has float arithmetic in %assign/%eval and %rep to
; repeat lines. So the tables below are computed by the preprocessor and end up in ROM
; as plain integers and floats; the program only has to index them.
;
;   _sine     64 entries, one full turn, values -100 .. +100 (a rational approximation of sin)
;   _squares  0, 1, 4, 9, ... made with a running sum, no multiplication
;   _ease     17 floats: a smoothstep curve from 0.0 to 1.0
%include "../lib/hw.inc"
%title   "Ch14: generated tables"
%version 1.0

%define SINE_N        64            ; a power of two, so "index & SINE_MASK" wraps around
%define SINE_MASK     63
%define SQUARE_COUNT  16
%define EASE_STEPS    16            ; the table has EASE_STEPS + 1 entries
%define PI            3.14159265

; LOOKUP dst, table, index: dst = table[index]  (word entries, in ROM or RAM)
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; address of the table
    iadd  %1, %3                    ; ... of its index-th word
    mov   %1, [%1]                  ; ... and its contents
%endmacro

_main:
_frame:
    CLEAR 0xFF301810
    in    R6, TIM_FrameCounter      ; R6 = time
    mov   R5, 0                     ; R5 = column, 0 .. 79: eight pixels each
_wave:
    mov   R7, R5
    imul  R7, 3                     ; the phase moves 3 table entries per column ...
    iadd  R7, R6                    ; ... and 1 per frame
    and   R7, SINE_MASK             ; index & 63 wraps the table, no division
    LOOKUP R1, _sine, R7            ; R1 = -100 .. 100
    iadd  R1, 170                   ; the wave's centre line
    mov   R0, R5
    imul  R0, 8
    mov   R2, 8
    mov   R3, 8
    mov   R4, COLOR_CYAN
    call  _fill_rect
    iadd  R7, 16                    ; a quarter turn further on: the cosine
    and   R7, SINE_MASK
    LOOKUP R1, _sine, R7
    iadd  R1, 170
    mov   R0, R5
    imul  R0, 8
    mov   R2, 4
    mov   R3, 4
    mov   R4, COLOR_YELLOW
    call  _fill_rect
    iadd  R5, 1
    mov   R7, R5
    ilt   R7, 80
    jt    R7, _wave

    ; bars as tall as the first 16 squares (divided by 3)
    mov   R5, 0
_bars:
    LOOKUP R3, _squares, R5
    idiv  R3, 3                     ; height
    mov   R1, 350
    isub  R1, R3                    ; top = baseline - height
    mov   R0, R5
    imul  R0, 14
    iadd  R0, 400
    mov   R2, 10
    mov   R4, COLOR_GREEN
    call  _fill_rect
    iadd  R5, 1
    mov   R7, R5
    ilt   R7, SQUARE_COUNT
    jt    R7, _bars

    ; a box eased across the top of the screen: the float table scales a distance
    mov   R0, R6
    idiv  R0, 3                     ; a slower clock
    imod  R0, 32                    ; 0 .. 31
    mov   R1, R0
    ilt   R1, 17
    jt    R1, _going
    mov   R1, 32
    isub  R1, R0                    ; 17 .. 31 -> 15 .. 1: coming back
    mov   R0, R1
_going:                             ; R0 = 0 .. 16 .. 1
    LOOKUP R1, _ease, R0            ; R1 = a float, 0.0 .. 1.0
    fmul  R1, 560.0                 ; the distance, as a float
    cfi   R1                        ; to an integer number of pixels
    iadd  R1, 40
    mov   R0, R1
    mov   R1, 30
    mov   R2, 20
    mov   R3, 20
    mov   R4, COLOR_WHITE
    call  _fill_rect

    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; Generated tables
; ---------------------------------------------------------------------------

; sin(x) for x = 0, 2*pi/64, ... in a full turn, times 100. Bhaskara's approximation:
; for x in [0, pi]   sin(x) ~ 16 x (pi - x) / (5 pi^2 - 4 x (pi - x))   (error < 0.0017)
; and for x in [pi, 2 pi] the same, negated, for x - pi.
%assign i 0
_sine:
%rep SINE_N
  %assign x  i * (2.0 * PI / SINE_N)
  %if x < PI
    %assign s  16 * x * (PI - x) / (5 * PI * PI - 4 * x * (PI - x))
  %else
    %assign y  x - PI
    %assign s  -16 * y * (PI - y) / (5 * PI * PI - 4 * y * (PI - y))
  %endif
    integer  %eval(round(s * 100))
  %assign i i + 1
%endrep

; The squares, from the identity (n + 1)^2 = n^2 + 2n + 1: a running sum.
%assign sq 0
%assign n  0
_squares:
%rep SQUARE_COUNT
    integer  sq
  %assign sq sq + 2 * n + 1
  %assign n  n + 1
%endrep

; smoothstep(t) = t * t * (3 - 2t) for t = 0, 1/16, ... 1: slow, fast, slow
%assign i 0
_ease:
%rep EASE_STEPS + 1
  %assign t  i / float(EASE_STEPS)
    float    %eval(t * t * (3 - 2 * t))
  %assign i i + 1
%endrep

%include "../lib/draw.asm"

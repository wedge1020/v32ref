; lucky.asm: two numbers from the random generator (one before and one after seeding it
; from the clock), the date and time, and the CPU cycles each frame takes
; (the program of chapter 9 of the v32sim series: what makes two runs differ)
%include "../lib/hw.inc"
%title   "v32sim: lucky"
%version 1.0

; RAM variables (word addresses)
%define VAR_LUCKY    0x00       ; 1 to 100, from the generator as the console starts it
%define VAR_DICE     0x01       ; 1 to 6, after seeding the generator from the clock
%define VAR_DATE     0x02       ; TIM_CurrentDate when the cartridge started
%define VAR_TIME     0x03       ; TIM_CurrentTime (seconds since midnight) then
%define VAR_CYCLES   0x04       ; cycles the last frame took to draw its text

_main:
    in    R0, RNG_CurrentValue
    imod  R0, 100
    iadd  R0, 1
    mov   [VAR_LUCKY], R0
    in    R0, TIM_CurrentDate
    mov   [VAR_DATE], R0
    in    R0, TIM_CurrentTime
    mov   [VAR_TIME], R0
    iadd  R0, 1                     ; 0 would be ignored by the generator
    out   RNG_CurrentValue, R0      ; seed it from the clock, as most games do
    in    R0, RNG_CurrentValue
    imod  R0, 6
    iadd  R0, 1
    mov   [VAR_DICE], R0
    mov   R0, 0
    mov   [VAR_CYCLES], R0
_frame:
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_lucky
    call  _print_string
    mov   R2, [VAR_LUCKY]
    call  _print_int
    mov   R0, 20
    mov   R1, 40
    mov   R2, _text_dice
    call  _print_string
    mov   R2, [VAR_DICE]
    call  _print_int
    mov   R0, 20
    mov   R1, 60
    mov   R2, _text_date
    call  _print_string
    mov   R2, [VAR_DATE]
    call  _print_int
    mov   R0, 20
    mov   R1, 80
    mov   R2, _text_time
    call  _print_string
    mov   R2, [VAR_TIME]
    call  _print_int
    mov   R0, 20
    mov   R1, 120
    mov   R2, _text_cycles
    call  _print_string
    mov   R2, [VAR_CYCLES]
    call  _print_int
    in    R0, TIM_CycleCounter      ; cycles used so far in this frame
    mov   [VAR_CYCLES], R0          ; shown on the next frame
    wait
    jmp   _frame

_text_lucky:
    string "LUCKY NUMBER "
_text_dice:
    string "DICE         "
_text_date:
    string "DATE   "
_text_time:
    string "TIME   "
_text_cycles:
    string "CYCLES "

%include "../lib/text.asm"

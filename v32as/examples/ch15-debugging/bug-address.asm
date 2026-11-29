; bug-address.asm: an address where a value is wanted (build with -DFIXED for the fix)
;
; Shows two numbers: the second entry of a table in ROM (20), and a variable in RAM (7).
%include "../lib/hw.inc"
%title   "Ch15: address or value"
%version 1.0

%define VAR_SCORE   0x00        ; the score

_main:
    mov   R0, 7
    mov   [VAR_SCORE], R0
_show:
    CLEAR COLOR_DARKBLUE
%ifdef FIXED
    mov   R2, [_table+1]            ; the WORD at _table + 1
%else
    mov   R2, _table+1              ; BUG: the ADDRESS _table + 1 (a number near 536,870,912)
%endif
    mov   R0, 20
    mov   R1, 20
    call  _print_int
%ifdef FIXED
    mov   R2, [VAR_SCORE]           ; the word at address 0
%else
    mov   R2, VAR_SCORE             ; BUG: the address itself: always 0
%endif
    mov   R0, 20
    mov   R1, 50
    call  _print_int
    wait
    jmp   _show

_table:
    integer 10, 20, 30, 40, 50

%include "../lib/text.asm"

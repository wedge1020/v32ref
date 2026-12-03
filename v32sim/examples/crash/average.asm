; average.asm: frames per bounce of a ball that has not bounced yet.
; Its bug: it divides by the number of bounces, which starts at 0.
; (chapter 6 of the v32sim series: a division error)
%include "../lib/hw.inc"
%title   "v32sim: average"
%version 1.0

%define VAR_FRAMES   0x00
%define VAR_HITS     0x01       ; bounces so far: none yet

_main:
    mov   R0, 0
    mov   [VAR_FRAMES], R0
    mov   [VAR_HITS], R0
_frame:
    mov   R0, [VAR_FRAMES]
    iadd  R0, 1
    mov   [VAR_FRAMES], R0
    call  _show_average
    wait
    jmp   _frame

; _show_average: print FRAMES / HITS.   Clobbers R0-R2.
_show_average:
    CLEAR COLOR_DARKBLUE
    mov   R2, [VAR_FRAMES]
    mov   R1, [VAR_HITS]
    idiv  R2, R1                ; frames per hit
    mov   R0, 20
    mov   R1, 20
    call  _print_int
    ret

%include "../lib/text.asm"

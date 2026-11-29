; number.asm: _show_number, a thin wrapper over the text library
;
; text.asm defines _print_int; it stays local to this object. Only the wrapper is global.
%include "../../lib/hw.inc"

global _show_number

; _show_number: R0 = x, R1 = y, R2 = signed integer. Draws it in white. Keeps R0, R1, R2.
_show_number:
    push  R0
    call  _print_int                ; (it leaves R0 = the x after the last digit; we restore ours)
    pop   R0
    ret

%include "../../lib/text.asm"

; top.asm: what happens when a routine file is included BEFORE _main (do not do this)
%include "../../lib/hw.inc"
%include "../../lib/text.asm"       ; WRONG PLACE: its code now comes first in ROM

_main:
    mov   R0, 10
    mov   R1, 10
    mov   R2, _hello
    call  _print_string
_end:
    wait
    jmp   _end
_hello:
    string "HELLO"

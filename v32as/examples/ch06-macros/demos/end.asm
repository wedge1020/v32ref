; end.asm: the same program with text.asm included AFTER the code
%include "../../lib/hw.inc"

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
%include "../../lib/text.asm"

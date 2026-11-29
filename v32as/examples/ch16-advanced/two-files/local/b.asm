; b.asm: the main program, with its own private _helper: the same name as the one in a.asm
extern _a

_main:
    call  _a
    call  _helper
    hlt

_helper:                            ; local to this object
    mov   R0, 2
    ret

; a.asm: one global routine and a private helper called _helper
global _a

_a:
    call  _helper
    ret

_helper:                            ; local to this object
    mov   R0, 1
    ret

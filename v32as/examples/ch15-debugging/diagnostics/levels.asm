; levels.asm: includes a file that checks a -D setting (meant to fail without -DLEVEL=n)  ; v32ref: expect-fail
%include "levels.inc"
_main:
    hlt

; included.asm: the error is in an included file (meant to fail)  ; v32ref: expect-fail
%include "broken.inc"
_main:
    call  _helper
    hlt

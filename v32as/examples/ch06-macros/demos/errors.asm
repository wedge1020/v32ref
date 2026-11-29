; errors.asm: how the macro libraries report mistakes. Pick one with -DBAD=1, 2, 3 or 4.  ; v32ref: expect-fail
%include <v32as.inc>
%include <control.inc>

%macro SETX x
  %ifreg x
    out   GPU_DrawingPointX, x
  %elifnum x
    mov   R0, x
    out   GPU_DrawingPointX, R0
  %else
    %error "SETX wants a register or a number"
  %endif
%endmacro

_main:
%ifndef BAD
%define BAD 0
%endif
%if BAD == 1
    INC   5                     ; INC wants a register
%elif BAD == 2
    SETX  GPU_Command           ; neither a register nor a number
%elif BAD == 3
    mov   R0, 1
    ENDIF                       ; no IF is open
%elif BAD == 4
    mov   R0, 1
    IF    R0
    nop
%endif

; macro.asm: statement macros (a demo for -E -P, not a cartridge)
%include <v32as.inc>

; A default value, and a macro that writes the same instructions every time:
%macro BOUND reg, lo=0, hi=255
    imax  reg, lo
    imin  reg, hi
%endmacro

; Operand tests: one macro, two shapes, and a real message for a wrong call.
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

; A label that belongs to one expansion only:
%macro WAIT_N reg, count
    mov   reg, count
%%again:
    wait
    isub  reg, 1
    jt    reg, %%again
%endmacro

_main:
    BOUND R3
    BOUND R3, 8, 600
    BOUND R3, , 100
    SETX  R1
    SETX  320
    WAIT_N R2, 10
    WAIT_N R2, 20
    PUSHALL R1, R2, R3
    POPALL  R1, R2, R3
    INC   R4
    INC   R4, 8
    CLAMP R5, 0, 359
_next:  SWAP R6, R7

; shapes.inc: a tiny macro library used to show how diagnostics name macros and includes
%macro PLOT 2
    mov   R0, %1
    out   GPU_DrawingPointX, R0
    mov   R0, %2
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegion
%endmacro

%macro SWAP 2
  %ifnreg %1
    %error "SWAP: the first operand must be a register"
  %endif
    push  %1
    push  %2
    pop   %1
    pop   %2
%endmacro


; BADREG: a macro whose expansion is wrong on purpose (R16 does not exist), to show that
; mistakes found by the assembler proper also name the macro they came from
%macro BADREG 1
    mov   %1, R16
%endmacro

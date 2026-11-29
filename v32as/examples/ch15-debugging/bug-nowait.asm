; bug-nowait.asm: a game loop that never waits for the frame (build with -DFIXED for the fix)
;
; A white square should slide across the screen at one pixel per frame (about 10 seconds for
; the whole way). Without `wait` the loop runs thousands of times per frame instead.
%include "../lib/hw.inc"
%title   "Ch15: missing wait"
%version 1.0

%define VAR_X       0x00        ; x position of the square

_main:
    mov   R0, 0
    mov   [VAR_X], R0
_frame:
    CLEAR COLOR_DARKBLUE
    mov   R0, [VAR_X]
    mov   R1, 160
    mov   R2, 40
    mov   R3, 40
    mov   R4, COLOR_WHITE
    call  _fill_rect
    mov   R0, [VAR_X]
    iadd  R0, 1                     ; one pixel per pass through the loop ...
    imod  R0, 600
    mov   [VAR_X], R0
%ifdef FIXED
    wait                            ; ... and one pass per frame
%endif
    jmp   _frame

%include "../lib/draw.asm"

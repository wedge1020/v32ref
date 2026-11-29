; bug-float.asm: an integer where a float is needed (build with -DFIXED for the fix)
;
; A red rectangle, 300 pixels wide and 100 high, zoomed up from the one-pixel BIOS region.
; The GPU's scale ports take FLOATS. An integer 300 read as a float is a tiny number near zero.
%include "../lib/hw.inc"
%title   "Ch15: float or integer"
%version 1.0

_main:
    CLEAR COLOR_DARKBLUE
    mov   R0, -1
    out   GPU_SelectedTexture, R0   ; the BIOS texture
    mov   R0, REGION_PIXEL
    out   GPU_SelectedRegion, R0    ; its white pixel
    TINT  COLOR_RED
%ifdef FIXED
    mov   R0, 300.0                 ; a float constant: the assembler writes the float's bits
    mov   R1, 100
    cif   R1                        ; or convert an integer with CIF (integer to float)
%else
    mov   R0, 300                   ; BUG: the integer 300, whose bits mean 4.2e-43 as a float
    mov   R1, 100
%endif
    out   GPU_DrawingScaleX, R0
    out   GPU_DrawingScaleY, R1
    mov   R0, 170
    out   GPU_DrawingPointX, R0
    mov   R0, 130
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegionZoomed
_idle:
    wait
    jmp   _idle

; draw.asm: filled rectangles without a texture of your own
;
;   %include "../lib/draw.asm"       (AFTER your own code, like text.asm)
;
;   _fill_rect   R0 = x, R1 = y (top-left), R2 = width, R3 = height (integers, pixels),
;                R4 = colour (0xAABBGGRR). Preserves every register.
;
; How: the BIOS texture (-1) has a region, number 256, that is a single white pixel. Drawn
; zoomed by (width, height) it covers exactly that rectangle, and the multiply colour paints
; it. The routine leaves the BIOS texture selected, the scale at 1.0 and the multiply colour
; white.

_fill_rect:
    push  R5
    mov   R5, -1
    out   GPU_SelectedTexture, R5       ; BIOS texture
    mov   R5, 256
    out   GPU_SelectedRegion, R5        ; its one-pixel region
    out   GPU_MultiplyColor, R4         ; white * colour = colour
    mov   R5, R2
    cif   R5                            ; the scale ports take floats
    out   GPU_DrawingScaleX, R5
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleY, R5
    out   GPU_DrawingPointX, R0
    out   GPU_DrawingPointY, R1
    out   GPU_Command, GPUCommand_DrawRegionZoomed
    mov   R5, 1.0                       ; put the shared GPU state back
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    mov   R5, 0xFFFFFFFF
    out   GPU_MultiplyColor, R5
    pop   R5
    ret

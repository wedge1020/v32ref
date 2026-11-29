; step1.asm: a sprite sheet and its regions (chapter 12, step 1)
%include "../../lib/hw.inc"
%title   "Snake step 1"
%version 1.0
%texture TEX_SHEET "../assets/snake.png"

%define CELL        20              ; a grid cell is 20 x 20 pixels
%define NUM_TILES   7               ; the sheet is 7 tiles in a row

_main:
    call  _define_regions
_frame:
    CLEAR 0xFF281818
    SELECT_TEXTURE TEX_SHEET        ; the sheet, not the BIOS font
    mov   R1, 0                     ; R1 = tile number
_show_tiles:
    out   GPU_SelectedRegion, R1    ; region number = tile number
    mov   R2, R1
    imul  R2, 30
    iadd  R2, 40                    ; x = 40 + tile * 30
    DRAW  R2, 100
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES             ; more tiles to show?
    jt    R2, _show_tiles
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_regions: one GPU region per tile of the sheet; region i = tile i
; inputs: none   outputs: none   clobbers: R0 (selects the sheet texture)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R1, 0                     ; R1 = region (and tile) number
_define_next:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, CELL                  ; R2 = left edge of the tile
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2    ; hotspot = top-left corner (set after min)
    iadd  R2, %eval(CELL - 1)       ; R2 = right edge (inclusive)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(CELL - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES
    jt    R2, _define_next
    pop   R2
    pop   R1
    ret

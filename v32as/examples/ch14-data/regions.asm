; regions.asm: a region table in ROM, read by a loop
;
; The icons in assets/icons.png have different sizes, so no formula gives their
; rectangles: they are data. Each row of _regions is one region (7 words) and
; _define_regions copies every row into the GPU's region ports.
%include "../lib/hw.inc"
%title   "Ch14: a region table"
%version 1.0
%texture TEX_ICONS "assets/icons.png"

%define ICON_COUNT   4              ; rows in _regions
%define REGION_SIZE  7              ; words per row: id, min x, min y, max x, max y, hot x, hot y

_main:
    call  _define_regions
_frame:
    CLEAR 0xFF301810
    SELECT_TEXTURE TEX_ICONS
    mov   R1, 0                     ; R1 = icon (and region) number
_draw_icons:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, 130
    iadd  R2, 100                   ; x = 100 + icon * 130 (where the hotspot lands)
    DRAW  R2, 180
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, ICON_COUNT
    jt    R2, _draw_icons
    ; mark the drawing points, to see that they are where the hotspots land
    mov   R0, 98
    mov   R1, 178
    mov   R2, 5
    mov   R3, 5
    mov   R4, COLOR_RED
    mov   R5, 4                     ; four markers, 130 pixels apart
_markers:
    call  _fill_rect
    iadd  R0, 130
    isub  R5, 1
    jt    R5, _markers
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_regions: define every region of _regions on the icon texture
; inputs: none   outputs: none   clobbers: R0 (selects TEX_ICONS)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_ICONS
    mov   R1, _regions              ; R1 = the row being read
    mov   R2, ICON_COUNT            ; R2 = rows left
_define_row:
    mov   R0, [R1]
    out   GPU_SelectedRegion, R0
    mov   R0, [R1 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R1 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R1 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R1 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R1 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R1 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R1, REGION_SIZE           ; next row
    isub  R2, 1
    jt    R2, _define_row
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; The region table: id, min x, min y, max x, max y, hotspot x, hotspot y
; ---------------------------------------------------------------------------
_regions:
    integer  0,   0,  0,  15, 15,   8,  8      ; coin  16 x 16, hotspot in the middle
    integer  1,  20,  0,  43, 19,  32, 10      ; heart 24 x 20, hotspot in the middle
    integer  2,  50,  0,  81, 11,  66,  6      ; key   32 x 12, hotspot in the middle
    integer  3,   0, 24,  39, 63,  20, 44      ; star  40 x 40, hotspot in the middle

%include "../lib/draw.asm"

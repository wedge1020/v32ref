; regions.asm: chapter 8 -- one texture, four ways of defining its regions
;
;   assets/sheet.png is just pixels.  The program defines 20 regions of it, at run time:
;       ids  0..3   DEFINE_REGION, one statement per region
;       ids  4..7   a table in ROM read by a loop       (_define_from_table)
;       ids  8..11  a grid defined by a loop            (_define_grid)
;       ids 12..19  a grid unrolled at assembly time    (%rep)
;   then draws each region with its hotspot at a red cross, and the whole sheet below.
;
;   Build:  v32as --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
;   With the regions defined by the official Texture Region Editor's export instead:
;           v32as -DUSE_EDITOR --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 8: regions"
%version 1.0
%texture TEX_SHEET "assets/sheet.png"

%define N_REGIONS    20
%define REGION_SHEET 20                 ; one more region: the whole texture

_main:
    SELECT_TEXTURE TEX_SHEET            ; every region definition below is for this texture
%ifdef USE_EDITOR
    ; the export of the Texture Region Editor (editor/sheet_regions.asm), see the chapter
    call  _define_regions_sheet
%else
    ; ids 0..3: the macro, one statement per region.  Arguments: id, then the rectangle
    ; (minx, miny, maxx, maxy: inclusive) and the hotspot, all in TEXTURE pixels.
    DEFINE_REGION 0,   0,  0,  31, 31,  16, 16       ; ship: hotspot in the middle
    DEFINE_REGION 1,  32,  0,  63, 31,  48, 16       ; glow: the same
    DEFINE_REGION 2,  64,  0,  95, 31,  64,  0       ; block: hotspot = its top-left corner
    DEFINE_REGION 3,  96,  0, 127, 31, 112, 16       ; gem
    ; ids 4..7: a table in ROM and a loop
    mov   R2, _region_table
    call  _define_from_table
    ; ids 8..11: four 32 x 32 frames in a row, hotspot at the centre of each cell
    mov   R0, 8                         ; first id
    mov   R1, 128                       ; x0
    mov   R2, 0                         ; y0
    mov   R3, 32                        ; cell width
    mov   R4, 32                        ; cell height
    mov   R5, 4                         ; columns
    mov   R6, 1                         ; rows
    mov   R7, 16                        ; hotspot offset inside the cell: x
    mov   R8, 16                        ;                                 y
    call  _define_grid
    ; ids 12..19: eight 16 x 16 tiles, unrolled by the preprocessor; %@ counts 1, 2, 3 ...
%rep 8
    DEFINE_REGION %eval(11 + %@), %eval((%@ - 1) * 16), 32, %eval((%@ - 1) * 16 + 15), 47, %eval((%@ - 1) * 16), 32
%endrep
%endif
    ; the whole texture as one more region, with the hotspot in its top-left corner
    DEFINE_REGION REGION_SHEET, 0, 0, 255, 127, 0, 0

_frame:
    CLEAR COLOR_DARKBLUE
    SELECT_TEXTURE TEX_SHEET
    mov   R5, 0                         ; R5 = region id
_cell:
    ; cell column = id mod 10, cell row = id / 10; the hotspot goes to (20 + 64 col, 60 + 100 row)
    mov   R6, R5
    imod  R6, 10
    imul  R6, 64
    iadd  R6, 20                        ; R6 = x of the hotspot
    mov   R7, R5
    idiv  R7, 10
    imul  R7, 100
    iadd  R7, 60                        ; R7 = y of the hotspot
    SELECT_REGION R5                    ; (a register works as well as a number: see the macro)
    DRAW  R6, R7
    ; a small cross at the hotspot, to see where it lands
    mov   R0, R6
    isub  R0, 3
    mov   R1, R7
    mov   R2, 7
    mov   R3, 1
    mov   R4, COLOR_RED
    call  _fill_rect
    mov   R0, R6
    mov   R1, R7
    isub  R1, 3
    mov   R2, 1
    mov   R3, 7
    call  _fill_rect
    ; the id under it
    mov   R0, R6
    isub  R0, 10
    mov   R1, R7
    iadd  R1, 40
    mov   R2, R5
    call  _print_int
    SELECT_TEXTURE TEX_SHEET            ; _print_int selected the BIOS texture; come back
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, N_REGIONS
    jt    R0, _cell
    ; the whole texture, 1:1, at the bottom
    SELECT_REGION REGION_SHEET
    DRAW  0, 228
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_from_table: define regions from rows in ROM, until a row whose id is -1
;   in:  R2 = address of the table; each row is 7 words: id, minx, miny, maxx, maxy, hotx, hoty
;   out: nothing (the selected texture is the one that is changed); R2 is not preserved
; ---------------------------------------------------------------------------
_define_from_table:
    push  R0
    push  R1
.row:
    mov   R0, [R2]                      ; the id ...
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                     ; ... -1 ends the table
    out   GPU_SelectedRegion, R0
    mov   R0, [R2 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R2 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R2 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R2 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R2 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R2 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R2, 7                         ; next row
    jmp   .row
.done:
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _define_grid: define columns x rows equal regions of the selected texture, consecutive ids,
;   row by row.  The hotspot sits at the same place inside every cell.
;   in:  R0 = first id, R1 = x0, R2 = y0 (top-left corner of the first cell), R3 = cell width,
;        R4 = cell height, R5 = columns, R6 = rows, R7 = hotspot x, R8 = hotspot y (offsets
;        from the cell's top-left corner)
;   out: R0 = the next free id; every other register is preserved
; ---------------------------------------------------------------------------
_define_grid:
    push  R2
    push  R6
    push  R9
    push  R10
.row:
    mov   R10, 0                        ; R10 = column index
.cell:
    out   GPU_SelectedRegion, R0
    mov   R9, R10
    imul  R9, R3
    iadd  R9, R1                        ; R9 = left edge of this cell
    out   GPU_RegionMinX, R9
    iadd  R9, R7
    out   GPU_RegionHotspotX, R9        ; hotspot = left edge + offset
    isub  R9, R7
    iadd  R9, R3
    isub  R9, 1                         ; right edge: min + width - 1 (the bounds are inclusive)
    out   GPU_RegionMaxX, R9
    out   GPU_RegionMinY, R2
    mov   R9, R2
    iadd  R9, R8
    out   GPU_RegionHotspotY, R9
    isub  R9, R8
    iadd  R9, R4
    isub  R9, 1
    out   GPU_RegionMaxY, R9
    iadd  R0, 1                         ; next id
    iadd  R10, 1                        ; next column
    mov   R9, R10
    ilt   R9, R5
    jt    R9, .cell
    iadd  R2, R4                        ; next row down
    isub  R6, 1
    jt    R6, .row
    pop   R10
    pop   R9
    pop   R6
    pop   R2
    ret

; ---------------------------------------------------------------------------
; Data: id, minx, miny, maxx, maxy, hotspot x, hotspot y   (inclusive corners, texture pixels)
; ---------------------------------------------------------------------------
_region_table:
    integer 4,    0, 64,  43, 87,    0,  64        ; banner: hotspot top-left
    integer 5,   64, 64,  79, 79,   72,  72        ; heart: centre
    integer 6,   96, 64, 119, 111, 108, 111        ; tower: bottom centre, it stands on the drawing point
    integer 7,  128, 64, 159, 79,  159,  72        ; arrow: the tip, middle of the right edge
    integer -1                                      ; end of the table

%include "../lib/text.asm"
%include "../lib/draw.asm"
%ifdef USE_EDITOR
%define sheet TEX_SHEET                 ; the editor names the texture after the file: sheet
%include "editor/sheet_regions.asm"
%endif

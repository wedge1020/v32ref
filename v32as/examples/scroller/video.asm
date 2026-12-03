; video.asm: regions, the parallax backdrop, the ground and the tile map lookups
; ---------------------------------------------------------------------------
; _define_regions: define the regions of the SELECTED texture from a table. R0 = the
; table: groups of seven words (id, x, y, width, height, hotspot x, hotspot y), ended by
; an id of 0. The table says width and height, like an artist; the GPU wants the
; inclusive corner (x + width - 1) and a hotspot in TEXTURE coordinates (the corner
; plus the table's offset). Preserves all registers.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3, R4
.next:
    mov   R1, [R0]                  ; id: 0 ends the table
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; max x = x + width - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; max y = y + height - 1
    out   GPU_RegionMaxY, R1
    mov   R4, [R0+5]
    iadd  R2, R4
    out   GPU_RegionHotspotX, R2    ; hotspot = corner + offset
    mov   R4, [R0+6]
    iadd  R3, R4
    out   GPU_RegionHotspotY, R3
    iadd  R0, 7
    jmp   .next
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; _init: define every region of both textures; gamepad 0 is the only one we read.
_init:
    push  R0
    SELECT_TEXTURE TEX_SHEET
    mov   R0, _sheet_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_PAD 0
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_layer: one parallax layer. R0 = region, R1 = y (integer), R2 = factor (float):
; the layer moves that fraction of the camera's speed. It is 640 wide and repeats: drawn
; at -offset and, when offset > 0, again at 640 - offset, where
; offset = (int)(camera * factor) mod 640. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    fmul  R3, R2
    cfi   R3                        ; the truncation of (int)(camera * factor)
    imod  R3, SCREEN_W              ; R3 = how far this layer has slid
    mov   R4, R3
    NEG   R4
    DRAW  R4, R1                    ; the picture, shifted left
    jf    R3, .done
    iadd  R4, SCREEN_W
    DRAW  R4, R1                    ; its repeat fills the gap on the right
.done:
    POPALL R3, R4
    ret

; _draw_background: the stars (top y = 0, 0.1 of the camera), then the mountains
; (top y = 220, 0.35). Leaves the sheet texture selected. Preserves all registers.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_STARS
    mov   R1, 0
    mov   R2, 0.1
    call  _draw_layer
    mov   R0, REG_MOUNTAINS
    mov   R1, 220
    mov   R2, 0.35
    call  _draw_layer
    SELECT_TEXTURE TEX_SHEET
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; _draw_ground: the tiles of the columns on screen: first = camera / 40, and 17 columns
; (16 fill the screen, the last fills the gap when the camera is part-way through a tile),
; never past the last column. A column is walked top to bottom by adding the map's width
; to a pointer; an empty tile (0) costs no GPU command. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_ground:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R6, [VAR_CAMERA]
    cfi   R6                        ; R6 = camera in whole pixels
    mov   R0, R6
    idiv  R0, TILE                  ; R0 = first column
    mov   R1, R0
    imul  R1, TILE
    isub  R1, R6                    ; R1 = screen x of that column (0 or a little less)
    mov   R2, 17                    ; R2 = columns still to draw
    mov   R3, [VAR_MAP]
    iadd  R3, R0                    ; R3 = address of row 0 of that column
.column:
    mov   R4, R0
    ige   R4, MAP_COLS
    jt    R4, .done                 ; never read past the right edge of the map
    mov   R4, R3                    ; R4 walks down the column
    mov   R5, 0                     ; R5 = screen y
.tile:
    mov   R6, [R4]                  ; the tile number is the region number
    jf    R6, .empty
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R5
    out   GPU_Command, GPUCommand_DrawRegion
.empty:
    iadd  R4, MAP_COLS              ; the next row: one map width further on
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, 360
    jt    R6, .tile
    iadd  R1, TILE
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret

; ---------------------------------------------------------------------------
; _tile_at: R0 = column, R1 = row (integers) -> R0 = the tile number, 0 for an empty
; cell and for anything outside the map. Preserves all but R0.
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R0
    ige   R2, MAP_COLS
    jt    R2, .none
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R1
    ige   R2, MAP_ROWS
    jt    R2, .none
    imul  R1, MAP_COLS              ; index = row * width + column
    iadd  R1, R0
    mov   R2, [VAR_MAP]
    iadd  R1, R2
    mov   R0, [R1]                  ; the ROM is readable: this is the lookup
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _solid_at: the tile at a WORLD position. R0 = x, R1 = y (floats) -> R0 = the tile
; number, 0 when empty or outside the map. The cell is (int)x / 40 and (int)y / 40: the
; conversion and the division both truncate toward zero, as in the C++ build.
; Preserves all but R0.
; ---------------------------------------------------------------------------
_solid_at:
    push  R1
    cfi   R0
    idiv  R0, TILE
    cfi   R1
    idiv  R1, TILE
    call  _tile_at
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _ground_top: R0 = column -> R0 = the y (float) of the top of the ground there: the
; first row from the top whose tile is grass (region 1) times 40, or 360.0 when the
; column has no grass. This is a scan down the column of the tile map. Preserves all but R0.
; ---------------------------------------------------------------------------
_ground_top:
    PUSHALL R1, R2
    mov   R2, R0                    ; R2 = column
    mov   R1, 0                     ; R1 = row
.row:
    mov   R0, R2
    call  _tile_at                  ; (R1 is preserved)
    ieq   R0, REG_GRASS
    jt    R0, .found
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, MAP_ROWS
    jt    R0, .row
    mov   R0, 360.0                 ; no grass in this column
    jmp   .finish
.found:
    mov   R0, R1
    imul  R0, TILE
    cif   R0
.finish:
    POPALL R1, R2
    ret

; ---------------------------------------------------------------------------
; _sees: is something centered at world x on the screen? R0 = x, R1 = half its width
; (floats) -> R0 = 1 or 0:  x + half > camera  and  x - half < camera + 640.
; Preserves all but R0.
; ---------------------------------------------------------------------------
_sees:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_CAMERA]
    mov   R3, R0
    fadd  R3, R1
    fgt   R3, R2
    fsub  R0, R1
    fadd  R2, 640.0
    flt   R0, R2
    and   R0, R3
    POPALL R1, R2, R3
    ret

; _to_screen: R0 = world x (float) -> R0 = screen x as an integer. Preserves all but R0.
_to_screen:
    push  R1
    mov   R1, [VAR_CAMERA]
    fsub  R0, R1
    cfi   R0
    pop   R1
    ret

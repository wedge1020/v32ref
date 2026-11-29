; video.asm: regions, the parallax background, the terrain and tile lookups
; ---------------------------------------------------------------------------
; _define_regions: define regions of the SELECTED texture from a table. R0 = the
; table: groups of five words (id, x, y, width, height), ended by an id of 0.
; The table says width and height, like an artist; the GPU wants the inclusive
; corner (x + width - 1). The hotspot is the top-left corner. Preserves all.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3
.next:
    mov   R1, [R0]                  ; id: 0 ends the table
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    out   GPU_RegionHotspotX, R2    ; hotspot = top-left corner (texture coordinates)
    out   GPU_RegionHotspotY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; max x = x + width - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; max y = y + height - 1
    out   GPU_RegionMaxY, R1
    iadd  R0, 5
    jmp   .next
.done:
    POPALL R0, R1, R2, R3
    ret

; _init: define every region of both textures. Preserves all registers.
_init:
    push  R0
    SELECT_TEXTURE TEX_SPRITES
    mov   R0, _sprite_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_TEXTURE TEX_SPRITES
    pop   R0
    ret

%ifdef SLICED_LAYERS
; ---------------------------------------------------------------------------
; _draw_layer (the -DSLICED_LAYERS version): the same, but paying only for the visible
; pixels. The layer is drawn as two pieces, and the region is redefined for each: columns
; o .. 639 at x = 0, then columns 0 .. o-1 at x = 640 - o. R0 = region, R1 = y,
; R2 = divisor. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R0, R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    idiv  R3, R2
    imod  R3, SCREEN_W              ; R3 = o, how far this layer has slid
    out   GPU_RegionMinX, R3        ; piece 1: columns o .. 639, at x = 0
    out   GPU_RegionHotspotX, R3    ; (the hotspot follows the left edge)
    DRAW  0, R1
    jf    R3, .restore              ; o = 0: piece 1 was the whole layer
    mov   R4, R3
    isub  R4, 1
    out   GPU_RegionMaxX, R4        ; piece 2: columns 0 .. o-1, at x = 640 - o
    mov   R0, 0
    out   GPU_RegionMinX, R0
    out   GPU_RegionHotspotX, R0
    mov   R4, SCREEN_W
    isub  R4, R3
    DRAW  R4, R1
.restore:
    mov   R0, 0                     ; put the whole region back for the next frame
    out   GPU_RegionMinX, R0
    out   GPU_RegionHotspotX, R0
    mov   R0, LAYER_MAX_X
    out   GPU_RegionMaxX, R0
    POPALL R0, R3, R4
    ret
%else
; ---------------------------------------------------------------------------
; _draw_layer: one parallax layer. R0 = region, R1 = y, R2 = divisor: the layer moves
; 1/divisor as fast as the camera. The region is as wide as the screen, so it is drawn
; twice, side by side, shifted left by (camera / divisor) mod 640. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    idiv  R3, R2
    imod  R3, SCREEN_W              ; R3 = how far this layer has slid
    mov   R4, R3
    NEG   R4                        ; the first copy at x = -offset ...
    DRAW  R4, R1
    iadd  R4, SCREEN_W              ; ... the second one screen to its right
    DRAW  R4, R1
    POPALL R3, R4
    ret
%endif

; _draw_background: far layer (stars) at 1/4 speed, near layer (mountains) at 1/2.
; Leaves the sprite texture selected. Preserves all registers.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_FAR
    mov   R1, 0
    mov   R2, 4
    call  _draw_layer
    mov   R0, REG_MID
    mov   R1, 240                   ; 120 pixels tall: it sits on the bottom edge
    mov   R2, 2
    call  _draw_layer
    SELECT_TEXTURE TEX_SPRITES
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; _draw_terrain: draw the part of the tile map the camera sees. 17 columns: 16
; fill the screen, and when the camera is part-way through a tile one more fills
; the gap on the right. A column is walked top to bottom by adding the map's
; width to a pointer. Culling in action: tiles outside the screen are never
; drawn, and an empty tile (0) costs no GPU command at all.
; Assemble with -DDRAW_ALL_TILES to draw the whole map every frame instead.
; Preserves all registers.
; ---------------------------------------------------------------------------
_draw_terrain:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    idiv  R0, TILE                  ; R0 = first visible column
    imod  R1, TILE
    NEG   R1                        ; R1 = screen x of that column (0 or a little less)
    mov   R2, VIEW_COLS
    iadd  R2, 1                     ; R2 = columns still to draw
%ifdef DRAW_ALL_TILES
    mov   R0, 0                     ; the experiment: every column of the map
    mov   R1, [VAR_CAMERA]
    NEG   R1
    mov   R2, TERRAIN_W
%endif
    mov   R3, _terrain
    iadd  R3, R0                    ; R3 = address of row 0 of that column
.column:
    mov   R4, R0
    ige   R4, TERRAIN_W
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
    iadd  R4, TERRAIN_W             ; the next row: one map width further on
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, TERRAIN_PIXELS_H
    jt    R6, .tile
    iadd  R1, TILE                  ; the next column
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret

; ---------------------------------------------------------------------------
; _solid: the tile at a WORLD position. R0 = x, R1 = y (pixels) -> R0 = the tile
; number, 0 when the cell is empty or outside the map. Preserves all but R0.
; ---------------------------------------------------------------------------
_solid:
    PUSHALL R1, R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none                 ; (negative positions first: division
    mov   R2, R1                    ;  truncates toward zero)
    ilt   R2, 0
    jt    R2, .none
    idiv  R0, TILE                  ; pixel -> column
    idiv  R1, TILE                  ; pixel -> row
    mov   R2, R0
    ige   R2, TERRAIN_W
    jt    R2, .none
    mov   R2, R1
    ige   R2, TERRAIN_H
    jt    R2, .none
    imul  R1, TERRAIN_W             ; index = row * width + column
    iadd  R1, R0
    mov   R2, _terrain
    iadd  R1, R2
    mov   R0, [R1]                  ; the ROM is readable: this is the lookup
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    POPALL R1, R2
    ret

; ---------------------------------------------------------------------------
; _box_solid: is any corner of a box over solid terrain? R0 = x, R1 = y (world,
; top-left), R2 = width, R3 = height -> R0 = 1 or 0. Preserves all but R0.
; (Four corners are enough while the box is not bigger than a tile.)
; ---------------------------------------------------------------------------
_box_solid:
    PUSHALL R1, R4, R5, R6, R7
    mov   R4, R0
    mov   R5, R1
    mov   R6, R2
    mov   R7, R3
    mov   R0, R4                    ; top-left
    mov   R1, R5
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; top-right
    iadd  R0, R6
    mov   R1, R5
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; bottom-left
    mov   R1, R5
    iadd  R1, R7
    call  _solid
    jt    R0, .hit
    mov   R0, R4                    ; bottom-right
    iadd  R0, R6
    mov   R1, R5
    iadd  R1, R7
    call  _solid
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R4, R5, R6, R7
    ret

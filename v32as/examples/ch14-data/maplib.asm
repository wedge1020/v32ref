; maplib.asm: routines for the tilemap examples. Include it AFTER your own code (the CPU
; starts at the first word of the program). It needs maplib.inc at the top of your file,
; and the names TEX_TILES (a %texture), MAP_W and MAP_H.
;
;   _define_tile_regions   define regions 0 .. 6 on TEX_TILES, one per 32 x 32 cell
;   _tile_at               R0 = column, R1 = row                 R0 = tile, or -1 off the map
;   _is_solid              R0 = column, R1 = row                 R0 = 1 if the player cannot enter
;   _box_blocked           R0 = x, R1 = y (pixels, sprite corner)  R0 = 1 if the box would overlap a solid tile
;   _walk                  move the player with the d-pad, one axis at a time
;   _update_camera         centre the camera on the player, clamped to the map
;   _draw_map              draw only the tiles that are on screen
;   _draw_player           draw the player sprite
;
; The map is read through V_MAP (the address of its first word), so the same code works
; on a map in ROM and on a copy in RAM.

; ---------------------------------------------------------------------------
; _define_tile_regions: region n = the 32 x 32 cell n of tiles.png (hotspot: top-left)
; inputs: none   outputs: none   clobbers: R0 (selects TEX_TILES)
; ---------------------------------------------------------------------------
_define_tile_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_TILES
    mov   R1, 0                     ; R1 = region number = cell number
_define_cell:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, TILE
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2
    iadd  R2, %eval(TILE - 1)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(TILE - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, 7
    jt    R2, _define_cell
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _tile_at: the tile at (column R0, row R1); -1 outside the map
; inputs: R0 = column, R1 = row   outputs: R0 = tile   clobbers: nothing else
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .outside              ; off the left edge
    mov   R2, R0
    ige   R2, MAP_W
    jt    R2, .outside              ; off the right edge
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .outside              ; above the map
    mov   R2, R1
    ige   R2, MAP_H
    jt    R2, .outside              ; below the map
    imul  R1, MAP_W                 ; index = row * MAP_W + column
    iadd  R0, R1
    mov   R2, [V_MAP]
    iadd  R2, R0                    ; address of that word, in ROM or in RAM
    mov   R0, [R2]
    jmp   .done
.outside:
    mov   R0, -1
.done:
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _is_solid: can the player not enter the tile at (column R0, row R1)? Outside the
; map counts as solid.
; inputs: R0 = column, R1 = row   outputs: R0 = 1 (solid) or 0   clobbers: nothing else
; ---------------------------------------------------------------------------
_is_solid:
    push  R1
    call  _tile_at
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .solid                ; -1: off the map
    mov   R1, _solid_table
    iadd  R1, R0
    mov   R0, [R1]                  ; the table says it, one word per tile number
    jmp   .done
.solid:
    mov   R0, 1
.done:
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _box_blocked: would the player's 24 x 24 collision box overlap a solid tile if the
; sprite's top-left corner were at pixel (R0, R1)? Tests the four corners of the box.
; Pixel -> tile is a division by TILE. IDIV truncates towards zero, so this is only
; right for coordinates that are not negative: the map's solid border guarantees it.
; inputs: R0 = x, R1 = y   outputs: R0 = 1 (blocked) or 0   clobbers: nothing else
; ---------------------------------------------------------------------------
%macro CORNER 2                     ; test the corner at (x + %1, y + %2)
    mov   R2, R4
    iadd  R2, %1
    idiv  R2, TILE                  ; tile column
    mov   R3, R5
    iadd  R3, %2
    idiv  R3, TILE                  ; tile row
    mov   R0, R2
    mov   R1, R3
    call  _is_solid
    jt    R0, .blocked
%endmacro

_box_blocked:
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    mov   R4, R0                    ; R4 = x
    mov   R5, R1                    ; R5 = y
    CORNER BOX_FIRST, BOX_FIRST
    CORNER BOX_LAST,  BOX_FIRST
    CORNER BOX_FIRST, BOX_LAST
    CORNER BOX_LAST,  BOX_LAST
    mov   R0, 0
.blocked:                           ; (R0 is already 1 when we jump here)
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _walk: move the player with the d-pad. X and Y are moved one after the other, and
; each move is only made if the new position is free: the player slides along walls.
; inputs: none   outputs: none   clobbers: R0, R1, R4-R7
; ---------------------------------------------------------------------------
_walk:
    SELECT_PAD 0
    in    R4, INP_GamepadLeft
    igt   R4, 0                     ; 1 while held
    in    R5, INP_GamepadRight
    igt   R5, 0
    isub  R5, R4                    ; -1, 0 or +1
    imul  R5, PLAYER_SPEED
    mov   R6, [V_PX]
    iadd  R6, R5                    ; R6 = where x would be
    mov   R0, R6
    mov   R1, [V_PY]
    call  _box_blocked
    jt    R0, .vertical
    mov   [V_PX], R6
.vertical:
    in    R4, INP_GamepadUp
    igt   R4, 0
    in    R5, INP_GamepadDown
    igt   R5, 0
    isub  R5, R4
    imul  R5, PLAYER_SPEED
    mov   R7, [V_PY]
    iadd  R7, R5                    ; R7 = where y would be
    mov   R0, [V_PX]
    mov   R1, R7
    call  _box_blocked
    jt    R0, .done
    mov   [V_PY], R7
.done:
    ret

; ---------------------------------------------------------------------------
; _update_camera: centre on the player, then keep the screen inside the map
; inputs: none   outputs: none   clobbers: R0
; ---------------------------------------------------------------------------
_update_camera:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)       ; the middle of the sprite
    isub  R0, %eval(SCREEN_W / 2)   ; ... goes to the middle of the screen
    imax  R0, 0                     ; clamp: 0 <= x <= CAM_MAX_X
    imin  R0, CAM_MAX_X
    mov   [V_CAM_X], R0
    mov   R0, [V_PY]
    iadd  R0, %eval(TILE / 2)
    isub  R0, %eval(SCREEN_H / 2)
    imax  R0, 0
    imin  R0, CAM_MAX_Y
    mov   [V_CAM_Y], R0
    ret

; ---------------------------------------------------------------------------
; _draw_map: draw the tiles that are on screen, and only those. The camera position
; splits into a whole number of tiles (the first visible column and row) and a rest
; (how far that column and row are cut off by the screen edge).
; inputs: none   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_draw_map:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    push  R6
    push  R7
    push  R8
    push  R9
    push  R10
    SELECT_TEXTURE TEX_TILES
    mov   R3, [V_CAM_X]
    mov   R5, R3
    imod  R5, TILE                  ; R5 = pixels of the first column that are off screen
    idiv  R3, TILE                  ; R3 = first visible column
    mov   R4, [V_CAM_Y]
    mov   R6, R4
    imod  R6, TILE                  ; R6 = pixels of the first row that are off screen
    idiv  R4, TILE                  ; R4 = first visible row
    mov   R10, MAP_W
    isub  R10, R3                   ; columns left in the map ...
    imin  R10, VIEW_COLS            ; ... or as many as fit on screen
    mov   R2, 0                     ; R2 = row on screen, 0 ..
_map_row:
    mov   R7, R4
    iadd  R7, R2                    ; R7 = row in the map
    mov   R0, R7
    ige   R0, MAP_H
    jt    R0, _map_done             ; the map ends before the screen does
    imul  R7, MAP_W
    iadd  R7, R3                    ; index of the row's first visible tile
    mov   R0, [V_MAP]
    iadd  R7, R0                    ; R7 = its address
    mov   R9, R2
    imul  R9, TILE
    isub  R9, R6                    ; R9 = screen y of this row
    mov   R8, 0
    isub  R8, R5                    ; R8 = screen x of the first tile (<= 0)
    mov   R1, R10                   ; R1 = tiles left in this row
_map_tile:
    mov   R0, [R7]
    jf    R0, _map_empty            ; 0: nothing to draw
    out   GPU_SelectedRegion, R0    ; the tile number is the region number
    DRAW  R8, R9
_map_empty:
    iadd  R7, 1                     ; next tile in the row ...
    iadd  R8, TILE                  ; ... one tile further right
    isub  R1, 1
    jt    R1, _map_tile
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, VIEW_ROWS
    jt    R0, _map_row
_map_done:
    pop   R10
    pop   R9
    pop   R8
    pop   R7
    pop   R6
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_player: the player sprite, at its world position minus the camera
; inputs: none   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_draw_player:
    push  R0
    push  R1
    push  R2
    SELECT_TEXTURE TEX_TILES
    SELECT_REGION PLAYER_TILE
    mov   R1, [V_PX]
    mov   R0, [V_CAM_X]
    isub  R1, R0
    mov   R2, [V_PY]
    mov   R0, [V_CAM_Y]
    isub  R2, R0
    DRAW  R1, R2
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; Which tile numbers block the player: one word per tile number, 0 .. 6
;   0 empty  1 wall  2 tree  3 path  4 flower  5 water  6 (the player: never in the map)
; ---------------------------------------------------------------------------
_solid_table:
    integer  0, 1, 1, 0, 0, 1, 0

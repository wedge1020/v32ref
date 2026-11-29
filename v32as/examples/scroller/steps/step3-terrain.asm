; step3-terrain.asm: a side-scrolling shooter for Vircon32, written with v32as
;   Step 3: terrain from a tile map (a binary datafile).
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Scroller"
%version 1.0
%texture TEX_SPRITES  "../assets/sprites.png"
%texture TEX_BACKDROP "../assets/backdrop.png"

; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. The tile map is a binary file
; (see make_assets.py): little-endian words, row-major, one per tile, no header.
; Its size is not in the file, so we say it here, beside the label.
; ---------------------------------------------------------------------------
    jmp   _main

%define TERRAIN_W       100         ; tiles per row
%define TERRAIN_H       9           ; rows
_terrain:
    datafile "../assets/level.bin"

; ---------------------------------------------------------------------------
; Regions: a region number belongs to a texture. The terrain tile numbers in
; level.bin ARE the region numbers 1..3 of the sprite texture.
; ---------------------------------------------------------------------------
%define REG_GRASS       1           ; 1..3: the terrain tiles (grass, dirt, rock)
%define REG_SHIP        4           ; 4..6: three animation frames
%define REG_DRONE       7           ; 7..8
%define REG_TANK        9           ; 9..10
%define REG_BULLET      11
%define REG_FAR         1           ; backdrop texture: the stars
%define REG_MID         2           ; backdrop texture: the mountains
%assign LAYER_MAX_X     SCREEN_W - 1    ; a layer region spans the texture's columns 0 .. 639

; ---------------------------------------------------------------------------
; The world. The tile map is 100 x 9 tiles of 40 x 40 pixels; the camera can
; go as far right as the last position where 17 columns still fit.
; ---------------------------------------------------------------------------
%define TILE            40
%define VIEW_COLS       16          ; 640 / 40 columns fill the screen
%assign TERRAIN_PIXELS_H TERRAIN_H * TILE
%assign LEVEL_LEN       (TERRAIN_W - VIEW_COLS - 1) * TILE     ; 3320

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). The first block
; lives as long as the game; the LEVEL block (from LEVEL_RAM to LEVEL_RAM_END)
; is everything that must start fresh with each level: _reset_level clears it
; in one go.
; ---------------------------------------------------------------------------
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; world x of the screen's left edge
%define VAR_SCROLL      0x11        ; camera speed, pixels per frame
%assign LEVEL_RAM_END   0x12
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM

%define PIXEL_BUDGET    2073600     ; 9 screens: GPU_RemainingPixels at the start of a frame

; ---------------------------------------------------------------------------
_main:
    call  _init
    call  _new_game                 ; (the final game starts at the title screen instead)
_frame:
    call  _play_update
    call  _play_draw
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _new_game: start a game
; ---------------------------------------------------------------------------
_new_game:
    call  _reset_level
    ret

; ---------------------------------------------------------------------------
; _reset_level: start the level from the beginning. All of the level's state
; is the RAM block LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a
; hardware memset: CR words of the value SR starting at DR); then the few values
; that are not 0 are put back. There is no heap to free and nothing to forget.
; ---------------------------------------------------------------------------
_reset_level:
    PUSHALL R0, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, 2
    mov   [VAR_SCROLL], R0
    POPALL R0, CR, SR, DR
    ret

; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]          ; advance the camera, but not past the end
    mov   R1, R0
    ige   R1, LEVEL_LEN
    jt    R1, .no_scroll
    mov   R1, [VAR_SCROLL]
    iadd  R0, R1
    mov   [VAR_CAMERA], R0
.no_scroll:
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _play_draw: one frame of drawing, back to front
; ---------------------------------------------------------------------------
_play_draw:
    call  _draw_background
    call  _draw_terrain
    call  _draw_debug
    ret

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
; _draw_debug: while L is held, print how much of this frame's budget has been used so
; far: CPU cycles (of 250000) and GPU pixels (of 2073600). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_debug:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_PAD 0
    HELD  R0, INP_GamepadButtonL
    jf    R0, .done
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, PIXEL_BUDGET
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 8
    mov   R1, 336
    mov   R2, _str_cycles
    call  _print_string
    mov   R2, R3
    call  _print_int
    mov   R0, 200
    mov   R2, _str_pixels
    call  _print_string
    mov   R2, R4
    call  _print_int
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; Region tables: groups of five words  id, x, y, width, height; an id of 0 ends a table.
; Adding a sprite is adding one line. Keep them in step with make_assets.py.
; ---------------------------------------------------------------------------
_sprite_regions:
    integer  1,   0,   0, 40, 40       ; grass-topped ground
    integer  2,  40,   0, 40, 40       ; dirt
    integer  3,  80,   0, 40, 40       ; rock (ceiling)
    integer  4,   0,  40, 40, 24       ; ship, 3 frames
    integer  5,  40,  40, 40, 24
    integer  6,  80,  40, 40, 24
    integer  7,   0,  64, 28, 28       ; drone, 2 frames
    integer  8,  28,  64, 28, 28
    integer  9,   0,  96, 40, 32       ; tank, 2 frames
    integer 10,  40,  96, 40, 32
    integer 11,  60,  64, 12,  4       ; bullet
    integer  0                         ; end of table

_backdrop_regions:
    integer  1,   0,   0, 640, 360     ; far layer: stars
    integer  2,   0, 360, 640, 120     ; near layer: mountains
    integer  0

_str_cycles:    string "CYC "
_str_pixels:    string "PIX "

; The shared routines come last: the CPU starts at the first word of the program.
%include "../../lib/text.asm"

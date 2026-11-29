; step2-parallax.asm: a side-scrolling shooter for Vircon32, written with v32as
;   Step 2: a camera and two parallax background layers.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Scroller"
%version 1.0
%texture TEX_SPRITES  "../assets/sprites.png"
%texture TEX_BACKDROP "../assets/backdrop.png"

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
; RAM map (word addresses; RAM is cleared to 0 at power-on). The first block
; lives as long as the game; the LEVEL block (from LEVEL_RAM to LEVEL_RAM_END)
; is everything that must start fresh with each level: _reset_level clears it
; in one go.
; ---------------------------------------------------------------------------
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; world x of the screen's left edge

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
    ret

; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]          ; the camera moves 2 pixels a frame
    iadd  R0, 2
    mov   [VAR_CAMERA], R0
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _play_draw: one frame of drawing, back to front
; ---------------------------------------------------------------------------
_play_draw:
    call  _draw_background
    SELECT_REGION REG_SHIP          ; a motionless ship, to show the scrolling
    DRAW  100, 150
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

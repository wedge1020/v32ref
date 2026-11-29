; step1-regions.asm: a side-scrolling shooter for Vircon32, written with v32as
;   Step 1: two textures, and the regions of both defined from a table.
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
_main:
    call  _init
_frame:
    CLEAR COLOR_BLACK
    call  _draw_scene
    wait                            ; one frame is over: start the next
    jmp   _frame

; _draw_scene: a few sprites standing still, to prove the regions are right
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_FAR
    DRAW  0, 0
    SELECT_REGION REG_MID
    DRAW  0, 240
    SELECT_TEXTURE TEX_SPRITES
    SELECT_REGION REG_SHIP
    DRAW  100, 150
    SELECT_REGION REG_DRONE
    DRAW  400, 120
    SELECT_REGION REG_TANK
    DRAW  480, 200
    SELECT_REGION REG_BULLET
    DRAW  200, 160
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

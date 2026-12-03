; scroller.asm: Starfall, a side-scrolling shooter for Vircon32, written with v32as
;   Step 1 of the tutorial: the program as it stands after that step.
;   The finished game and the rules it follows are in starfall.md.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"

; defs.inc: constants, the RAM map, the record layouts and a few macros of Starfall
; ---------------------------------------------------------------------------
; The numbers are the ones of starfall.md (the page every series of v32ref builds
; its scroller to); the comments say where a number comes from.
; ---------------------------------------------------------------------------
%include "../assets/layout.inc"        ; REG_* : the region numbers, generated with the pictures

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). First what lives as
; long as the program, then the LEVEL block, which is everything a level owns:
; _start_level clears it in one go. Pools are laid out by hand, after the scalars.
; ---------------------------------------------------------------------------
%define LEVEL_RAM       0x10        ; ---- the level block starts here

; SFX sound, volume: play a sound effect (a float volume, 1.0 = as recorded). Preserves all registers.
; (Until step 8 there is no sound: the macro of the same name assembles to nothing.)
%macro SFX 2
%endmacro

; game.asm: the main loop and the level flow
_main:
    call  _init
_frame:
    CLEAR COLOR_BLACK
    call  _draw_scene
    wait
    jmp   _frame

; _draw_scene: a few sprites standing still, to prove the regions are right
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_STARS
    DRAW  0, 0
    SELECT_REGION REG_MOUNTAINS
    DRAW  0, 220
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_SHIP0
    DRAW  100, 150
    SELECT_REGION REG_DRONE0
    DRAW  400, 120
    SELECT_REGION REG_TANK0
    DRAW  480, 200
    SELECT_REGION REG_SHOT
    DRAW  200, 160
    SELECT_REGION REG_ENEMYSHOT
    DRAW  300, 100
    SELECT_REGION REG_BOOM2
    DRAW  520, 80
    SELECT_REGION REG_LIFE
    DRAW  100, 40
    ret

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

; data.asm: the tables in ROM (regions, kinds, levels, strings)
; ---------------------------------------------------------------------------
; The region tables are generated with the pictures: groups of seven words
; id, x, y, width, height, hotspot x, hotspot y, ended by an id of 0.
; ---------------------------------------------------------------------------
%include "../assets/regions.inc"

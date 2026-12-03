; scroller.asm: Starfall, a side-scrolling shooter for Vircon32, written with v32as
;   Step 2 of the tutorial: the program as it stands after that step.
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
%define VAR_CAMERA      0x10        ; float: world x of the screen's left edge
%define VAR_SCROLL      0x11        ; float: camera speed
%assign LEVEL_RAM_END   VAR_SCROLL + 1
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM

; SFX sound, volume: play a sound effect (a float volume, 1.0 = as recorded). Preserves all registers.
; (Until step 8 there is no sound: the macro of the same name assembles to nothing.)
%macro SFX 2
%endmacro

; game.asm: the main loop and the level flow
_main:
    call  _init
    call  _play_enter               ; start the level: clear its RAM block, set its variables
_frame:
    call  _play_update
    call  _play_draw
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; The play state. Entering it starts the level VAR_LEVEL with the score and the lives
; in VAR_SCORE and VAR_LIVES: they live outside the level block, so they carry over.
; ---------------------------------------------------------------------------
; _play_enter: start the level. All of the level's state is the RAM block
; LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a hardware memset: CR words of
; the value SR starting at DR); then the few values that are not 0 are put back.
_play_enter:
    PUSHALL R0, R1, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, 1.5                   ; the camera moves 1.5 pixels a frame
    mov   [VAR_SCROLL], R0
    POPALL R0, R1, CR, SR, DR
    ret

; _play_update: one frame of the level (until step 9 there is nothing else)
_play_update:
    call  _world_update
    ret

; _world_update: the part of a frame that only runs when the game is not paused
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
.things:
    POPALL R0, R1
    ret

; _play_draw: back to front. The stars are opaque and cover the screen, so no clear is needed.
_play_draw:
    call  _draw_background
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

; data.asm: the tables in ROM (regions, kinds, levels, strings)
; ---------------------------------------------------------------------------
; The region tables are generated with the pictures: groups of seven words
; id, x, y, width, height, hotspot x, hotspot y, ended by an id of 0.
; ---------------------------------------------------------------------------
%include "../assets/regions.inc"

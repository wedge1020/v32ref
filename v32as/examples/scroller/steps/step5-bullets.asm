; step5-bullets.asm: a side-scrolling shooter for Vircon32, written with v32as
;   Step 5: bullets, in a fixed-size pool (a structure of arrays).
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
%define SHIP_SPEED      4
%define SHIP_W          36          ; hit box: a little smaller than the art
%define SHIP_H          16
%assign SHIP_MAX_X      SCREEN_W - 40
%assign SHIP_MAX_Y      SCREEN_H - 24
%define START_LIVES     3
%define INVULN_TIME     120         ; frames
%define FIRE_DELAY      8           ; frames between shots
%define BULLET_SPEED    12
%define BULLET_W        12
%define BULLET_H        4
%define MAX_BULLETS     8

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). The first block
; lives as long as the game; the LEVEL block (from LEVEL_RAM to LEVEL_RAM_END)
; is everything that must start fresh with each level: _reset_level clears it
; in one go.
; ---------------------------------------------------------------------------
%define VAR_LIVES       0x03
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; world x of the screen's left edge
%define VAR_SCROLL      0x11        ; camera speed, pixels per frame
%define VAR_TICK        0x14        ; frames since the level started
%define VAR_SHIP_X      0x15        ; the ship lives in SCREEN coordinates
%define VAR_SHIP_Y      0x16
%define VAR_INVULN      0x17        ; frames of invulnerability left
%define VAR_FIRE_CD     0x18        ; frames until the ship may fire again
; Bullet pool: a structure of arrays. Bullet i is  BUL_ON[i], BUL_X[i], BUL_Y[i].
%assign BUL_ON          0x20
%assign BUL_X           BUL_ON + MAX_BULLETS    ; world x
%assign BUL_Y           BUL_X + MAX_BULLETS     ; world y
%assign BUL_END         BUL_Y + MAX_BULLETS
%assign LEVEL_RAM_END   BUL_END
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
    push  R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    pop   R0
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
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
    POPALL R0, CR, SR, DR
    ret

; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_TICK]
    iadd  R0, 1
    mov   [VAR_TICK], R0
    mov   R0, [VAR_CAMERA]          ; advance the camera, but not past the end
    mov   R1, R0
    ige   R1, LEVEL_LEN
    jt    R1, .no_scroll
    mov   R1, [VAR_SCROLL]
    iadd  R0, R1
    mov   [VAR_CAMERA], R0
.no_scroll:
    call  _update_ship
    call  _update_bullets
    call  _collide_ship
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _play_draw: one frame of drawing, back to front
; ---------------------------------------------------------------------------
_play_draw:
    call  _draw_background
    call  _draw_terrain
    call  _draw_bullets
    call  _draw_ship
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

; ---------------------------------------------------------------------------
; _update_ship: read the d-pad, clamp to the screen, count down the invulnerability
; and the gun, fire. Preserves all registers.
; ---------------------------------------------------------------------------
_update_ship:
    PUSHALL R0, R1, R2
    SELECT_PAD 0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    HELD  R0, INP_GamepadLeft       ; HELD gives 0 or 1: times the speed, it is a step
    imul  R0, SHIP_SPEED
    isub  R1, R0
    HELD  R0, INP_GamepadRight
    imul  R0, SHIP_SPEED
    iadd  R1, R0
    HELD  R0, INP_GamepadUp
    imul  R0, SHIP_SPEED
    isub  R2, R0
    HELD  R0, INP_GamepadDown
    imul  R0, SHIP_SPEED
    iadd  R2, R0
    CLAMP R1, 0, SHIP_MAX_X         ; the usual clamp: imax then imin
    CLAMP R2, 0, SHIP_MAX_Y
    mov   [VAR_SHIP_X], R1
    mov   [VAR_SHIP_Y], R2

    mov   R0, [VAR_INVULN]
    jf    R0, .no_invuln
    isub  R0, 1
    mov   [VAR_INVULN], R0
.no_invuln:
    mov   R0, [VAR_FIRE_CD]
    jf    R0, .no_cooldown
    isub  R0, 1
    mov   [VAR_FIRE_CD], R0
.no_cooldown:
    jt    R0, .done                 ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .done
    call  _fire_bullet
    mov   R0, FIRE_DELAY
    mov   [VAR_FIRE_CD], R0
.done:
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; _collide_ship: the ship against the terrain and (from step 6) the enemies. The hit
; box is in WORLD coordinates: screen position + camera. It is smaller than the 40 x 24
; sprite (36 x 16, inset 2 and 4): a shooter that kills you on a corner pixel feels unfair.
; ---------------------------------------------------------------------------
_collide_ship:
    PUSHALL R0, R1, R2, R3
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SHIP_X]
    iadd  R0, R1
    iadd  R0, 2                     ; hit box x
    mov   R1, [VAR_SHIP_Y]
    iadd  R1, 4                     ; hit box y
    mov   R2, SHIP_W
    mov   R3, SHIP_H
    call  _box_solid
    jf    R0, .enemies
    call  _hurt_ship
.enemies:
    POPALL R0, R1, R2, R3
    ret

; _hurt_ship: lose a life, unless blinking; start again from the ship's start position
_hurt_ship:
    push  R0
    mov   R0, [VAR_INVULN]
    jt    R0, .done                 ; invulnerable: nothing happens
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    mov   R0, INVULN_TIME
    mov   [VAR_INVULN], R0
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
.done:
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_ship: the animated ship; blinks while invulnerable. Preserves all registers.
; Animation is "a different region every few frames": the three frames are regions
; 4, 5, 6, so frame = REG_SHIP + (tick / 4) mod 3.
; ---------------------------------------------------------------------------
_draw_ship:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_INVULN]
    idiv  R0, 4
    and   R0, 1
    mov   R1, [VAR_INVULN]
    jf    R1, .show                 ; not invulnerable: always visible
    jt    R0, .done                 ; blink: hidden on every other group of 4 frames
.show:
    mov   R0, [VAR_TICK]
    idiv  R0, 4
    imod  R0, 3
    iadd  R0, REG_SHIP
    out   GPU_SelectedRegion, R0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    DRAW  R1, R2
.done:
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; The bullet pool is a structure of arrays: BUL_ON, BUL_X and BUL_Y are three arrays
; of MAX_BULLETS words. A bullet is an INDEX i; its fields are [BUL_ON + i], [BUL_X + i]...
; which the CPU writes as  mov R2, [R1+BUL_X]  with R1 = i: the base is a constant.
; ---------------------------------------------------------------------------

; _fire_bullet: claim a free slot at the ship's nose. Does nothing when the pool is full.
; Preserves all registers.
_fire_bullet:
    PUSHALL R0, R1, R2
    mov   R1, 0                     ; R1 = slot index
.search:
    mov   R2, [R1+BUL_ON]
    jf    R2, .found                ; a free slot
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, MAX_BULLETS
    jt    R2, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R2, 1
    mov   [R1+BUL_ON], R2
    mov   R2, [VAR_CAMERA]          ; bullets live in WORLD coordinates
    mov   R0, [VAR_SHIP_X]
    iadd  R2, R0
    iadd  R2, 36                    ; the nose of the ship
    mov   [R1+BUL_X], R2
    mov   R2, [VAR_SHIP_Y]
    iadd  R2, 10
    mov   [R1+BUL_Y], R2
.done:
    POPALL R0, R1, R2
    ret

; _update_bullets: move every live bullet; free it at the right edge or on terrain.
; Preserves all registers.
_update_bullets:
    PUSHALL R0, R1, R2, R3
    mov   R3, 0                     ; R3 = slot index
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R2, [R3+BUL_X]
    iadd  R2, BULLET_SPEED
    mov   [R3+BUL_X], R2
    mov   R0, [VAR_CAMERA]
    isub  R0, R2
    NEG   R0                        ; screen x = world x - camera
    igt   R0, SCREEN_W
    jt    R0, .free                 ; past the right edge
    mov   R0, R2
    iadd  R0, BULLET_W
    mov   R1, [R3+BUL_Y]
    call  _solid
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+BUL_ON], R0           ; freeing a slot is clearing its flag
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; _draw_bullets: draw the live bullets. Preserves all registers.
_draw_bullets:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_BULLET
    mov   R3, 0
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R1, [R3+BUL_X]
    mov   R0, [VAR_CAMERA]
    isub  R1, R0                    ; world -> screen
    mov   R2, [R3+BUL_Y]
    DRAW  R1, R2
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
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

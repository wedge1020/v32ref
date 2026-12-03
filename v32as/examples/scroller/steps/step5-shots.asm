; scroller.asm: Starfall, a side-scrolling shooter for Vircon32, written with v32as
;   Step 5 of the tutorial: the program as it stands after that step.
;   The finished game and the rules it follows are in starfall.md.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"

; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. A tile map is a binary file (see
; make_assets.py): little-endian words, row-major, one per tile, no header. 0 is empty
; and 1, 2, 3 are the region numbers of the grass, dirt and rock tiles.
; ---------------------------------------------------------------------------
    jmp   _main

_terrain1:
    datafile "../assets/terrain1.bin"

; defs.inc: constants, the RAM map, the record layouts and a few macros of Starfall
; ---------------------------------------------------------------------------
; The numbers are the ones of starfall.md (the page every series of v32ref builds
; its scroller to); the comments say where a number comes from.
; ---------------------------------------------------------------------------
%include "../assets/layout.inc"        ; REG_* : the region numbers, generated with the pictures

%define TILE            40
%define MAP_COLS        100
%define MAP_ROWS        9
%define END_X           3360.0      ; the camera stops here: 100 columns * 40 - 640 (a float)

; Pool sizes (how many of each thing can exist at once)
%define MAX_SHOTS       24

; Timings, in frames
%define FIRE_DELAY      7
%define PROTECT_TIME    120
%define CLEAR_TIME      180
%define LOST_TIME       150

; States of the game, and phases of a level
%define PHASE_PLAYING   0
%define PHASE_CLEARED   1
%define PHASE_LOST      2

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). First what lives as
; long as the program, then the LEVEL block, which is everything a level owns:
; _start_level clears it in one go. Pools are laid out by hand, after the scalars.
; ---------------------------------------------------------------------------
%define VAR_LIVES       0x04
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; float: world x of the screen's left edge
%define VAR_SCROLL      0x11        ; float: camera speed
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; frames until the end of a cleared or lost level
%define VAR_MAP         0x15        ; address of the current tile map
%define VAR_SHIP_X      0x18        ; float, world coordinates
%define VAR_SHIP_Y      0x19        ; float
%define VAR_SHIP_ALIVE  0x1A
%define VAR_SHIP_CD     0x1B        ; frames until the gun is ready
%define VAR_SHIP_PROT   0x1C        ; frames of protection left
%define VAR_SHIP_ANIM   0x1D        ; flame frame counter
; Shots: a structure of arrays. Shot i is SHOT_ON[i], SHOT_X[i], SHOT_Y[i].
%assign SHOT_ON         0x20
%assign SHOT_X          SHOT_ON + MAX_SHOTS
%assign SHOT_Y          SHOT_X + MAX_SHOTS
%assign LEVEL_RAM_END   SHOT_Y + MAX_SHOTS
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
    mov   R0, _terrain1
    mov   [VAR_MAP], R0
    mov   R0, 1.5
    mov   [VAR_SCROLL], R0
    call  _ship_spawn_start
    POPALL R0, R1, CR, SR, DR
    ret

; _play_update: one frame of the level (until step 9 there is nothing else)
_play_update:
    call  _world_update
    ret

; _world_update: the part of a frame that only runs when the game is not paused
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_PLAYING
    jf    R0, .camera                 ; playing: no timer
    mov   R0, [VAR_TIMER]             ; cleared or lost: the timer counts down to 0
    jf    R0, .camera
    isub  R0, 1
    mov   [VAR_TIMER], R0
.camera:
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; the camera stops at the end of the map ...
    mov   R0, [VAR_PHASE]
    jt    R0, .things
    mov   R0, PHASE_CLEARED           ; ... the first time, that clears the level
    mov   [VAR_PHASE], R0
    mov   R0, CLEAR_TIME
    mov   [VAR_TIMER], R0
    SFX   SND_CLEAR, 0.7
.things:
    call  _ship_update
    call  _update_shots
    call  _collide
    POPALL R0, R1
    ret

; _play_draw: back to front. The stars are opaque and cover the screen, so no clear is needed.
_play_draw:
    call  _draw_background
    call  _draw_ground
    call  _draw_shots
    call  _ship_draw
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

; ship.asm: the player's ship
; ---------------------------------------------------------------------------
; The ship lives in WORLD coordinates, as floats: VAR_SHIP_X and VAR_SHIP_Y are the
; center of the sprite. It rides the camera: every frame it moves by the scroll speed
; plus the d-pad, and is then kept inside the screen.
; ---------------------------------------------------------------------------

; _ship_spawn: R0 = x, R1 = y (floats): the ship appears there, alive, with its gun
; ready and protected for 120 frames. Preserves all registers.
_ship_spawn:
    push  R2
    mov   [VAR_SHIP_X], R0
    mov   [VAR_SHIP_Y], R1
    mov   R2, 1
    mov   [VAR_SHIP_ALIVE], R2
    mov   R2, 0
    mov   [VAR_SHIP_CD], R2
    mov   R2, PROTECT_TIME
    mov   [VAR_SHIP_PROT], R2
    pop   R2
    ret

; _ship_spawn_start: the starting place, 100 pixels in from the camera, at height 180.
_ship_spawn_start:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    fadd  R0, 100.0
    mov   R1, 180.0
    call  _ship_spawn
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _ship_update: move, keep inside the screen, animate the flame, fire, count down the
; protection. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_update:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    HELD  R0, INP_GamepadRight      ; dx = right - left: -1, 0 or 1
    HELD  R1, INP_GamepadLeft
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0                   ; the ship's own speed: 3 pixels a frame
    mov   R1, [VAR_SCROLL]
    fadd  R1, R0                    ; scroll + dx * 3
    mov   R2, [VAR_SHIP_X]
    fadd  R2, R1
    HELD  R0, INP_GamepadDown       ; dy = down - up (y grows downwards)
    HELD  R1, INP_GamepadUp
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0
    mov   R3, [VAR_SHIP_Y]
    fadd  R3, R0
    mov   R4, [VAR_CAMERA]          ; keep it on the screen: x in [camera + 24, camera + 616]
    fadd  R4, 24.0
    fmax  R2, R4
    mov   R4, [VAR_CAMERA]
    fadd  R4, 640.0
    fsub  R4, 24.0
    fmin  R2, R4
    fmax  R3, 20.0                  ; and y in [20, 340]
    fmin  R3, 340.0
    mov   [VAR_SHIP_X], R2
    mov   [VAR_SHIP_Y], R3
    mov   R0, [VAR_SHIP_ANIM]       ; the flame: 3 frames of 4 ticks, looping
    iadd  R0, 1
    mov   R1, R0
    ige   R1, 12
    jf    R1, .anim_ok
    mov   R0, 0
.anim_ok:
    mov   [VAR_SHIP_ANIM], R0
    mov   R0, [VAR_SHIP_CD]
    jf    R0, .cooled
    isub  R0, 1
    mov   [VAR_SHIP_CD], R0
.cooled:
    jt    R0, .protect              ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .protect
    mov   R0, R2                    ; the shot leaves from the nose, 24 pixels ahead
    fadd  R0, 24.0
    mov   R1, R3
    call  _fire_shot                ; (when the pool is full there is no shot, but ...)
    mov   R0, FIRE_DELAY
    mov   [VAR_SHIP_CD], R0
    SFX   SND_SHOOT, 0.35           ; ... the sound and the cooldown happen anyway
.protect:
    mov   R0, [VAR_SHIP_PROT]
    jf    R0, .done
    isub  R0, 1
    mov   [VAR_SHIP_PROT], R0
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; _ship_draw: three flame frames of 4 ticks. While protected the ship is drawn only when
; (protection / 4) is even: it blinks. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_draw:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    idiv  R0, 4
    and   R0, 1
    jt    R0, .done                 ; an odd group of 4 frames: hidden (0 is always shown)
    mov   R0, [VAR_SHIP_ANIM]
    idiv  R0, 4
    iadd  R0, REG_SHIP0
    out   GPU_SelectedRegion, R0
    mov   R0, [VAR_SHIP_X]
    call  _to_screen
    mov   R1, [VAR_SHIP_Y]
    cfi   R1
    DRAW  R0, R1
.done:
    POPALL R0, R1, R2
    ret

; shots.asm: the player's shots (a structure of arrays), the enemy shots and the explosions
; ---------------------------------------------------------------------------
; The player's shots are a structure of arrays: SHOT_ON, SHOT_X and SHOT_Y are three arrays
; of MAX_SHOTS words. A shot is an INDEX i; its fields are [R1+SHOT_ON], [R1+SHOT_X]...: the
; array base is the constant offset and the register holds the index. X and Y are floats.
; ---------------------------------------------------------------------------

; _fire_shot: R0 = x, R1 = y (floats): claim a free slot. Does nothing when the pool is
; full. Preserves all registers.
_fire_shot:
    PUSHALL R2, R3
    mov   R2, 0                     ; R2 = slot index
.search:
    mov   R3, [R2+SHOT_ON]
    jf    R3, .found                ; a free slot
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, MAX_SHOTS
    jt    R3, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R3, 1
    mov   [R2+SHOT_ON], R3
    mov   [R2+SHOT_X], R0
    mov   [R2+SHOT_Y], R1
.done:
    POPALL R2, R3
    ret

; _update_shots: a shot moves 7 + the scroll speed (so it outruns the screen) and dies
; past the right edge (camera + 640 + 20) or when its center is in a solid tile.
; Preserves all registers.
_update_shots:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SCROLL]
    fadd  R3, 7.0                   ; 7 + scroll: how far a shot moves each frame
    mov   R4, [VAR_CAMERA]
    fadd  R4, 660.0                 ; the right edge plus 20 (exact in a float)
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    fadd  R0, R3
    mov   [R2+SHOT_X], R0
    mov   R1, R0
    fgt   R1, R4
    jt    R1, .free
    mov   R1, [R2+SHOT_Y]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R2+SHOT_ON], R0          ; freeing a slot is clearing its flag
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_shots: draw the live shots that are on the screen. Preserves all registers.
_draw_shots:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_SHOT
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    mov   R1, 10.0                  ; half its width (6) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    call  _to_screen
    mov   R1, [R2+SHOT_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; Enemy shots: an array of records of ES_SIZE words (ES_ON, ES_X, ES_Y, ES_VX, ES_VY).
; An enemy shot is the ADDRESS of its record and a field is [R5+ES_X].
; ---------------------------------------------------------------------------

; collide.asm: hit boxes, damage, and what happens to the ship
; ---------------------------------------------------------------------------
; Two boxes (a center and a half-size each) overlap when |dx| < half_w_a + half_w_b and
; |dy| < half_h_a + half_h_b. Half-sizes: ship 18 x 9, shot 6 x 2, enemy shot 4 x 4, and the
; kind descriptors for drones (13 x 12) and tanks (19 x 15).
; ---------------------------------------------------------------------------

; _collide: the collisions of a frame, in the order of starfall.md
_collide:
    PUSHALL R0, R10
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .shots
    call  _ship_in_terrain
    jf    R0, .shots
    call  _ship_hit
.shots:
.done:
    POPALL R0, R10
    ret

; _ship_in_terrain: is any of five points of the ship over a solid tile? (x+18, y), (x-18, y-8),
; (x-18, y+8), (x, y+11), (x, y-11) -> R0 = 1 or 0. Preserves all but R0.
_ship_in_terrain:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_SHIP_X]
    mov   R3, [VAR_SHIP_Y]
    mov   R0, R2
    fadd  R0, 18.0
    mov   R1, R3
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fsub  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fadd  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fadd  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fsub  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; _ship_hit: nothing happens if the ship is protected or gone. Otherwise: an explosion at
; the ship, the hurt sound, one life less. With none left the ship is gone and the level
; is lost (the end screen follows after 150 frames); otherwise the ship starts again
; 100 pixels in from the camera, protected. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_hit:
    PUSHALL R0, R1
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    jt    R0, .done
    SFX   SND_HURT, 0.8
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    igt   R0, 0
    jt    R0, .respawn
    mov   R0, 0
    mov   [VAR_SHIP_ALIVE], R0
    mov   R0, PHASE_LOST
    mov   [VAR_PHASE], R0
    mov   R0, LOST_TIME
    mov   [VAR_TIMER], R0
    jmp   .done
.respawn:
    call  _ship_spawn_start
.done:
    POPALL R0, R1
    ret

; data.asm: the tables in ROM (regions, kinds, levels, strings)
; ---------------------------------------------------------------------------
; The region tables are generated with the pictures: groups of seven words
; id, x, y, width, height, hotspot x, hotspot y, ended by an id of 0.
; ---------------------------------------------------------------------------
%include "../assets/regions.inc"

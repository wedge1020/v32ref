; scroller.asm: Starfall, a side-scrolling shooter for Vircon32, written with v32as
;   Step 8 of the tutorial: the program as it stands after that step.
;   The finished game and the rules it follows are in starfall.md.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"
%sound   SND_THEME    "../assets/theme.wav"
%sound   SND_SHOOT    "../assets/shoot.wav"
%sound   SND_BOOM     "../assets/boom.wav"
%sound   SND_HURT     "../assets/hurt.wav"
%sound   SND_CLEAR    "../assets/clear.wav"

; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. A tile map is a binary file (see
; make_assets.py): little-endian words, row-major, one per tile, no header. 0 is empty
; and 1, 2, 3 are the region numbers of the grass, dirt and rock tiles.
; ---------------------------------------------------------------------------
    jmp   _main

_terrain1:
    datafile "../assets/terrain1.bin"
_terrain2:
    datafile "../assets/terrain2.bin"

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
%define MAX_DRONES      12
%define MAX_TANKS       6
%define MAX_ESHOTS      12
%define MAX_BLASTS      12

; Timings, in frames
%define FIRE_DELAY      7
%define PROTECT_TIME    120
%define FLASH_TIME      4
%define BLAST_LIFE      20          ; 5 frames of 4 ticks
%define CLEAR_TIME      180
%define LOST_TIME       150
%define DRONE_TICKS     12          ; frames per animation frame
%define TANK_TICKS      10
%assign DRONE_ANIM_LEN  2 * DRONE_TICKS     ; 2 frames
%assign TANK_ANIM_LEN   2 * TANK_TICKS
%define FLASH_COLOR     0xFF6060FF  ; multiply colour of a hit enemy (0xAABBGGRR)

; Kinds (what a wave table says)
%define KIND_DRONE      0
%define KIND_TANK       1

; Kind descriptors, in ROM: what differs between a drone and a tank. Word offsets.
%define K_HALFW         0           ; float
%define K_HALFH         1           ; float
%define K_HP            2
%define K_POINTS        3
%define K_REGION        4           ; first of the two animation regions
%define K_TICKS         5           ; frames per animation frame
%define K_LEAVE         6           ; float: it dies this far left of the camera
%define K_POOL          7           ; the first record of the kind's pool ...
%define K_POOL_END      8           ; ... and the end of it

; Level descriptors, in ROM (generated into assets/levels.inc)
%define LV_NAME         0           ; address of the name string
%define LV_MAP          1           ; address of the tile map
%define LV_SCROLL       2           ; float: camera speed
%define LV_WAVES        3           ; address of the wave table
%define WAVE_SIZE       5           ; x, kind, count, y, gap

; Records. An enemy (drone or tank) is E_SIZE words and the fields are E_* offsets.
%define E_ON            0           ; 0 = free slot
%define E_X             1           ; floats: the center, in world pixels
%define E_Y             2
%define E_HP            3
%define E_FLASH         4           ; frames of red tint left
%define E_ANIM          5           ; frame counter of the animation
%define E_A             6           ; drone: the height it weaves around; tank: reload counter
%define E_B             7           ; drone: the phase of its sine
%define E_SIZE          8
%define ES_ON           0           ; an enemy shot: ES_X, ES_Y, and its velocity
%define ES_X            1
%define ES_Y            2
%define ES_VX           3
%define ES_VY           4
%define ES_SIZE         5
%define BL_ON           0           ; an explosion
%define BL_X            1
%define BL_Y            2
%define BL_AGE          3
%define BL_SIZE         4

; States of the game, and phases of a level
%define PHASE_PLAYING   0
%define PHASE_CLEARED   1
%define PHASE_LOST      2

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). First what lives as
; long as the program, then the LEVEL block, which is everything a level owns:
; _start_level clears it in one go. Pools are laid out by hand, after the scalars.
; ---------------------------------------------------------------------------
%define VAR_SCORE       0x03
%define VAR_LIVES       0x04
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; float: world x of the screen's left edge
%define VAR_SCROLL      0x11        ; float: camera speed
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; frames until the end of a cleared or lost level
%define VAR_MAP         0x15        ; address of the current tile map
%define VAR_LEVELPTR    0x16        ; address of the current level descriptor
%define VAR_WAVEPTR     0x17        ; address of the next wave that has not been launched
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
; The enemies: arrays of records. Tanks first, then drones (the order they are updated and drawn in).
%assign TANKS           SHOT_Y + MAX_SHOTS
%assign TANKS_END       TANKS + MAX_TANKS * E_SIZE
%assign DRONES          TANKS_END
%assign DRONES_END      DRONES + MAX_DRONES * E_SIZE
%assign ESHOTS          DRONES_END
%assign ESHOTS_END      ESHOTS + MAX_ESHOTS * ES_SIZE
%assign BLASTS          ESHOTS_END
%assign BLASTS_END      BLASTS + MAX_BLASTS * BL_SIZE
%assign LEVEL_RAM_END   BLASTS_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM

; SFX sound, volume: play a sound effect (a float volume, 1.0 = as recorded). Preserves all registers.
%macro SFX 2
    PUSHALL R0, R1
    mov   R0, %1
    mov   R1, %2
    call  _play_sfx
    POPALL R0, R1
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
    mov   R1, _level1               ; (the finished game picks the level from _levels)
    mov   [VAR_LEVELPTR], R1
    mov   R0, [R1+LV_MAP]
    mov   [VAR_MAP], R0
    mov   R0, [R1+LV_SCROLL]
    mov   [VAR_SCROLL], R0
    mov   R0, [R1+LV_WAVES]
    mov   [VAR_WAVEPTR], R0
    call  _ship_spawn_start
    call  _music_start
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
    call  _spawn_waves
    call  _ship_update
    call  _update_tanks
    call  _update_drones
    call  _update_shots
    call  _update_eshots
    call  _update_blasts
    call  _collide
    POPALL R0, R1
    ret

; _play_draw: back to front. The stars are opaque and cover the screen, so no clear is needed.
_play_draw:
    call  _draw_background
    call  _draw_ground
    call  _draw_enemies
    call  _draw_shots
    call  _draw_eshots
    call  _draw_blasts
    call  _ship_draw
    call  _draw_hud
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

; screens.asm: text helpers, the title screen and the end screen
; ---------------------------------------------------------------------------
; The BIOS font: texture -1 holds one 10 x 20 glyph per character code, and the region
; number IS the character. Text at scale n is drawn zoomed and every glyph is 10 * n wide.
; All the routines leave the BIOS texture selected: the caller selects its own again.
; ---------------------------------------------------------------------------

; _text_width: R2 = string, R3 = scale -> R0 = its width in pixels. Preserves all but R0.
_text_width:
    PUSHALL R1, R2
    mov   R0, 0
.count:
    mov   R1, [R2]
    jf    R1, .done
    iadd  R0, 1
    iadd  R2, 1
    jmp   .count
.done:
    imul  R0, R3
    imul  R0, CHAR_W
    POPALL R1, R2
    ret

; ---------------------------------------------------------------------------
; _draw_text: R0 = x, R1 = y (top-left), R2 = string, R3 = scale (a whole number),
; R4 = colour. Scale 1 uses the plain draw command, a larger one the zoomed command
; (a zoomed draw costs 15% more pixels). Preserves all registers.
; ---------------------------------------------------------------------------
_draw_text:
    PUSHALL R0, R2, R5, R6, R7
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_MultiplyColor, R4
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleX, R5     ; scale and colour are GPU state: put back below
    out   GPU_DrawingScaleY, R5
    mov   R7, GPUCommand_DrawRegion
    mov   R5, R3
    ieq   R5, 1
    jt    R5, .plain
    mov   R7, GPUCommand_DrawRegionZoomed
.plain:
    mov   R5, R3
    imul  R5, CHAR_W                ; R5 = how far each character advances
    out   GPU_DrawingPointY, R1
.char:
    mov   R6, [R2]
    jf    R6, .done
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R0
    out   GPU_Command, R7
    iadd  R0, R5
    iadd  R2, 1
    jmp   .char
.done:
    mov   R5, COLOR_WHITE
    out   GPU_MultiplyColor, R5
    mov   R5, 1.0
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    POPALL R0, R2, R5, R6, R7
    ret

; _draw_number: R0 = x, R1 = y, R2 = value, R3 = digits: the value in white at scale 1,
; padded with zeros on the left to that many digits. Preserves all registers.
_draw_number:
    PUSHALL R2, R3, R4, R5
    mov   R4, R3                    ; R4 = digits left to split off
.split:
    mov   R5, R2
    imod  R5, 10
    iadd  R5, '0'
    push  R5                        ; the last digit first: the stack reverses them
    idiv  R2, 10
    isub  R4, 1
    jt    R4, .split
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_DrawingPointY, R1
.draw:
    pop   R5
    out   GPU_SelectedRegion, R5
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, CHAR_W
    isub  R3, 1
    jt    R3, .draw
    POPALL R2, R3, R4, R5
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

; _fire_eshot: R0 = x, R1 = y, R2 = vx, R3 = vy (floats). Preserves all registers.
_fire_eshot:
    PUSHALL R4, R5
    mov   R4, ESHOTS
.search:
    mov   R5, [R4+ES_ON]
    jf    R5, .found
    iadd  R4, ES_SIZE
    mov   R5, R4
    ilt   R5, ESHOTS_END
    jt    R5, .search
    jmp   .done
.found:
    mov   R5, 1
    mov   [R4+ES_ON], R5
    mov   [R4+ES_X], R0
    mov   [R4+ES_Y], R1
    mov   [R4+ES_VX], R2
    mov   [R4+ES_VY], R3
.done:
    POPALL R4, R5
    ret

; _update_eshots: move by the velocity; die when off the screen (8 pixels of margin),
; above or below the world, or in a solid tile. Preserves all registers.
_update_eshots:
    PUSHALL R0, R1, R2, R3
    mov   R3, ESHOTS
.next:
    mov   R0, [R3+ES_ON]
    jf    R0, .skip
    mov   R0, [R3+ES_X]
    mov   R1, [R3+ES_VX]
    fadd  R0, R1
    mov   [R3+ES_X], R0
    mov   R1, [R3+ES_Y]
    mov   R2, [R3+ES_VY]
    fadd  R1, R2
    mov   [R3+ES_Y], R1
    mov   R1, 8.0
    call  _sees
    jf    R0, .free
    mov   R1, [R3+ES_Y]
    mov   R0, R1
    flt   R0, 0.0
    jt    R0, .free
    mov   R0, R1
    fgt   R0, 360.0
    jt    R0, .free
    mov   R0, [R3+ES_X]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+ES_ON], R0
.skip:
    iadd  R3, ES_SIZE
    mov   R0, R3
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

_draw_eshots:
    PUSHALL R0, R1, R2
    SELECT_REGION REG_ENEMYSHOT
    mov   R2, ESHOTS
.next:
    mov   R0, [R2+ES_ON]
    jf    R0, .skip
    mov   R0, [R2+ES_X]
    mov   R1, 8.0                   ; half its width (4) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+ES_X]
    call  _to_screen
    mov   R1, [R2+ES_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, ES_SIZE
    mov   R0, R2
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; Explosions: records of BL_SIZE words. BL_AGE counts frames; the frame shown is
; REG_BOOM0 + age / 4, and at age 20 the slot is freed.
; ---------------------------------------------------------------------------

; _explode: R0 = x, R1 = y (floats): a blast there, and the boom. Preserves all registers.
_explode:
    PUSHALL R2, R3
    mov   R2, BLASTS
.search:
    mov   R3, [R2+BL_ON]
    jf    R3, .found
    iadd  R2, BL_SIZE
    mov   R3, R2
    ilt   R3, BLASTS_END
    jt    R3, .search
    jmp   .sound                    ; no free slot: no picture, but the sound
.found:
    mov   R3, 1
    mov   [R2+BL_ON], R3
    mov   [R2+BL_X], R0
    mov   [R2+BL_Y], R1
    mov   R3, 0
    mov   [R2+BL_AGE], R3
.sound:
    SFX   SND_BOOM, 0.6
    POPALL R2, R3
    ret

_update_blasts:
    PUSHALL R0, R1
    mov   R1, BLASTS
.next:
    mov   R0, [R1+BL_ON]
    jf    R0, .skip
    mov   R0, [R1+BL_AGE]
    iadd  R0, 1
    mov   [R1+BL_AGE], R0
    ilt   R0, BLAST_LIFE
    jt    R0, .skip
    mov   R0, 0
    mov   [R1+BL_ON], R0
.skip:
    iadd  R1, BL_SIZE
    mov   R0, R1
    ilt   R0, BLASTS_END
    jt    R0, .next
    POPALL R0, R1
    ret

_draw_blasts:
    PUSHALL R0, R1, R2
    mov   R2, BLASTS
.next:
    mov   R0, [R2+BL_ON]
    jf    R0, .skip
    mov   R0, [R2+BL_X]
    mov   R1, 12.0                  ; the default half width (8) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+BL_AGE]
    idiv  R0, 4
    iadd  R0, REG_BOOM0
    out   GPU_SelectedRegion, R0
    mov   R0, [R2+BL_X]
    call  _to_screen
    mov   R1, [R2+BL_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, BL_SIZE
    mov   R0, R2
    ilt   R0, BLASTS_END
    jt    R0, .next
    POPALL R0, R1, R2
    ret

; enemies.asm: the waves, the tanks, the drones, and drawing them
; ---------------------------------------------------------------------------
; Drones and tanks share the record E_SIZE words long (defs.inc) and have a pool each:
; TANKS .. TANKS_END and DRONES .. DRONES_END. An enemy is the ADDRESS of its record,
; so a field is  mov R2, [R5+E_X]  with R5 the address. What differs between the two
; kinds that the common code needs (size, points, regions) is a descriptor in ROM
; (_kind_drone, _kind_tank in data.asm). Positions are floats.
; ---------------------------------------------------------------------------

; ---------------------------------------------------------------------------
; _spawn_waves: launch every wave that is due. A wave is  x, kind, count, y, gap  and the
; table is sorted by x, so only the next one is ever looked at (VAR_WAVEPTR points at it):
; it is due when camera + 640 + 60 >= x. An x of -1 ends the table. Several waves can
; launch in one frame. Preserves all registers.
; ---------------------------------------------------------------------------
_spawn_waves:
    PUSHALL R0, R1, R5
    mov   R5, [VAR_WAVEPTR]
.next:
    mov   R0, [R5]                  ; x
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                 ; the end marker
    cif   R0
    mov   R1, [VAR_CAMERA]
    fadd  R1, 640.0
    fadd  R1, 60.0                  ; 60 pixels beyond the right edge of the screen
    fge   R1, R0
    jf    R1, .done                 ; not yet: neither is anything after it
    call  _launch_wave
    iadd  R5, WAVE_SIZE
    jmp   .next
.done:
    mov   [VAR_WAVEPTR], R5
    POPALL R0, R1, R5
    ret

; _launch_wave: R5 = the wave. The first enemy is at x, the next ones `gap` pixels further
; right, all at height y; when the pool has no free slot the rest of the wave is skipped.
; Preserves all registers.
_launch_wave:
    PUSHALL R0, R1, R2, R3, R4, R6, R7
    mov   R6, DRONES
    mov   R7, DRONES_END
    mov   R4, [R5+1]                ; kind
    ieq   R4, KIND_TANK
    jf    R4, .pool
    mov   R6, TANKS
    mov   R7, TANKS_END
.pool:
    mov   R3, 0                     ; R3 = i, the enemy of the wave being launched
.enemy:
    mov   R0, R3
    mov   R1, [R5+2]
    ige   R0, R1                    ; count reached?
    jt    R0, .done
    call  _acquire
    jf    R0, .done                 ; no free slot: the rest of the wave is lost
    mov   R1, [R5+4]                ; x = wave x + i * gap  (integers, then a float)
    imul  R1, R3
    mov   R2, [R5]
    iadd  R1, R2
    cif   R1
    mov   R2, [R5+3]
    cif   R2                        ; y
    mov   R4, [R5+1]
    jt    R4, .tank
    call  _spawn_drone
    jmp   .launched
.tank:
    call  _spawn_tank
.launched:
    iadd  R3, 1
    jmp   .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R6, R7
    ret

; _acquire: R6 = first record of a pool, R7 = its end -> R0 = a free record, or 0.
; Preserves all but R0.
_acquire:
    push  R1
    mov   R0, R6
.search:
    mov   R1, [R0+E_ON]
    jf    R1, .found
    iadd  R0, E_SIZE
    mov   R1, R0
    ilt   R1, R7
    jt    R1, .search
    mov   R0, 0
.found:
    pop   R1
    ret

; _spawn_drone: R0 = a free record, R1 = x, R2 = y (floats). 2 hit points; it weaves
; around y, and the phase of its sine starts at x * 0.02 so that neighbours in a line
; are out of step. (The animation counter is not touched: a slot keeps counting.)
; Preserves all registers.
_spawn_drone:
    PUSHALL R3
    mov   R3, 1
    mov   [R0+E_ON], R3
    mov   [R0+E_X], R1
    mov   [R0+E_Y], R2
    mov   [R0+E_A], R2              ; the height it weaves around
    mov   R3, 2
    mov   [R0+E_HP], R3
    mov   R3, 0
    mov   [R0+E_FLASH], R3
    mov   R3, R1
    fmul  R3, 0.02
    mov   [R0+E_B], R3
    POPALL R3
    ret

; _spawn_tank: R0 = a free record, R1 = x (float). 5 hit points, and the gun reloads
; for 60 frames before its first shot. Preserves all registers.
_spawn_tank:
    PUSHALL R3
    mov   R3, 1
    mov   [R0+E_ON], R3
    mov   [R0+E_X], R1
    mov   [R0+E_Y], R2              ; (a tank's y from the wave is ignored: _update_tanks sets it)
    mov   R3, 5
    mov   [R0+E_HP], R3
    mov   R3, 0
    mov   [R0+E_FLASH], R3
    mov   R3, 60
    mov   [R0+E_A], R3              ; the reload counter
    POPALL R3
    ret

; ---------------------------------------------------------------------------
; _update_drones: tint counts down, the sine phase grows by 0.07 BEFORE it is used,
;   x -= 1.2,   y = base + 32 * sin(phase)
; and it dies silently 40 pixels left of the camera. Preserves all registers.
; ---------------------------------------------------------------------------
_update_drones:
    PUSHALL R0, R1, R2, R5
    mov   R5, DRONES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_B]              ; phase += 0.07
    fadd  R0, 0.07
    mov   [R5+E_B], R0
    sin   R0                        ; the CPU's SIN: one instruction, radians
    fmul  R0, 32.0                  ; 32 pixels of amplitude
    mov   R1, [R5+E_A]
    fadd  R1, R0
    mov   [R5+E_Y], R1
    mov   R0, [R5+E_X]
    fadd  R0, -1.2
    mov   [R5+E_X], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 12 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, DRONE_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R1, [VAR_CAMERA]
    fsub  R1, 40.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, DRONES_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret

; ---------------------------------------------------------------------------
; _update_tanks: x -= 0.4, and its y comes from the MAP every frame: it stands on the
; ground and follows it. Then the gun: the reload counts down to 0 and, when the ship is
; alive, more than 100 pixels ahead of the tank and the tank is on the screen, it fires
; (_tank_fire) and reloads for 100 frames. Dies silently 60 pixels left of the camera.
; Preserves all registers.
; ---------------------------------------------------------------------------
_update_tanks:
    PUSHALL R0, R1, R2, R5
    mov   R5, TANKS
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_X]
    fadd  R0, -0.4
    mov   [R5+E_X], R0
    mov   R1, R0                    ; the column under it: (int)x / 40
    cfi   R1
    idiv  R1, TILE
    mov   R0, R1
    call  _ground_top               ; a scan down that column of the tile map
    fsub  R0, 15.0                  ; its half height: it stands ON the ground
    mov   [R5+E_Y], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 10 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, TANK_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R0, [R5+E_A]              ; the reload counter
    jf    R0, .reloaded
    isub  R0, 1
    mov   [R5+E_A], R0
.reloaded:
    jt    R0, .leave
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, [VAR_SHIP_X]
    fsub  R0, R1
    fgt   R0, 100.0                 ; more than 100 pixels ahead of it
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, 0.0
    call  _sees                     ; and on the screen
    jf    R0, .leave
    call  _tank_fire
    mov   R0, 100
    mov   [R5+E_A], R0
.leave:
    mov   R0, [R5+E_X]
    mov   R1, [VAR_CAMERA]
    fsub  R1, 60.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, TANKS_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret

; ---------------------------------------------------------------------------
; _tank_fire: R5 = the tank. Aim at the ship: the vector from the tank to the ship is
; (dx, dy); divided by its length (a square root, taken as a power of 0.5 because the
; CPU has POW and no SQRT) it has length 1, and times 2.5 it is the shot's speed in
; pixels per frame. The shot appears 14 pixels above the tank's center. Preserves all registers.
; ---------------------------------------------------------------------------
_tank_fire:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [VAR_SHIP_X]
    mov   R3, [R5+E_X]
    fsub  R2, R3                    ; R2 = dx
    mov   R3, [VAR_SHIP_Y]
    mov   R4, [R5+E_Y]
    fsub  R3, R4                    ; R3 = dy
    mov   R0, R2
    fmul  R0, R2
    mov   R1, R3
    fmul  R1, R3
    fadd  R0, R1                    ; dx*dx + dy*dy
    mov   R1, 0.5
    pow   R0, R1                    ; the length
    fdiv  R2, R0                    ; the unit vector ...
    fdiv  R3, R0
    fmul  R2, 2.5                   ; ... times the shot speed
    fmul  R3, 2.5
    mov   R0, [R5+E_X]
    mov   R1, R4
    fsub  R1, 14.0
    call  _fire_eshot
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; _draw_enemies: tanks first, then drones. Only the ones whose box (plus 4 pixels) touches
; the screen. A hit enemy is drawn with a red multiply colour for 4 frames.
; ---------------------------------------------------------------------------
_draw_enemies:
    PUSHALL R8, R9, R10
    mov   R8, TANKS
    mov   R9, TANKS_END
    mov   R10, _kind_tank
    call  _draw_pool
    mov   R8, DRONES
    mov   R9, DRONES_END
    mov   R10, _kind_drone
    call  _draw_pool
    POPALL R8, R9, R10
    ret

; _draw_pool: R8 = first record, R9 = end, R10 = the kind descriptor. Preserves all registers.
_draw_pool:
    PUSHALL R0, R1, R2, R3, R8
.next:
    mov   R0, [R8+E_ON]
    jf    R0, .skip
    mov   R0, [R8+E_X]
    mov   R1, [R10+K_HALFW]
    fadd  R1, 4.0
    call  _sees
    jf    R0, .skip
    mov   R0, [R8+E_ANIM]           ; frame = region + anim / ticks-per-frame
    mov   R1, [R10+K_TICKS]
    idiv  R0, R1
    mov   R1, [R10+K_REGION]
    iadd  R0, R1
    out   GPU_SelectedRegion, R0
    mov   R0, [R8+E_X]
    call  _to_screen
    mov   R2, R0                    ; (TINT uses R0 as a scratch register)
    mov   R1, [R8+E_Y]
    cfi   R1
    mov   R3, [R8+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; the multiply colour stays set until we reset it
.draw:
    DRAW  R2, R1
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R8, E_SIZE
    mov   R0, R8
    ilt   R0, R9
    jt    R0, .next
    POPALL R0, R1, R2, R3, R8
    ret

; collide.asm: hit boxes, damage, and what happens to the ship
; ---------------------------------------------------------------------------
; Two boxes (a center and a half-size each) overlap when |dx| < half_w_a + half_w_b and
; |dy| < half_h_a + half_h_b. Half-sizes: ship 18 x 9, shot 6 x 2, enemy shot 4 x 4, and the
; kind descriptors for drones (13 x 12) and tanks (19 x 15).
; ---------------------------------------------------------------------------

; _touches: box A: R0 = x, R1 = y, R2 = half width, R3 = half height; box B: R4, R5, R6, R7
; the same (all floats) -> R0 = 1 or 0. Preserves all but R0.
_touches:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    fsub  R0, R4
    fabs  R0
    fadd  R2, R6
    flt   R0, R2                    ; |dx| < half_w_a + half_w_b
    fsub  R1, R5
    fabs  R1
    fadd  R3, R7
    flt   R1, R3                    ; |dy| < half_h_a + half_h_b
    and   R0, R1                    ; comparisons give 0 or 1, so AND is "both"
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret

; _collide: the collisions of a frame, in the order of starfall.md
_collide:
    PUSHALL R0, R10
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .shots
    call  _ship_in_terrain
    jf    R0, .shots
    call  _ship_hit
.shots:
    mov   R10, _kind_drone          ; shots against drones, then against tanks
    call  _shots_vs_pool
    mov   R10, _kind_tank
    call  _shots_vs_pool
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R10, _kind_drone          ; the ship against drones, tanks and enemy shots (each one:
    call  _ship_vs_pool             ; the first thing it overlaps)
    mov   R10, _kind_tank
    call  _ship_vs_pool
    call  _ship_vs_eshots
.done:
    POPALL R0, R10
    ret

; ---------------------------------------------------------------------------
; _shots_vs_pool: every live shot against every live enemy of a kind's pool (R10 = the
; kind descriptor, which says where its pool is). A hit gives the enemy 1 damage and uses
; the shot up, and a shot hits at most one enemy: the first one found.
; Preserves all registers.
; ---------------------------------------------------------------------------
_shots_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    mov   R8, 0                     ; R8 = shot index
.shot:
    mov   R0, [R8+SHOT_ON]
    jf    R0, .next_shot
    mov   R9, [R10+K_POOL]          ; R9 = enemy record
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+SHOT_X]           ; box A: the shot
    mov   R1, [R8+SHOT_Y]
    mov   R2, 6.0
    mov   R3, 2.0
    mov   R4, [R9+E_X]              ; box B: the enemy
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next_enemy
    mov   R0, 0                     ; a hit: the shot is used up ...
    mov   [R8+SHOT_ON], R0
    mov   R0, R9                    ; ... and the enemy takes 1 damage
    mov   R1, 1
    call  _enemy_hit
    jmp   .next_shot                ; this shot is gone: do not test the rest
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.next_shot:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_SHOTS
    jt    R0, .shot
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    ret

; _enemy_hit: R0 = the enemy record, R1 = damage, R10 = its kind. Takes the hit points,
; starts the red flash and, at 0 or less, frees the record, explodes it and scores.
; Preserves all registers.
_enemy_hit:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [R0+E_HP]
    isub  R2, R1
    mov   [R0+E_HP], R2
    mov   R3, FLASH_TIME
    mov   [R0+E_FLASH], R3
    igt   R2, 0
    jt    R2, .done
    mov   R3, 0
    mov   [R0+E_ON], R3
    mov   R2, R0
    mov   R0, [R2+E_X]
    mov   R1, [R2+E_Y]
    call  _explode
    mov   R3, [R10+K_POINTS]
    mov   R4, [VAR_SCORE]
    iadd  R4, R3
    mov   [VAR_SCORE], R4
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; _ship_box: box A of the ship: R0 = x, R1 = y, R2 = 18.0, R3 = 9.0. Preserves all but R0 to R3.
_ship_box:
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    mov   R2, 18.0
    mov   R3, 9.0
    ret

; _ship_vs_pool: the ship against the enemies of a kind's pool (R10 = kind). The first one it
; overlaps takes 5 damage (so it dies) and the ship is hit; then the search ends.
; Preserves all registers.
_ship_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    mov   R9, [R10+K_POOL]
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next
    call  _ship_box
    mov   R4, [R9+E_X]
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next
    mov   R0, R9
    mov   R1, 5
    call  _enemy_hit
    call  _ship_hit
    jmp   .done
.next:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    ret

; _ship_vs_eshots: the same for the enemy shots (4 x 4): the shot is spent. Preserves all registers.
_ship_vs_eshots:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    mov   R9, ESHOTS
.shot:
    mov   R0, [R9+ES_ON]
    jf    R0, .next
    call  _ship_box
    mov   R4, [R9+ES_X]
    mov   R5, [R9+ES_Y]
    mov   R6, 4.0
    mov   R7, 4.0
    call  _touches
    jf    R0, .next
    mov   R0, 0
    mov   [R9+ES_ON], R0
    call  _ship_hit
    jmp   .done
.next:
    iadd  R9, ES_SIZE
    mov   R0, R9
    ilt   R0, ESHOTS_END
    jt    R0, .shot
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9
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
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    call  _explode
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

; sound.asm: the music channel and the sound effects
; ---------------------------------------------------------------------------
; Channel 0 plays the music (looping, volume 0.7); an effect takes the first stopped channel of
; 1..15 and is dropped when all are busy, so an effect can never cut the music off.
; ---------------------------------------------------------------------------

; _music_start: the theme from its beginning, looping. A channel's sound can only change
; while it is stopped, so stop first. Preserves all registers.
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_ChannelVolume, 0.7
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, SND_THEME
    out   SPU_SoundPlayWithLoop, 1                      ; copied to the channel when it starts
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret

_music_stop:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    ret

; Pause keeps the position; resume plays on from it (only if it IS paused: the play command
; on a playing channel would start it again).
_music_pause:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_PauseSelectedChannel
    ret

_music_resume:
    push  R0
    out   SPU_SelectedChannel, 0
    in    R0, SPU_ChannelState
    ieq   R0, SPUChannelState_Paused
    jf    R0, .done
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    pop   R0
    ret

; _play_sfx: R0 = sound number, R1 = volume (float, 1.0 = as recorded): play it once on
; the first stopped effect channel. Preserves all registers.
_play_sfx:
    PUSHALL R2, R3
    mov   R2, 1
.try:
    out   SPU_SelectedChannel, R2
    in    R3, SPU_ChannelState
    ieq   R3, SPUChannelState_Stopped
    jt    R3, .found
    iadd  R2, 1
    mov   R3, R2
    ile   R3, 15
    jt    R3, .try
    jmp   .done                                         ; every channel is busy: drop it
.found:
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, R1
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; an effect plays once
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    POPALL R2, R3
    ret

; hud.asm: score, lives, the level name (and an optional budget read-out)
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE" at (10, 6) and the score as six digits at (70, 6); one life icon
; (region REG_LIFE, centered) per life left, at x = 300 + 26 * i, y = 16; the level name
; right-aligned to end at x = 630. Text last: the BIOS font is another texture.
; Preserves all registers.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_LIFE
    mov   R3, [VAR_LIVES]
    mov   R1, 300                   ; x of the first icon
.life:
    mov   R0, R3
    ile   R0, 0                     ; none left to draw?
    jt    R0, .lives_done
    mov   R2, 16
    DRAW  R1, R2
    iadd  R1, 26
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 10
    mov   R1, 6
    mov   R2, _str_score
    mov   R3, 1
    mov   R4, COLOR_WHITE
    call  _draw_text
    mov   R0, 70
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    mov   R2, [VAR_LEVELPTR]
    mov   R2, [R2+LV_NAME]
    mov   R3, 1
    call  _text_width
    mov   R1, 630
    isub  R1, R0
    mov   R0, R1
    mov   R1, 6
    mov   R4, COLOR_WHITE
    call  _draw_text
%ifdef SHOW_STATS
    in    R3, TIM_CycleCounter      ; read both first: printing costs cycles and pixels too
    in    R4, GPU_RemainingPixels
    isub  R4, 2073600
    NEG   R4                        ; pixels spent = budget - remaining
    mov   R0, 10
    mov   R1, 30
    mov   R2, _str_cycles
    push  R3
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    pop   R3
    mov   R0, 80
    mov   R2, R3
    mov   R3, 6
    call  _draw_number
    mov   R0, 10
    mov   R1, 50
    mov   R2, _str_pixels
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    mov   R0, 80
    mov   R2, R4
    mov   R3, 7
    call  _draw_number
%endif
    POPALL R0, R1, R2, R3, R4
    ret

; data.asm: the tables in ROM (regions, kinds, levels, strings)
; ---------------------------------------------------------------------------
; The region tables are generated with the pictures: groups of seven words
; id, x, y, width, height, hotspot x, hotspot y, ended by an id of 0.
; ---------------------------------------------------------------------------
%include "../assets/regions.inc"

; ---------------------------------------------------------------------------
; Kind descriptors: half-size of the hit box (floats), hit points, score, first
; animation region, frames per animation frame, how far left of the camera it dies,
; and where its pool is in RAM.
; ---------------------------------------------------------------------------
_kind_drone:
    float   13.0, 12.0
    integer 2, 100, REG_DRONE0, DRONE_TICKS
    float   40.0
    integer DRONES, DRONES_END
_kind_tank:
    float   19.0, 15.0
    integer 5, 250, REG_TANK0, TANK_TICKS
    float   60.0
    integer TANKS, TANKS_END

; ---------------------------------------------------------------------------
; The levels: waves and descriptors, written by make_assets.py. WAVE is a macro
; that emits five words; the level descriptors point at them.
; ---------------------------------------------------------------------------
%macro WAVE 5
    integer %1, %2, %3, %4, %5
%endmacro
%macro WAVE_END 0
    integer -1, 0, 0, 0, 0
%endmacro
%include "../assets/levels.inc"

_str_score:     string "SCORE"
%ifdef SHOW_STATS
_str_cycles:    string "CYCLES"
_str_pixels:    string "PIXELS"
%endif

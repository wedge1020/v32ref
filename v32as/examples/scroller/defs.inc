; defs.inc: constants, the RAM map, the record layouts and a few macros of Starfall
; ---------------------------------------------------------------------------
; The numbers are the ones of starfall.md (the page every series of v32ref builds
; its scroller to); the comments say where a number comes from.
; ---------------------------------------------------------------------------
%include "assets/layout.inc"        ; REG_* : the region numbers, generated with the pictures

%define TILE            40
%define MAP_COLS        100
%define MAP_ROWS        9
%define END_X           3360.0      ; the camera stops here: 100 columns * 40 - 640 (a float)
%define NUM_LEVELS      2
%define START_LIVES     3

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
%define STATE_NONE      -1
%define STATE_TITLE     0
%define STATE_PLAY      1
%define STATE_END       2
%define STATE_SIZE      4           ; a row of the state table: enter, leave, update, draw
%define ST_ENTER        0
%define ST_LEAVE        1
%define ST_UPDATE       2
%define ST_DRAW         3
%define PHASE_PLAYING   0
%define PHASE_CLEARED   1
%define PHASE_LOST      2

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). First what lives as
; long as the program, then the LEVEL block, which is everything a level owns:
; _start_level clears it in one go. Pools are laid out by hand, after the scalars.
; ---------------------------------------------------------------------------
%define VAR_STATE       0x00        ; the current STATE_*
%define VAR_PENDING     0x01        ; the state to switch to at the start of the next frame, or STATE_NONE
%define VAR_FRAME       0x02        ; frames since the program started
%define VAR_SCORE       0x03
%define VAR_LIVES       0x04
%define VAR_LEVEL       0x05        ; the current level, from 0
%define VAR_WON         0x06        ; for the end screen: 1 = YOU WIN, 0 = GAME OVER
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; float: world x of the screen's left edge
%define VAR_SCROLL      0x11        ; float: camera speed
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; frames until the end of a cleared or lost level
%define VAR_PAUSED      0x14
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

; CENTER_TEXT y, string, scale, colour: draw a string centred on the screen
%macro CENTER_TEXT 4
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, %1
    mov   R2, %2
    mov   R3, %3
    mov   R4, %4
    call  _draw_text_centered
    POPALL R0, R1, R2, R3, R4
%endmacro

; SFX sound, volume: play a sound effect (a float volume, 1.0 = as recorded). Preserves all registers.
%macro SFX 2
    PUSHALL R0, R1
    mov   R0, %1
    mov   R1, %2
    call  _play_sfx
    POPALL R0, R1
%endmacro

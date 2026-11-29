; defs.inc: constants, the RAM map and a few macros of the scroller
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
%define MAX_ENEMIES     10
%define FLASH_COLOR     0xFF8080FF  ; multiply colour of a hit enemy (0xAABBGGRR)
%assign SPAWN_AHEAD     SCREEN_W + 40   ; enemies appear this far right of the camera
%assign LIFE_X0         SCREEN_W - 32   ; x of the first little ship in the HUD
%define NUM_LEVELS      2

; ---------------------------------------------------------------------------
; Enemy kinds. A kind is an index (what a level table says) and a descriptor
; in ROM (what an enemy points at): see _kinds in the data section.
; ---------------------------------------------------------------------------
%define KIND_DRONE      0
%define KIND_TANK       1
%define K_W             0           ; descriptor fields, word offsets
%define K_H             1
%define K_HP            2
%define K_PTS           3
%define K_REG           4           ; first of two animation regions
%define K_VX            5           ; x speed, 8.8 fixed point (-384 = -1.5 pixels/frame)
%define K_AMP           6           ; amplitude in pixels of the sine wave in y (0: none)

; An enemy is a record of E_SIZE words; E_* are word offsets inside it.
%define E_ON            0           ; 0 = free slot
%define E_X             1           ; world x, 8.8 fixed point
%define E_Y             2           ; world y, pixels
%define E_Y0            3           ; the height a drone weaves around
%define E_KIND          4           ; ADDRESS of the kind's descriptor
%define E_HP            5
%define E_AGE           6           ; frames since it appeared
%define E_FLASH         7           ; frames left of the red flash
%define E_SIZE          8

; ---------------------------------------------------------------------------
; RAM map (word addresses; RAM is cleared to 0 at power-on). The first block
; lives as long as the game; the LEVEL block (from LEVEL_RAM to LEVEL_RAM_END)
; is everything that must start fresh with each level: _reset_level clears it
; in one go.
; ---------------------------------------------------------------------------
%define VAR_STATE       0x00        ; STATE_TITLE or STATE_PLAY
%define VAR_LEVEL       0x01        ; current level, from 0
%define VAR_SCORE       0x02
%define VAR_LIVES       0x03
%define VAR_SFX_CHAN    0x04        ; which of the channels 1..15 plays the next effect
%define LEVEL_RAM       0x10        ; ---- the level block starts here
%define VAR_CAMERA      0x10        ; world x of the screen's left edge
%define VAR_SCROLL      0x11        ; camera speed, pixels per frame
%define VAR_PHASE       0x12        ; PHASE_PLAY, PHASE_CLEAR or PHASE_DEAD
%define VAR_PHASE_T     0x13        ; frames spent in the end phases
%define VAR_TICK        0x14        ; frames since the level started
%define VAR_SHIP_X      0x15        ; the ship lives in SCREEN coordinates
%define VAR_SHIP_Y      0x16
%define VAR_INVULN      0x17        ; frames of invulnerability left
%define VAR_FIRE_CD     0x18        ; frames until the ship may fire again
%define VAR_SPAWN_PTR   0x19        ; ADDRESS of the next unspawned entry of the level table
; Bullet pool: a structure of arrays. Bullet i is  BUL_ON[i], BUL_X[i], BUL_Y[i].
%assign BUL_ON          0x20
%assign BUL_X           BUL_ON + MAX_BULLETS    ; world x
%assign BUL_Y           BUL_X + MAX_BULLETS     ; world y
%assign BUL_END         BUL_Y + MAX_BULLETS
; Enemy pool: an array of records. Enemy i starts at ENEMIES + i * E_SIZE.
%assign ENEMIES         BUL_END
%assign ENEMIES_END     ENEMIES + MAX_ENEMIES * E_SIZE
%assign LEVEL_RAM_END   ENEMIES_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM

%define STATE_TITLE     0
%define STATE_PLAY      1
%define PHASE_PLAY      0
%define PHASE_CLEAR     1
%define PHASE_DEAD      2
%define END_PHASE_TIME  120         ; frames the end messages stay up

%define PIXEL_BUDGET    2073600     ; 9 screens: GPU_RemainingPixels at the start of a frame

; CENTER_TEXT y, label: print a string centred on the screen (uses the stack, no register)
%macro CENTER_TEXT 2
    PUSHALL R1, R2
    mov   R1, %1
    mov   R2, %2
    call  _print_centered
    POPALL R1, R2
%endmacro

; DRAW_ZOOMED x, y: draw the selected region at the current scale (registers only)
%macro DRAW_ZOOMED 2
    out   GPU_DrawingPointX, %1
    out   GPU_DrawingPointY, %2
    out   GPU_Command, GPUCommand_DrawRegionZoomed
%endmacro

; SFX sound: play a sound effect (the empty version keeps the earlier steps silent)
%macro SFX 1
    push  R0
    mov   R0, %1
    call  _play_sfx
    pop   R0
%endmacro

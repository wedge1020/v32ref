; maplib.inc: names and RAM variables for the tilemap examples (tilemap.asm, flowers.asm)
;
;   %define MAP_W ...  and  %define MAP_H ...      (first: the map's size, beside its datafile)
;   %include "maplib.inc"                          (at the top, after those two lines)
;   ... your code ...
;   %include "maplib.asm"                          (at the end: the routines)
;
; The tilemap format (see README.md): one 32-bit word per tile, row-major, 0 = empty,
; n > 0 = draw region n of the tile texture TEX_TILES.
%includeonce

%define TILE            32          ; tiles are 32 x 32 pixels (the region of tile n is cell n of tiles.png)
%define VIEW_COLS       21          ; tile columns that can show on screen: 20 whole ones + 1 cut by scrolling
%define VIEW_ROWS       12          ; ... and rows: 11 whole + 1 cut
%assign CAM_MAX_X       MAP_W * TILE - SCREEN_W     ; the camera's largest x (it must not show past the map)
%assign CAM_MAX_Y       MAP_H * TILE - SCREEN_H
%assign MAP_SIZE        MAP_W * MAP_H               ; words in the tilemap

%define TILE_FLOWER     4           ; tile numbers with a meaning for the game logic
%define PLAYER_TILE     6           ; cell 6 of tiles.png is the player (not a map tile)
%define PLAYER_SPEED    2           ; pixels a frame
%define BOX_FIRST       4           ; the collision box is the sprite's pixels 4 .. 27 in x and y
%define BOX_LAST        27

; RAM variables
%define V_MAP           0x00        ; address of the tilemap in use: a ROM label, or a RAM copy
%define V_PX            0x01        ; the player's position in the world: top-left of the sprite
%define V_PY            0x02
%define V_CAM_X         0x03        ; the camera: world position of the screen's top-left corner
%define V_CAM_Y         0x04
%define V_FLOWERS       0x05        ; flowers picked (flowers.asm)
%define V_CYCLES        0x06        ; cycles the last frame used (tilemap.asm)
%define MAP_RAM         0x100       ; a RAM copy of the map goes here (MAP_SIZE words)

; LOOKUP dst, table, index: dst = table[index]  (word entries, in ROM or RAM)
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; address of the table
    iadd  %1, %3                    ; ... of its index-th word
    mov   %1, [%1]                  ; ... and its contents
%endmacro

; PRINT_AT x, y, string: draw a string (a label) with its top-left corner at (x, y)
%macro PRINT_AT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    call  _print_string
%endmacro

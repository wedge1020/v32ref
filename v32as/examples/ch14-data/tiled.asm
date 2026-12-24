; tiled.asm: walk around a map drawn in Tiled, read by %tilemap
;
; assets/level.tmx has two layers of 24 x 14 tiles: "Ground" (paths and flowers, only drawn)
; and "Walls" (trees, stones, water: drawn, and they block the player). There is nothing to
; convert: the assembler reads the .tmx itself. D-pad: walk. Needs v32as 20261224-dev or later.
%include "../lib/hw.inc"
%title   "Ch14: a map from Tiled"
%version 1.0
%texture TEX_TILES "assets/tiles.png"

%define GRASS_COLOR 0xFF3C8C3C      ; what shows where both layers are empty
%define START_X     128             ; the player starts on tile (4, 4)
%define START_Y     128

    jmp   _main                     ; the maps are data: jump over them

%tilemap _ground "assets/level.tmx" "Ground"
%tilemap _walls  "assets/level.tmx" "Walls"

%define MAP_W       _walls_WIDTH    ; 24 and 14, from the map: known only from here on
%define MAP_H       _walls_HEIGHT
%include "maplib.inc"

_main:
    call  _define_tile_regions
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
_frame:
    mov   R0, _walls                ; collision looks the tiles up in this layer
    mov   [V_MAP], R0
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    mov   R0, _ground               ; draw the lower layer ...
    mov   [V_MAP], R0
    call  _draw_map
    mov   R0, _walls                ; ... and the upper one over it
    mov   [V_MAP], R0
    call  _draw_map
    call  _draw_player
    wait
    jmp   _frame

%include "maplib.asm"
%include "../lib/text.asm"

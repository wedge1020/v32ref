; tilemap.asm: walk around a tilemap that lives in ROM
;
; assets/map.bin is a tilemap (40 x 24 tiles, one 32-bit word per tile, see README.md),
; included with `datafile`. The map is far bigger than the screen, so the camera follows
; the player and only the tiles that are visible are drawn. D-pad: walk. The map is never
; changed, so it can stay in ROM. The number at the top is how many CPU cycles the frame
; had used when everything was drawn (a frame has 250,000).
%include "../lib/hw.inc"
%title   "Ch14: a tilemap in ROM"
%version 1.0
%texture TEX_TILES "assets/tiles.png"

%define GRASS_COLOR 0xFF3C8C3C      ; what shows where the map has tile 0 (nothing)
%define START_X     128             ; the player starts on tile (4, 4)
%define START_Y     128

%define MAP_W       40              ; the size of the tilemap file below:
%define MAP_H       24              ; keep these in step with make_assets.py
%include "maplib.inc"

_main:
    call  _define_tile_regions
    mov   R0, _map                  ; the map is read from ROM
    mov   [V_MAP], R0
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
_frame:
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    call  _draw_map
    call  _draw_player
    in    R0, TIM_CycleCounter      ; how much of the frame is gone?
    mov   [V_CYCLES], R0
    PRINT_AT 8, 4, _str_cycles
    mov   R2, [V_CYCLES]
    call  _print_int                ; R0 = x after the text
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
_map:
    datafile "assets/map.bin"       ; MAP_W * MAP_H words

_str_cycles:
    string   "CYCLES "

%include "maplib.asm"
%include "../lib/text.asm"

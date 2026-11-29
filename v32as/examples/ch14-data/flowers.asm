; flowers.asm: copy the tilemap from ROM to RAM, so the game can change it
;
; The same level and the same drawing code as tilemap.asm, but the map is first copied
; into RAM with MOVS and V_MAP points at the copy. Walking over a flower picks it:
; the tile in RAM becomes 0 (empty) and the counter goes up. START puts all the
; flowers back by copying the pristine map from ROM again.
%include "../lib/hw.inc"
%title   "Ch14: a tilemap copied to RAM"
%version 1.0
%texture TEX_TILES "assets/tiles.png"

%define GRASS_COLOR 0xFF3C8C3C
%define START_X     128             ; the player starts on tile (4, 4)
%define START_Y     128

%define MAP_W       40
%define MAP_H       24
%include "maplib.inc"

_main:
    call  _define_tile_regions
    mov   R0, MAP_RAM               ; from now on the map is read from RAM
    mov   [V_MAP], R0
    call  _reset_level
_frame:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _play
    call  _reset_level              ; START: a fresh copy of the level
_play:
    call  _walk
    call  _pick_up
    call  _update_camera
    CLEAR GRASS_COLOR
    call  _draw_map
    call  _draw_player
    PRINT_AT 8, 4, _str_flowers
    mov   R2, [V_FLOWERS]
    call  _print_int
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _reset_level: copy the level from ROM to RAM, put the player at the start
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_reset_level:
    push  CR
    push  SR
    push  DR
    mov   SR, _map                  ; MOVS copies CR words from [SR] to [DR] ...
    mov   DR, MAP_RAM
    mov   CR, MAP_SIZE              ; ... in one instruction (one cycle a word)
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
    mov   R0, 0
    mov   [V_FLOWERS], R0
    ret

; ---------------------------------------------------------------------------
; _pick_up: if the tile under the middle of the player is a flower, remove it
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_pick_up:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)
    idiv  R0, TILE                  ; column under the player's middle
    mov   R1, [V_PY]
    iadd  R1, %eval(TILE / 2)
    idiv  R1, TILE                  ; row
    imul  R1, MAP_W
    iadd  R1, R0                    ; index in the map
    mov   R2, MAP_RAM
    iadd  R2, R1                    ; address in the RAM copy: writable, unlike ROM
    mov   R0, [R2]
    ine   R0, TILE_FLOWER
    jt    R0, .done
    mov   R0, 0
    mov   [R2], R0                  ; the flower is gone
    mov   R0, [V_FLOWERS]
    iadd  R0, 1
    mov   [V_FLOWERS], R0
.done:
    ret

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
_map:                               ; the pristine level, in ROM
    datafile "assets/map.bin"

_str_flowers:
    string   "FLOWERS "

%include "maplib.asm"
%include "../lib/text.asm"

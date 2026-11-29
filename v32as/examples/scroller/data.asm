; data.asm: the tables in ROM (regions, enemy kinds, level tables, strings)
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

; ---------------------------------------------------------------------------
; Enemy kinds: one descriptor each, with the fields K_W .. K_AMP.
; ---------------------------------------------------------------------------
_kind_drone:
    integer 28, 28, 1, 100, REG_DRONE, -384, 40     ; 1 hit, 100 points, 1.5 px/frame left, weaves
_kind_tank:
    integer 40, 32, 3, 300, REG_TANK, -128, 0       ; 3 hits, 300 points, 0.5 px/frame left, straight
_kinds:
    pointer _kind_drone, _kind_tank                 ; indexed by KIND_DRONE, KIND_TANK

; ---------------------------------------------------------------------------
; Level tables, written by make_assets.py: SPAWN x, y, kind, sorted by x, then SPAWN_END.
; ---------------------------------------------------------------------------
%macro SPAWN 3
    integer %1, %2, %3
%endmacro
%macro SPAWN_END 0
    integer -1
%endmacro
%include "assets/levels.inc"
_levels:
    pointer _level1, _level2           ; indexed by the level number, from 0

_str_title:     string "S C R O L L E R"
_str_press:     string "PRESS START"
_str_level:     string "LEVEL "
_str_clear:     string "LEVEL CLEAR"
_str_over:      string "GAME OVER"
_str_score:     string "SCORE "
_str_cycles:    string "CYC "
_str_pixels:    string "PIX "

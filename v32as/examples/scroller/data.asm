; data.asm: the tables in ROM (regions, kinds, levels, strings)
; ---------------------------------------------------------------------------
; The region tables are generated with the pictures: groups of seven words
; id, x, y, width, height, hotspot x, hotspot y, ended by an id of 0.
; ---------------------------------------------------------------------------
%include "assets/regions.inc"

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
%include "assets/levels.inc"

; ---------------------------------------------------------------------------
; The state table: a row of four routine addresses per state
; ---------------------------------------------------------------------------
_states:
    pointer _title_enter, _nothing, _title_update, _title_draw
    pointer _play_enter,  _play_leave, _play_update, _play_draw
    pointer _end_enter,   _nothing, _end_update,  _end_draw

_str_title:     string "STARFALL"
_str_help:      string "D-PAD: FLY    A: FIRE    START: PAUSE"
_str_press:     string "PRESS START"
_str_win:       string "YOU WIN"
_str_over:      string "GAME OVER"
_str_score:     string "SCORE"
%ifdef SHOW_STATS
_str_cycles:    string "CYCLES"
_str_pixels:    string "PIXELS"
%endif

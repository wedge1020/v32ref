; dodge.asm: chapter 7 -- a complete game loop with states, a pool, timers and the RNG
;
;   Dodge the falling blocks with Left / Right.  Start starts, pauses and returns to the
;   title.  Y shows or hides a meter with last frame's CPU cycles.
;   The assembly version of v32lua's examples/ch06-game-loop/dodge.lua.
;   Build:  v32as --build-scripts -o obj/dodge.vbin dodge.asm && ./Make.sh
%include "../lib/hw.inc"
%include <v32as.inc>
%title   "Dodge (chapter 7)"
%version 1.0

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define PLAYER_W      32
%define PLAYER_H      16
%define PLAYER_Y      320
%define PLAYER_SPEED  5

; the states: the number is the position in the jump tables at the end of the file
%define STATE_TITLE   0
%define STATE_PLAY    1
%define STATE_OVER    2
%define STATE_PAUSE   3

; the pool of falling blocks: NBLOCKS records of BLOCK_SIZE words in RAM
%define NBLOCKS       12
%define BLOCK_SIZE    5
%define B_ACTIVE      0                 ; offsets inside a record
%define B_X           1
%define B_Y           2
%define B_W           3
%define B_SPEED       4
%define BLOCK_H       20

; ---------------------------------------------------------------------------
; RAM variables (one word each, the pool from 0x10 on)
; ---------------------------------------------------------------------------
%define STATE         0x00
%define FRAME         0x01              ; frames spent in the PLAY state
%define PLAYER_X      0x02
%define SCORE         0x03              ; whole seconds survived, set at game over
%define BEST          0x04
%define SPAWN_EVERY   0x05              ; frames between two new blocks, shrinks over time
%define SHOW_METER    0x06
%define CYCLES_USED   0x07              ; TIM_CycleCounter at the end of the previous frame
%define BLOCKS        0x10              ; NBLOCKS * BLOCK_SIZE words

_main:
    mov   R0, 0
    mov   [STATE], R0                   ; = STATE_TITLE
    mov   [BEST], R0
    mov   [SHOW_METER], R0
    mov   [CYCLES_USED], R0
    call  _clear_pool

; ---------------------------------------------------------------------------
; The frame: update the current state, draw it, measure, wait
; ---------------------------------------------------------------------------
_frame:
    ; the update routine of the current state: table[state], called through a register
    mov   R0, [STATE]
    mov   R1, _update_table
    iadd  R0, R1                        ; R0 = address of the table entry
    mov   R0, [R0]                      ; R0 = the routine's address
    call  R0
    ; the same for drawing
    CLEAR COLOR_DARKBLUE
    mov   R0, [STATE]
    mov   R1, _draw_table
    iadd  R0, R1
    mov   R0, [R0]
    call  R0
    ; the meter: Y toggles it, and it shows the cycles of the PREVIOUS frame
    PRESSED R0, INP_GamepadButtonY
    jf    R0, _no_toggle
    mov   R0, [SHOW_METER]
    xor   R0, 1
    mov   [SHOW_METER], R0
_no_toggle:
    mov   R0, [SHOW_METER]
    jf    R0, _no_meter
    mov   R0, 10
    mov   R1, 340
    mov   R2, _str_cyc
    call  _print_string
    mov   R2, [CYCLES_USED]
    call  _print_int
_no_meter:
    in    R0, TIM_CycleCounter          ; read as late as possible: this frame's cost so far
    mov   [CYCLES_USED], R0
    wait                                ; the rest of the frame is given back
    jmp   _frame

; ---------------------------------------------------------------------------
; State: TITLE
; ---------------------------------------------------------------------------
_update_title:
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_title_done
    call  _start_game
_update_title_done:
    ret

_draw_title:
    mov   R1, 120
    mov   R2, _str_title
    call  _print_centered
    mov   R1, 170
    mov   R2, _str_help
    call  _print_centered
    mov   R0, 250
    mov   R1, 220
    mov   R2, _str_best
    call  _print_string
    mov   R2, [BEST]
    call  _print_int
    ret

; ---------------------------------------------------------------------------
; _start_game: reset the world when ENTERING the play state, and seed the RNG
; ---------------------------------------------------------------------------
_start_game:
    push  R0
    mov   R0, 304
    mov   [PLAYER_X], R0
    mov   R0, 0
    mov   [FRAME], R0
    mov   [SCORE], R0
    mov   R0, 40
    mov   [SPAWN_EVERY], R0
    call  _clear_pool
    ; the RNG starts from the same value on every boot. TIM_FrameCounter at the moment the
    ; player presses Start depends on how long they looked at the title screen.
    in    R0, TIM_FrameCounter
    out   RNG_CurrentValue, R0
    mov   R0, STATE_PLAY
    mov   [STATE], R0
    pop   R0
    ret

; ---------------------------------------------------------------------------
; State: PLAY
; ---------------------------------------------------------------------------
_update_play:
    push  R0
    push  R1
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _up_move
    mov   R0, STATE_PAUSE
    mov   [STATE], R0
    jmp   _up_done
_up_move:
    ; movement is in pixels per frame: there is no delta time
    mov   R0, [PLAYER_X]
    HELD  R1, INP_GamepadLeft
    jf    R1, _up_not_left
    isub  R0, PLAYER_SPEED
_up_not_left:
    HELD  R1, INP_GamepadRight
    jf    R1, _up_not_right
    iadd  R0, PLAYER_SPEED
_up_not_right:
    CLAMP R0, 0, %eval(SCREEN_W - PLAYER_W)
    mov   [PLAYER_X], R0
    ; the play clock
    mov   R0, [FRAME]
    INC   R0
    mov   [FRAME], R0
    ; a timer by modulo: spawn a block every SPAWN_EVERY frames
    mov   R1, [SPAWN_EVERY]
    imod  R0, R1
    jt    R0, _up_no_spawn
    call  _spawn_block
    ; ramp up: every 300 frames (5 s) shorten the interval, down to 12
    mov   R0, [FRAME]
    imod  R0, 300
    jt    R0, _up_no_spawn
    mov   R0, [SPAWN_EVERY]
    isub  R0, 4
    imax  R0, 12
    mov   [SPAWN_EVERY], R0
_up_no_spawn:
    call  _move_blocks
_up_done:
    pop   R1
    pop   R0
    ret

; _spawn_block: activate the first free block of the pool at a random x, y above the screen
; inputs: none; clobbers: nothing; if the pool is full the spawn is simply skipped
_spawn_block:
    push  R0
    push  R1
    push  R2
    push  R3
    mov   R1, BLOCKS                    ; R1 = pointer to the record
    mov   R2, NBLOCKS                   ; R2 = records left
_sb_loop:
    mov   R0, [R1+B_ACTIVE]
    jt    R0, _sb_next                  ; in use: try the next one
    mov   R0, 1
    mov   [R1+B_ACTIVE], R0
    in    R0, RNG_CurrentValue          ; width 16..47
    imod  R0, 32
    iadd  R0, 16
    mov   [R1+B_W], R0
    mov   R3, SCREEN_W                  ; x = random in 0 .. SCREEN_W - width
    isub  R3, R0
    iadd  R3, 1
    in    R0, RNG_CurrentValue
    imod  R0, R3
    mov   [R1+B_X], R0
    mov   R0, -BLOCK_H
    mov   [R1+B_Y], R0
    in    R0, RNG_CurrentValue          ; speed 2..4, plus one every 20 seconds
    imod  R0, 3
    iadd  R0, 2
    mov   R3, [FRAME]
    idiv  R3, 1200
    iadd  R0, R3
    mov   [R1+B_SPEED], R0
    jmp   _sb_done
_sb_next:
    iadd  R1, BLOCK_SIZE
    isub  R2, 1
    jt    R2, _sb_loop
_sb_done:                               ; pool full: this spawn is skipped
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; _move_blocks: move every active block down; deactivate at the bottom; test the player
_move_blocks:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    mov   R1, BLOCKS
    mov   R2, NBLOCKS
_mb_loop:
    mov   R0, [R1+B_ACTIVE]
    jf    R0, _mb_next
    mov   R0, [R1+B_Y]
    mov   R3, [R1+B_SPEED]
    iadd  R0, R3
    mov   [R1+B_Y], R0
    mov   R3, R0
    igt   R3, SCREEN_H
    jf    R3, _mb_test
    mov   R0, 0
    mov   [R1+B_ACTIVE], R0             ; fell off the bottom
    jmp   _mb_next
_mb_test:
    ; overlap test (axis-aligned boxes): the block's bottom is below the player's top, its top
    ; is above the player's bottom, and the x ranges overlap
    mov   R3, R0
    iadd  R3, BLOCK_H
    ile   R3, PLAYER_Y
    jt    R3, _mb_next                  ; bottom <= player top
    ige   R0, %eval(PLAYER_Y + PLAYER_H)
    jt    R0, _mb_next                  ; top >= player bottom
    mov   R0, [R1+B_X]
    mov   R3, [R1+B_W]
    iadd  R3, R0                        ; R3 = block right edge
    mov   R4, [PLAYER_X]
    ile   R3, R4
    jt    R3, _mb_next                  ; right <= player left
    mov   R3, R4
    iadd  R3, PLAYER_W
    ige   R0, R3
    jt    R0, _mb_next                  ; left >= player right
    ; hit
    mov   R0, [FRAME]
    idiv  R0, 60                        ; whole seconds survived
    mov   [SCORE], R0
    mov   R3, [BEST]
    ile   R0, R3
    jt    R0, _mb_over
    mov   R0, [SCORE]
    mov   [BEST], R0
_mb_over:
    mov   R0, STATE_OVER
    mov   [STATE], R0
_mb_next:
    iadd  R1, BLOCK_SIZE
    isub  R2, 1
    jt    R2, _mb_loop
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; _draw_play: the pool and the player (also the backdrop of PAUSE and OVER)
_draw_play:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    push  R6
    mov   R5, BLOCKS                    ; R5 = record pointer, R6 = records left
    mov   R6, NBLOCKS                   ; (_fill_rect takes R0..R4 and keeps every register)
_dp_loop:
    mov   R0, [R5+B_ACTIVE]
    jf    R0, _dp_next
    mov   R0, [R5+B_X]
    mov   R1, [R5+B_Y]
    mov   R2, [R5+B_W]
    mov   R3, BLOCK_H
    mov   R4, 0xFF3C5AE6                ; orange (0xAABBGGRR)
    call  _fill_rect
_dp_next:
    iadd  R5, BLOCK_SIZE
    isub  R6, 1
    jt    R6, _dp_loop
    mov   R0, [PLAYER_X]
    mov   R1, PLAYER_Y
    mov   R2, PLAYER_W
    mov   R3, PLAYER_H
    mov   R4, 0xFF8CDC5A                ; green
    call  _fill_rect
    mov   R0, 10
    mov   R1, 10
    mov   R2, _str_time
    call  _print_string
    mov   R2, [FRAME]
    idiv  R2, 60
    call  _print_int
    pop   R6
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; State: OVER and PAUSE
; ---------------------------------------------------------------------------
_update_over:
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _uo_done
    mov   R0, STATE_TITLE
    mov   [STATE], R0
_uo_done:
    ret

_draw_over:
    call  _draw_play
    mov   R1, 140
    mov   R2, _str_over
    call  _print_centered
    mov   R0, 240
    mov   R1, 170
    mov   R2, _str_survived
    call  _print_string
    mov   R2, [SCORE]
    call  _print_int
    ret

_update_pause:
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _upa_done
    mov   R0, STATE_PLAY
    mov   [STATE], R0
_upa_done:
    ret

_draw_pause:
    call  _draw_play
    mov   R1, 160
    mov   R2, _str_paused
    call  _print_centered
    ret

; _clear_pool: mark every block of the pool as free
_clear_pool:
    push  R0
    push  R1
    push  R2
    mov   R0, 0
    mov   R1, BLOCKS
    mov   R2, NBLOCKS
_cp_loop:
    mov   [R1+B_ACTIVE], R0
    iadd  R1, BLOCK_SIZE
    isub  R2, 1
    jt    R2, _cp_loop
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; Data: the jump tables (indexed by the state number) and the strings
; ---------------------------------------------------------------------------
_update_table:
    pointer _update_title, _update_play, _update_over, _update_pause
_draw_table:
    pointer _draw_title, _draw_play, _draw_over, _draw_pause

_str_title:    string "D O D G E"
_str_help:     string "LEFT/RIGHT TO MOVE, START TO PLAY"
_str_best:     string "BEST "
_str_time:     string "TIME "
_str_over:     string "GAME OVER"
_str_survived: string "SURVIVED "
_str_paused:   string "PAUSED"
_str_cyc:      string "CYC "

%include "../lib/text.asm"
%include "../lib/draw.asm"

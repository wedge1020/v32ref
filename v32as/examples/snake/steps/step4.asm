; step4.asm: steering with a turn buffer (chapter 12, step 4)
%include "../../lib/hw.inc"
%title   "Snake step 4"
%version 1.0
%texture TEX_SHEET "../assets/snake.png"

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define CELL        20              ; a grid cell is 20 x 20 pixels
%define GRID_W      32              ; 32 columns ...
%define GRID_H      17              ; ... and 17 rows below a 20 pixel HUD strip
%define FIELD_Y     20              ; screen y of the top of the grid
%assign CAP         GRID_W * GRID_H ; most cells the snake could ever fill: 544

%define DIR_RIGHT   0               ; directions run clockwise from "right"
%define DIR_DOWN    1
%define DIR_LEFT    2
%define DIR_UP      3

%define TILE_BODY   0               ; the sprite sheet: region number = tile number
%define TILE_FOOD   1
%define TILE_HEAD   2               ; 2..5: right, down, left, up
%define TILE_DEAD   6
%define NUM_TILES   7

%define START_STEP  10              ; frames between moves (60 / 10 = 6 cells a second)

; ---------------------------------------------------------------------------
; RAM variables (one word each, addresses from 0)
; ---------------------------------------------------------------------------
%define V_HEAD      0x00            ; ring index of the head
%define V_TAIL      0x01            ; ring index of the tail
%define V_LEN       0x02            ; number of cells the snake covers
%define V_DIR       0x03            ; heading, DIR_*
%define V_STEP_TIMER 0x04           ; frames since the last move
%define V_TURN_N    0x05            ; number of buffered turns (0..2)
%define V_TURN_Q    0x06            ; the buffered turns (2 words)
%assign BODY_X      0x20            ; ring buffer: x of each body cell   (CAP words)
%assign BODY_Y      BODY_X + CAP    ; ring buffer: y of each body cell   (CAP words)

; LOOKUP dst, table, index: dst = table[index]  (word entries, in ROM or RAM)
; Registers can't be added to a label inside [ ], so the address is built first.
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; address of the table
    iadd  %1, %3                    ; ... of its index-th word
    mov   %1, [%1]                  ; ... and its contents
%endmacro

; CHECK_BUTTON port, dir: if the button was pressed this frame, queue a turn
%macro CHECK_BUTTON 2
    PRESSED R1, %1                  ; R1 = 1 only on the first frame it is down
    jf    R1, %%skip
    mov   R0, %2
    call  _try_turn
%%skip:
%endmacro

_main:
    call  _define_regions
    call  _new_game
_frame:
    call  _update
    call  _draw
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _new_game: a 3-cell snake in the middle of the field, heading right
; inputs: none   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    push  R1
    mov   R0, 0                     ; R0 = slot number, 0 (tail) to 2 (head)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R1, 8
    mov   [R0 + BODY_Y], R1         ; ... all on row 8
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    mov   R0, 0
    mov   [V_STEP_TIMER], R0
    mov   [V_TURN_N], R0            ; no turns queued
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _update: run once a frame; the snake only moves every START_STEP frames
; inputs: none   outputs: none   clobbers: R0-R3
; ---------------------------------------------------------------------------
_update:
    call  _read_input               ; every frame: a short tap must not be lost
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; comparisons overwrite their first operand,
    jt    R1, .store                ; so we compared a copy
    call  _move_snake
    mov   R0, 0                     ; start counting again
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _read_input: queue a turn for each d-pad direction pressed this frame
; inputs: none   outputs: none   clobbers: R0, R1
; ---------------------------------------------------------------------------
_read_input:
    SELECT_PAD 0
    CHECK_BUTTON INP_GamepadLeft,  DIR_LEFT
    CHECK_BUTTON INP_GamepadRight, DIR_RIGHT
    CHECK_BUTTON INP_GamepadUp,    DIR_UP
    CHECK_BUTTON INP_GamepadDown,  DIR_DOWN
    ret

; ---------------------------------------------------------------------------
; _try_turn: queue a turn to direction R0. It is checked against the direction
; the snake WILL be heading when it gets there (the last queued turn, or the
; current direction when the queue is empty): a repeat or a reversal is ignored.
; inputs: R0 = DIR_*   outputs: none   clobbers: nothing
; ---------------------------------------------------------------------------
_try_turn:
    push  R1
    push  R2
    push  R3
    mov   R1, [V_DIR]               ; R1 = the heading to compare with
    mov   R2, [V_TURN_N]            ; R2 = turns already queued
    jf    R2, .compare
    mov   R3, R2
    isub  R3, 1
    mov   R1, [R3 + V_TURN_Q]       ; ... or the newest queued turn
.compare:
    mov   R3, R0
    ieq   R3, R1                    ; the same direction again?
    jt    R3, .done
    mov   R3, R1
    iadd  R3, 2
    imod  R3, 4                     ; (d + 2) % 4 is the opposite direction
    ieq   R3, R0
    jt    R3, .done
    mov   R3, R2
    ilt   R3, 2                     ; room for one more?
    jf    R3, .done
    mov   [R2 + V_TURN_Q], R0       ; queue[n] = d
    iadd  R2, 1
    mov   [V_TURN_N], R2
.done:
    pop   R3
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _move_snake: one step of the game. Move the head one cell and the tail up
; behind it: the ring buffer slides and nothing is copied.
; inputs: none   outputs: none   clobbers: R0-R3
; ---------------------------------------------------------------------------
_move_snake:
    mov   R0, [V_TURN_N]            ; take one buffered turn, if there is one
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; it becomes the heading
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; the second turn moves up to the front
    isub  R0, 1
    mov   [V_TURN_N], R0
.heading:
    mov   R2, [V_HEAD]
    mov   R0, [R2 + BODY_X]         ; R0 = head x
    mov   R1, [R2 + BODY_Y]         ; R1 = head y
    mov   R2, [V_DIR]
    LOOKUP R3, _dx, R2
    iadd  R0, R3                    ; R0 = new head x
    LOOKUP R3, _dy, R2
    iadd  R1, R3                    ; R1 = new head y
    mov   R3, R0
    ilt   R3, 0                     ; off the left edge?
    jt    R3, .wall
    mov   R3, R0
    ige   R3, GRID_W                ; off the right edge?
    jt    R3, .wall
    mov   R3, R1
    ilt   R3, 0                     ; off the top?
    jt    R3, .wall
    mov   R3, R1
    ige   R3, GRID_H                ; off the bottom?
    jt    R3, .wall
    mov   R2, [V_TAIL]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_TAIL], R2              ; the tail moves up ...
    mov   R2, [V_HEAD]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_HEAD], R2              ; ... and the head takes the next slot
    mov   [R2 + BODY_X], R0
    mov   [R2 + BODY_Y], R1
    ret
.wall:
    call  _new_game                 ; for now a wall just restarts the game
    ret

; ---------------------------------------------------------------------------
; _draw: clear the screen, draw the field and the snake
; ---------------------------------------------------------------------------
_draw:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    CLEAR 0xFF281818
    mov   R0, 0
    mov   R1, %eval(FIELD_Y - 1)
    mov   R2, SCREEN_W
    mov   R3, 1
    mov   R4, 0xFF886644
    call  _fill_rect                ; a line between the HUD strip and the field
    call  _draw_snake
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_tile: draw tile R0 at grid cell (R1, R2)
; inputs: R0 = tile (region) number, R1 = x, R2 = y in cells   outputs: none
; clobbers: nothing (the sheet texture must be selected)
; ---------------------------------------------------------------------------
_draw_tile:
    push  R1
    push  R2
    imul  R1, CELL                  ; cell -> pixels
    imul  R2, CELL
    iadd  R2, FIELD_Y
    out   GPU_SelectedRegion, R0
    DRAW  R1, R2
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _draw_snake: walk the ring from the tail; the head gets its own picture
; inputs: none   outputs: none   clobbers: nothing (selects the sheet texture)
; ---------------------------------------------------------------------------
_draw_snake:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    SELECT_TEXTURE TEX_SHEET
    mov   R3, [V_TAIL]              ; R3 = ring index of the cell being drawn
    mov   R4, [V_LEN]
    isub  R4, 1                     ; R4 = body cells, not counting the head
    jf    R4, .head
.body:
    mov   R0, TILE_BODY
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    iadd  R3, 1                     ; next slot ...
    imod  R3, CAP                   ; ... and 543 + 1 wraps to 0
    isub  R4, 1
    jt    R4, .body
.head:
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; the head tile for this direction
    mov   R3, [V_HEAD]
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _define_regions: one GPU region per tile of the sheet; region i = tile i
; inputs: none   outputs: none   clobbers: R0 (selects the sheet texture)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R1, 0                     ; R1 = region (and tile) number
_define_next:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, CELL                  ; R2 = left edge of the tile
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2    ; hotspot = top-left corner (set after min)
    iadd  R2, %eval(CELL - 1)       ; R2 = right edge (inclusive)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(CELL - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES
    jt    R2, _define_next
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; Data: the step for each direction (right, down, left, up), in ROM
; ---------------------------------------------------------------------------
_dx:
    integer  1, 0, -1, 0
_dy:
    integer  0, 1, 0, -1

%include "../../lib/draw.asm"

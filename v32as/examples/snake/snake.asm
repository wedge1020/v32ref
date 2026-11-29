; snake.asm: Snake for Vircon32, written with v32as (chapter 12)
;
; D-pad steers, START begins. The best score is kept on the memory card.
%include "../lib/hw.inc"
%title   "Snake"
%version 1.0
%texture TEX_SHEET "assets/snake.png"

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

%define STATE_TITLE 0               ; the three states of the game
%define STATE_PLAY  1
%define STATE_OVER  2

%define START_STEP  10              ; frames between moves at the start (6 cells a second)
%define MIN_STEP    4               ; ... and at the fastest (15 cells a second)
%define FOODS_PER_SPEEDUP 4         ; every 4th piece of food is a frame faster
%define POINTS      10              ; score for one piece of food

%define CARD        0x30000000      ; the memory card appears here (if one is inserted)
%define SIG_WORDS   20              ; its first 20 words hold a game signature ...
%assign CARD_BEST   CARD + SIG_WORDS ; ... and our best score comes right after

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
%define V_FOOD_X    0x08            ; where the food is
%define V_FOOD_Y    0x09
%define V_STATE     0x0A            ; STATE_*
%define V_STEP_FRAMES 0x0B          ; frames between moves right now
%define V_EATEN     0x0C            ; food eaten in this game
%define V_SCORE     0x0D            ; score of this game
%define V_BEST      0x0E            ; best score so far
%define V_NEW_BEST  0x0F            ; 1 if this game beat the best score
%define V_WON       0x10            ; 1 if the game ended because the board is full
%assign BODY_X      0x20            ; ring buffer: x of each body cell   (CAP words)
%assign BODY_Y      BODY_X + CAP    ; ring buffer: y of each body cell   (CAP words)
%assign OCC         BODY_Y + CAP    ; occupancy: 1 where the snake is   (CAP words)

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

; CELL_OF dst, x, y: dst = y * GRID_W + x, the slot of the occupancy table for a cell
%macro CELL_OF 3
  %ifidn %1, %2
    %error "CELL_OF: the destination and x must be different registers"
  %endif
    mov   %1, %3
    imul  %1, GRID_W
    iadd  %1, %2
%endmacro

; PRINT_CENTERED y, string: draw a string (a label) centred on the screen
%macro PRINT_CENTERED 2
    mov   R1, %1
    mov   R2, %2
    call  _print_centered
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
    call  _define_regions           ; the game starts in STATE_TITLE: RAM is zero
    call  _load_best
_frame:
    call  _update
    call  _draw
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _new_game: start a game: a 3-cell snake in the middle of the field, heading
; right, the first piece of food, and STATE_PLAY
; inputs: none   outputs: none   clobbers: R0-R4 (R11-R13 are saved)
; ---------------------------------------------------------------------------
_new_game:
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: the value to store ...
    mov   DR, OCC                   ; ... where to start ...
    mov   CR, CAP                   ; ... and how many words: clear the whole table
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0                     ; R0 = slot number, 0 (tail) to 2 (head)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R2, 8
    mov   [R0 + BODY_Y], R2         ; ... all on row 8
    CELL_OF R3, R1, R2
    mov   R4, 1
    mov   [R3 + OCC], R4            ; the snake covers these cells
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   [V_STEP_TIMER], R0
    mov   [V_TURN_N], R0            ; no turns queued
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    mov   R0, 0
    mov   [V_WON], R0
    mov   [V_EATEN], R0
    mov   [V_SCORE], R0
    mov   [V_NEW_BEST], R0
    mov   R0, START_STEP
    mov   [V_STEP_FRAMES], R0
    call  _place_food
    mov   R0, STATE_PLAY
    mov   [V_STATE], R0
    ret

; ---------------------------------------------------------------------------
; _place_food: put food on a random cell the snake does not cover. Instead of
; guessing until we hit a free cell, count the free cells, pick the k-th one
; with a single random number, and walk the occupancy table to find it.
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_place_food:
    in    R0, RNG_CurrentValue      ; a number from 1 to 2^31 - 2
    mov   R1, CAP
    mov   R2, [V_LEN]
    isub  R1, R2                    ; R1 = free cells (the snake covers LEN)
    imod  R0, R1                    ; 0 .. free - 1
    iadd  R0, 1                     ; R0 = k, 1 .. free
    mov   R1, 0                     ; R1 = the cell being looked at
.walk:
    mov   R2, [R1 + OCC]
    jt    R2, .next                 ; covered by the snake: not counted
    isub  R0, 1
    jf    R0, .found                ; that was the k-th free cell
.next:
    iadd  R1, 1
    jmp   .walk                     ; ends: there are always k free cells to find
.found:
    mov   R2, R1
    imod  R2, GRID_W                ; x = cell % 32
    mov   [V_FOOD_X], R2
    idiv  R1, GRID_W                ; y = cell / 32
    mov   [V_FOOD_Y], R1
    ret

; ---------------------------------------------------------------------------
; _update: run once a frame: jump to the update routine of the current state
; inputs: none   outputs: none   clobbers: R0-R6 (whatever the routine clobbers)
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STATE]
    LOOKUP R1, _update_table, R0    ; R1 = the address of that state's routine
    jmp   R1                        ; a jump, not a call: its ret returns to our caller

; ---------------------------------------------------------------------------
; _update_title: START begins a game
; ---------------------------------------------------------------------------
_update_title:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    in    R0, TIM_FrameCounter      ; the player's reaction time is our entropy:
    out   RNG_CurrentValue, R0      ; seed the generator, so every game differs
    call  _new_game
.wait:
    ret

; ---------------------------------------------------------------------------
; _update_play: read the d-pad every frame, move the snake every V_STEP_FRAMES
; ---------------------------------------------------------------------------
_update_play:
    call  _read_input               ; every frame: a short tap must not be lost
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    mov   R2, [V_STEP_FRAMES]
    ilt   R1, R2                    ; comparisons overwrite their first operand,
    jt    R1, .store                ; so we compared a copy
    call  _move_snake
    mov   R0, 0                     ; start counting again
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _update_over: START goes back to the title
; ---------------------------------------------------------------------------
_update_over:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    mov   R0, STATE_TITLE
    mov   [V_STATE], R0
.wait:
    ret

; ---------------------------------------------------------------------------
; _game_over: the snake hit a wall or itself, or filled the board
; inputs: none   outputs: none   clobbers: R0, R1
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, [V_SCORE]
    mov   R1, [V_BEST]
    igt   R0, R1                    ; a new record?
    jf    R0, .over
    mov   R0, [V_SCORE]
    mov   [V_BEST], R0
    mov   R0, 1
    mov   [V_NEW_BEST], R0
    call  _save_best
.over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret

; ---------------------------------------------------------------------------
; _load_best: if a card is inserted and carries our signature, read the best
; score from it. A blank or foreign card, or no card, leaves V_BEST at 0.
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_load_best:
    in    R0, MEM_Connected
    jf    R0, .done                 ; no card: its memory page is not there to read
    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; compare 20 words: R0 = 0 when all are equal
    pop   DR
    pop   SR
    pop   CR
    jt    R0, .done                 ; different: not our card
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _save_best: write our signature and the best score to the card, if present
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_save_best:
    in    R0, MEM_Connected
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; copy the signature from ROM to the card
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0           ; the card's own copy of the best score
.done:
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
; _move_snake: one step of the game. Take a buffered turn; move the head one
; cell; then either grow (the head is on the food: the tail stays put) or
; move the tail up behind it.
; inputs: none   outputs: none   clobbers: R0-R6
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
    mov   R5, [V_HEAD]
    mov   R0, [R5 + BODY_X]         ; R0 = head x
    mov   R1, [R5 + BODY_Y]         ; R1 = head y
    mov   R5, [V_DIR]
    LOOKUP R6, _dx, R5
    iadd  R0, R6                    ; R0 = new head x
    LOOKUP R6, _dy, R5
    iadd  R1, R6                    ; R1 = new head y
    mov   R6, R0
    ilt   R6, 0                     ; off the left edge?
    jt    R6, .die
    mov   R6, R0
    ige   R6, GRID_W                ; off the right edge?
    jt    R6, .die
    mov   R6, R1
    ilt   R6, 0                     ; off the top?
    jt    R6, .die
    mov   R6, R1
    ige   R6, GRID_H                ; off the bottom?
    jt    R6, .die

    CELL_OF R2, R0, R1              ; R2 = the cell the head moves into
    mov   R3, [V_FOOD_X]
    ieq   R3, R0
    mov   R6, [V_FOOD_Y]
    ieq   R6, R1
    and   R3, R6                    ; R3 = 1 if that cell holds the food (we grow)
    mov   R5, [V_TAIL]
    mov   R4, [R5 + BODY_Y]
    imul  R4, GRID_W
    mov   R6, [R5 + BODY_X]
    iadd  R4, R6                    ; R4 = the cell the tail is on

    mov   R5, [R2 + OCC]
    jf    R5, .free                 ; empty cell: fine
    jt    R3, .die                  ; (food is never put on the snake, but be safe)
    mov   R5, R2
    ine   R5, R4                    ; the one occupied cell we may enter is the tail's:
    jt    R5, .die                  ; it is being vacated in this very step
.free:
    jt    R3, .head                 ; growing: the tail does not move
    mov   R5, 0
    mov   [R4 + OCC], R5            ; free the tail's cell BEFORE marking the head's
    mov   R5, [V_TAIL]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_TAIL], R5
.head:
    mov   R5, [V_HEAD]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_HEAD], R5
    mov   [R5 + BODY_X], R0
    mov   [R5 + BODY_Y], R1
    mov   R5, 1
    mov   [R2 + OCC], R5
    jf    R3, .done
    mov   R5, [V_LEN]               ; we ate: one cell longer
    iadd  R5, 1
    mov   [V_LEN], R5
    mov   R6, [V_SCORE]
    iadd  R6, POINTS
    mov   [V_SCORE], R6
    mov   R6, [V_EATEN]
    iadd  R6, 1
    mov   [V_EATEN], R6
    imod  R6, FOODS_PER_SPEEDUP     ; every 4th piece of food ...
    jt    R6, .speed_ok
    mov   R6, [V_STEP_FRAMES]
    mov   R4, R6
    igt   R4, MIN_STEP              ; ... if we are not at the limit yet ...
    jf    R4, .speed_ok
    isub  R6, 1                     ; ... makes the snake a frame faster
    mov   [V_STEP_FRAMES], R6
.speed_ok:
    ige   R5, CAP                   ; the board is full: nowhere to put food
    jt    R5, .full
    call  _place_food               ; (after the head is recorded, so the food can
.done:                              ;  never appear under it)
    ret
.full:
    mov   R0, 1
    mov   [V_WON], R0               ; the only way to win Snake
.die:
    call  _game_over
    ret

; ---------------------------------------------------------------------------
; _draw: clear the screen and draw what the current state shows
; ---------------------------------------------------------------------------
_draw:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    CLEAR 0xFF281818
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jt    R0, .title
    mov   R0, 0
    mov   R1, %eval(FIELD_Y - 1)
    mov   R2, SCREEN_W
    mov   R3, 1
    mov   R4, 0xFF886644
    call  _fill_rect                ; a line between the HUD strip and the field
    call  _draw_hud
    call  _draw_food
    call  _draw_snake
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jf    R0, .done
    mov   R0, [V_WON]               ; the game is over: say why
    jt    R0, .won
    PRINT_CENTERED 130, _str_over
    jmp   .record
.won:
    PRINT_CENTERED 130, _str_won
.record:
    mov   R0, [V_NEW_BEST]
    jf    R0, .press
    PRINT_CENTERED 160, _str_new_best
.press:
    PRINT_CENTERED 200, _str_press
    jmp   .done
.title:
    PRINT_CENTERED 110, _str_title
    PRINT_CENTERED 190, _str_press
    mov   R0, 275
    mov   R1, 250
    mov   R2, _str_best
    call  _print_string             ; R0 = x after the text ...
    mov   R2, [V_BEST]
    call  _print_int                ; ... which is where the number goes
.done:
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_hud: "SCORE n   BEST n" in the strip above the field. The text comes
; from ROM and the numbers are turned into digits as they are drawn.
; inputs: none   outputs: none   clobbers: R0-R2
; ---------------------------------------------------------------------------
_draw_hud:
    mov   R0, 8
    mov   R1, 0
    mov   R2, _str_score
    call  _print_string             ; returns R0 = x after the text
    mov   R2, [V_SCORE]
    call  _print_int
    mov   R2, _str_hud_best
    call  _print_string
    mov   R2, [V_BEST]
    call  _print_int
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
; _draw_food: draw the food
; inputs: none   outputs: none   clobbers: nothing (selects the sheet texture)
; ---------------------------------------------------------------------------
_draw_food:
    push  R0
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R0, TILE_FOOD
    mov   R1, [V_FOOD_X]
    mov   R2, [V_FOOD_Y]
    call  _draw_tile
    pop   R2
    pop   R1
    pop   R0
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
    mov   R1, [V_STATE]
    ieq   R1, STATE_OVER
    mov   R2, [V_WON]
    bnot  R2                        ; R2 = 1 if we did NOT win
    and   R1, R2
    jf    R1, .alive
    mov   R0, TILE_DEAD             ; dead: crossed-out eyes
.alive:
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

; The update routine of each state, indexed by STATE_*: a jump table
_update_table:
    pointer  _update_title, _update_play, _update_over

_str_title:
    string   "S N A K E"
_str_press:
    string   "PRESS START"
_str_over:
    string   "GAME OVER"
_str_won:
    string   "YOU FILLED THE BOARD!"
_str_new_best:
    string   "NEW BEST SCORE!"
_str_score:
    string   "SCORE "
_str_hud_best:
    string   "   BEST "
_str_best:
    string   "BEST "

; The card's signature: exactly SIG_WORDS words, text first, zeros after it.
; %strlen counts the characters at assembly time, so the padding is right
; whatever the text is.
%strlen SIG_TEXT_LEN "V32AS SNAKE"
_signature:
    string   "V32AS SNAKE"
  %rep SIG_WORDS - SIG_TEXT_LEN - 1  ; (the string's own 0 word is the last one counted)
    integer  0
  %endrep

%include "../lib/text.asm"
%include "../lib/draw.asm"

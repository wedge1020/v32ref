; pong.asm: Pong for Vircon32, written in v32as assembly.
;
; Gamepad 0 controls the left paddle, gamepad 1 the right one (or the computer does).
; Up/Down move; on the title screen Up/Down pick the mode and START begins a game.
; Build with:   v32as --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
; Add  -D SHOW_CYCLES  to draw the CPU cycles used by each frame in the bottom-left corner.
%include "../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0
%sound   SND_PADDLE "assets/paddle.wav"      ; the sound numbers 0, 1, 2 are in this order
%sound   SND_WALL   "assets/wall.wav"
%sound   SND_SCORE  "assets/score.wav"

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; dark blue (0xAABBGGRR: blue is 0x28)
%define COLOR_DASH      0xFF606060  ; the dashed centre line

%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels per frame
%define AI_SPEED        4           ; the computer is a little slower than you
%define AI_DEADZONE     8           ; the computer ignores errors this small (no jitter)
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2

%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; floats: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... and 175.0
%define BALL_OFF_LEFT   %eval(float(-BALL_SIZE))              ; -10.0: the ball is fully off the left edge
%define BALL_OFF_RIGHT  %eval(float(SCREEN_W))                 ; 640.0: fully off the right edge
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0

%define BALL_SPEED_START 5.0        ; pixels per frame (floats)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; added at every paddle hit
%define MAX_BOUNCE       0.9        ; radians: about 52 degrees off horizontal
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; where the ball's left edge sits after a hit: just outside the paddle's face (floats)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; the ball centre can be at most this far from the paddle centre and still touch it
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (an integer)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (a float)

%define WIN_SCORE       7
%define SERVE_DELAY     60          ; frames the ball waits in the middle
%define POINT_DELAY     60          ; frames to look at the score after a point

%define STATE_TITLE     0           ; these numbers index _update_table below: keep them in step
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; PLAY sound: play a sound effect on the next free channel. Preserves every register.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro

; ---------------------------------------------------------------------------
; RAM variables (one word each; the stack lives at the top of RAM, far away)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] top edge of each paddle, in pixels (index = player 0 or 1)
%define V_BALL_X        0x02        ; FLOAT: left edge of the ball, in pixels
%define V_BALL_Y        0x03        ; FLOAT: top edge of the ball
%define V_BALL_VX       0x04        ; FLOAT: velocity, in pixels per frame
%define V_BALL_VY       0x05        ; FLOAT
%define V_BALL_SPEED    0x06        ; FLOAT: the speed the ball was last launched or hit with
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; frames spent in the current state
%define V_WINNER        0x09        ; 1 or 2 once the game is over
%define V_SERVE_DIR     0x0A        ; +1: serve to the right, -1: to the left
%define V_SCORE         0x0B        ; [2] points of each player
%define V_PLAYERS       0x0D        ; 1 = against the computer, 2 = two humans
%define V_SFX_CHAN      0x0E        ; the SPU channel the next sound effect uses, minus 1 (0 .. 14)

; ---------------------------------------------------------------------------
; The program
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    call  _update
    call  _draw
    wait                            ; sleep until the next frame starts
    jmp   _frame

; _init: give every variable its starting value. Preserves every register.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    mov   R0, 1
    mov   [V_PLAYERS], R0           ; one player against the computer, until the menu says otherwise
    mov   R0, 0
    mov   [V_SFX_CHAN], R0
    call  _new_game                 ; scores, paddles, ball, serve direction ...
    mov   R0, STATE_TITLE           ; ... and then show the title instead of serving
    call  _set_state
    pop   R0
    ret

; _set_state: R0 = the new state. Restarts the state timer. Preserves every register.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret

; _sfx_play: R0 = sound number. Plays it once on the next of the channels 1..15, so
; effects can overlap. Preserves every register.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; channel 1 .. 15 (channel 0 is kept for music)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; a channel must be stopped to change its sound
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; play once
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; normal pitch
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0: the next sound takes the next channel
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret

; _update: one frame of game logic: count the frame, then run the current state's
; routine through a jump table. Preserves every register.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; address of the table
    iadd  R1, R0                    ; address of the entry for this state
    mov   R1, [R1]                  ; the entry: the address of a routine
    call  R1
    POPALL R0, R1
    ret

; one word per state, in the order of the STATE_ numbers
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over

; _new_game: scores to 0, paddles centred, a random serve direction, ball in the middle.
; Preserves every register.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; a positive pseudo-random number
    imod  R0, 2                     ; 0 or 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 or +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret

; _reset_ball: ball in the middle, not moving, speed back to the start value.
; Preserves every register.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball: velocity = serve direction * speed, and a random vertical part -3.0 .. +3.0.
; Preserves every register.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; an integer, -1 or +1
    cif   R0                        ; ... as a float
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret

; _award_point: R0 = the player who scored (0 or 1). Preserves every register.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = the new score
    PLAY  SND_SCORE
    mov   R2, R0                    ; R2 = scorer
    mov   R0, 1                     ; the loser receives the next serve: player 0 scored,
    jf    R2, _award_dir_set        ; so serve to the right (+1) ...
    mov   R0, -1                    ; ... otherwise to the left
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7: the game goes on
    jt    R1, _award_next
    iadd  R2, 1                     ; players are called 1 and 2 on the screen
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret

; ---- one update routine per state; each preserves every register ----

_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Up or Down picks the mode
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binary 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 only on the frame START goes down
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; the moment of the press is a fine random seed
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; the paddles move while the ball waits
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret

; _read_dir: R0 = gamepad number (0 or 1)  ->  R0 = -1 (Up), 0 or +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 while Up is held
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret

; _move_paddle: R0 = player (0 or 1), R1 = direction (-1, 0, +1), R2 = speed.
; Moves the paddle and keeps it on the screen. Preserves every register.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * speed
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = the paddle's y ([reg+number] = array element)
    iadd  R3, R4
    imax  R3, 0                     ; clamp: not above the top ...
    imin  R3, PADDLE_MAX_Y          ; ... and not below the bottom
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret

; _ai_dir: the computer's choice for the right paddle: R0 = -1, 0 or +1, like _read_dir.
; It follows the ball while the ball comes its way, otherwise it drifts back to the middle.
; Preserves every other register.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; target: the middle of the court (an integer) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... unless the ball is moving right, toward us
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; the ball's centre (a float) ...
    cfi   R1                        ; ... in whole pixels
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = the centre of our paddle
    isub  R1, R2                    ; R1 = how far the target is below it (negative: above)
    mov   R0, 0                     ; default: stay
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret

; _update_paddles: player 0 is always a human; player 1 is a human or the computer.
; Preserves every register.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; player 0 = gamepad 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; two players: player 1 = gamepad 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; the same -1 / 0 / +1 as _read_dir gives
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret

; _update_ball: move the ball, bounce it off the top and bottom edges and the paddles,
; and award a point when it leaves the court.
; Preserves every register.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- x axis: position += velocity. Leaving the court is a point, not a bounce ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   [V_BALL_X], R0
    ; --- y axis: the same ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    PLAY  SND_WALL
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    ; --- paddles ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    ; --- fully off the left or right edge: the other player scores ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret

; _overlap1d: do the intervals [a, a+asize) and [b, b+bsize) overlap?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (integers)   ->   R0 = 1 or 0
; Preserves every other register.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; both must hold
    mov   R0, R5
    pop   R5
    pop   R4
    ret

; _bounce_off_paddle: R0 = player (0 = left paddle, 1 = right paddle).
; If the ball is moving toward that paddle and touches it, send the ball back at an
; angle that depends on where it landed, and speed it up. Preserves every register.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x of this paddle
    mov   R5, 1.0                   ; R5 = direction the ball leaves in (float)
    mov   R6, LEFT_FACE             ; R6 = where the ball's x goes after the hit (float)
    jf    R0, _bounce_picked        ; player 0: these are right
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = player (R0 is needed for arguments now)
    ; only a ball that is moving toward this paddle can hit it
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0: already leaving
    jt    R1, _bounce_done
    ; overlap on x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; collisions are tested in whole pixels
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... and on y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- a hit. Where did it land? -1.0 = top edge of the paddle, +1.0 = bottom edge ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; the ball's centre y
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; the paddle's centre y, an integer ...
    cif   R1                        ; ... made a float
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; clamp to -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = the angle, in radians
    ; --- faster ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- new velocity: vy = speed * sin(angle), vx = dir * speed * cos(angle) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2): there is no cos instruction
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; out of the paddle, so it cannot hit it again
    PLAY  SND_PADDLE
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret

; _draw: clear the screen and draw what the current state needs. Preserves every register.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (uses R0)
    call  _draw_court
%ifdef SHOW_CYCLES
    call  _draw_cycles
%endif
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; the title screen shows nothing else
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret

; _draw_court: a dashed centre line, 4 x 12 pixel dashes every 24 pixels.
; Preserves every register.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y of the dash
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; width
    mov   R3, 12                    ; height
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (preserves R1, so y survives)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; still on the screen?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_paddles: two white bars. Preserves every register.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (preserves R2..R4, so they are set only once)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_ball: the ball is a float position; the GPU wants whole pixels, so convert (cfi
; truncates toward zero). Preserves every register.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; float -> integer
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_scores: both scores, near the centre line. Preserves every register.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (the text routines are in lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title: the mode menu, with a marker next to the current choice.
; Preserves every register.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over: who won, and how to go on. Preserves every register.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; player 2 won: the computer, or a human?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

%ifdef SHOW_CYCLES
; _draw_cycles: a debugging overlay, built only with -D SHOW_CYCLES. TIM_CycleCounter counts
; the CPU cycles used so far in this frame (of 250,000), so this is what the update and the
; drawing before this point cost. Preserves every register.
_draw_cycles:
    PUSHALL R0, R1, R2
    in    R2, TIM_CycleCounter
    mov   R0, 8                     ; x
    mov   R1, 336                   ; y
    call  _print_int
    POPALL R0, R1, R2
    ret
%endif

; ---------------------------------------------------------------------------
; Data: strings are one character per word, ending in a 0 word
; ---------------------------------------------------------------------------
_str_title:         string "P O N G"
_str_1p_on:         string "> 1 PLAYER <"
_str_1p_off:        string "  1 PLAYER  "
_str_2p_on:         string "> 2 PLAYERS <"
_str_2p_off:        string "  2 PLAYERS  "
_str_help:          string "UP/DOWN: MODE     START: PLAY"
_str_press_start:   string "PRESS START"
_str_p1_wins:       string "PLAYER 1 WINS"
_str_p2_wins:       string "PLAYER 2 WINS"
_str_computer_wins: string "THE COMPUTER WINS"

%include "../lib/text.asm"
%include "../lib/draw.asm"

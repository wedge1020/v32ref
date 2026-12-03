; bounce.asm: a ball that bounces off the edges of the screen, leaving a trail,
; and counts its bounces. It has a bug: now and then the counter shows nonsense.
; (the program of chapters 5 and 8 of the v32sim series)
%include "../lib/hw.inc"
%title   "v32sim: bounce"
%version 1.0

; RAM variables (word addresses)
%define BALL_X       0x00       ; top-left corner of the ball, in pixels
%define BALL_Y       0x01
%define BALL_DX      0x02       ; pixels per frame, signed
%define BALL_DY      0x03
%define TRAIL        0x04       ; 8 entries of {x, y}: the last 8 positions (0x04-0x13)
%define BOUNCES      0x14       ; how many times the ball hit an edge
%define TRAIL_POS    0x15       ; the entry of TRAIL written next, 0-7

%define TRAIL_LEN    8
%define TRAIL_END    0x14       ; TRAIL + 2 * TRAIL_LEN
%define BALL_SIZE    16
%define MAX_X        624        ; SCREEN_W - BALL_SIZE
%define MAX_Y        344        ; SCREEN_H - BALL_SIZE

_main:
    mov   R0, 100
    mov   [BALL_X], R0
    mov   R0, 60
    mov   [BALL_Y], R0
    mov   R0, 5
    mov   [BALL_DX], R0
    mov   R0, 3
    mov   [BALL_DY], R0
    mov   R0, 0
    mov   [BOUNCES], R0
    mov   [TRAIL_POS], R0
_frame:
    call  _record_trail
    call  _move_ball
    CLEAR COLOR_DARKBLUE
    call  _draw_trail
    mov   R0, [BALL_X]
    mov   R1, [BALL_Y]
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_YELLOW
    call  _fill_rect
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_bounces
    call  _print_string
    mov   R2, [BOUNCES]
    call  _print_int
    wait
    jmp   _frame

; _record_trail: store the ball's position in TRAIL[TRAIL_POS], move TRAIL_POS on.
; Clobbers R0, R1, R2.
_record_trail:
    mov   R1, [TRAIL_POS]
    mov   R2, R1
    imul  R2, 2
    iadd  R2, TRAIL             ; R2 = address of the entry
    mov   R0, [BALL_X]
    mov   [R2], R0
    mov   R0, [BALL_Y]
    mov   [R2+1], R0
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; past the last entry?
    jf    R0, _record_trail_keep
    mov   R1, 0
_record_trail_keep:
    mov   [TRAIL_POS], R1
    ret

; _move_ball: add the speed to the position; at an edge, turn round and count a bounce.
; Clobbers R0, R1.
_move_ball:
    mov   R0, [BALL_X]
    mov   R1, [BALL_DX]
    iadd  R0, R1
    mov   [BALL_X], R0
    mov   R1, R0
    ilt   R1, 0
    jt    R1, _move_ball_turn_x
    igt   R0, MAX_X
    jf    R0, _move_ball_y
_move_ball_turn_x:
    mov   R0, [BALL_DX]
    isgn  R0
    mov   [BALL_DX], R0
    call  _count_bounce
_move_ball_y:
    mov   R0, [BALL_Y]
    mov   R1, [BALL_DY]
    iadd  R0, R1
    mov   [BALL_Y], R0
    mov   R1, R0
    ilt   R1, 0
    jt    R1, _move_ball_turn_y
    igt   R0, MAX_Y
    jf    R0, _move_ball_done
_move_ball_turn_y:
    mov   R0, [BALL_DY]
    isgn  R0
    mov   [BALL_DY], R0
    call  _count_bounce
_move_ball_done:
    ret

; _count_bounce: BOUNCES + 1.   Clobbers R0.
_count_bounce:
    mov   R0, [BOUNCES]
    iadd  R0, 1
    mov   [BOUNCES], R0
    ret

; _draw_trail: a small gray square at each of the TRAIL_LEN recorded positions.
; Clobbers R0-R5.
_draw_trail:
    mov   R5, TRAIL
_draw_trail_loop:
    mov   R0, [R5]
    iadd  R0, 4
    mov   R1, [R5+1]
    iadd  R1, 4
    mov   R2, 8
    mov   R3, 8
    mov   R4, COLOR_GRAY
    call  _fill_rect
    iadd  R5, 2
    mov   R0, R5
    ilt   R0, TRAIL_END
    jt    R0, _draw_trail_loop
    ret

_text_bounces:
    string "BOUNCES "

%include "../lib/text.asm"
%include "../lib/draw.asm"

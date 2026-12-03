; game.asm: the main loop, the state machine and the level flow
; ---------------------------------------------------------------------------
; A frame is: switch state if one was asked for, update the state, draw it, wait. A
; state is a row of the table _states (data.asm): four routine addresses, enter, leave,
; update and draw. Changing state is writing the new state's number to VAR_PENDING;
; the switch happens at the START of the next frame, so a frame is never half one
; screen and half another.
; ---------------------------------------------------------------------------
_main:
    call  _init
    mov   R0, STATE_NONE
    mov   [VAR_STATE], R0
    mov   R0, STATE_TITLE
    mov   [VAR_PENDING], R0
_frame:
    call  _switch_state
    mov   R0, ST_UPDATE
    call  _call_state
    mov   R0, ST_DRAW
    call  _call_state
    mov   R0, [VAR_FRAME]
    iadd  R0, 1
    mov   [VAR_FRAME], R0
    wait
    jmp   _frame

; _call_state: R0 = ST_* column: call that routine of the current state's row.
_call_state:
    PUSHALL R1, R2
    mov   R1, [VAR_STATE]
    imul  R1, STATE_SIZE
    iadd  R1, R0
    mov   R2, _states
    iadd  R1, R2
    mov   R1, [R1]                  ; the routine's address
    call  R1
    POPALL R1, R2
    ret

; _switch_state: if VAR_PENDING names a state, leave the current one and enter that one.
; (Asking for the state you are in leaves and enters it again: that is how level 2 starts.)
_switch_state:
    PUSHALL R0, R1
    mov   R1, [VAR_PENDING]
    mov   R0, R1
    ilt   R0, 0
    jt    R0, .done                 ; STATE_NONE: nothing asked
    mov   R0, [VAR_STATE]
    ige   R0, 0
    jf    R0, .no_leave             ; the very first frame has no state to leave
    mov   R0, ST_LEAVE
    call  _call_state
.no_leave:
    mov   [VAR_STATE], R1
    mov   R0, STATE_NONE
    mov   [VAR_PENDING], R0
    mov   R0, ST_ENTER
    call  _call_state
.done:
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; The play state. Entering it starts the level VAR_LEVEL with the score and the lives
; in VAR_SCORE and VAR_LIVES: they live outside the level block, so they carry over.
; ---------------------------------------------------------------------------
; _play_enter: start the level. All of the level's state is the RAM block
; LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a hardware memset: CR words of
; the value SR starting at DR); then the few values that are not 0 are put back.
_play_enter:
    PUSHALL R0, R1, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    mov   R1, _levels
    iadd  R1, R0
    mov   R1, [R1]                  ; _levels[level]: the address of that level's descriptor
    mov   [VAR_LEVELPTR], R1
    mov   R0, [R1+LV_MAP]
    mov   [VAR_MAP], R0
    mov   R0, [R1+LV_SCROLL]
    mov   [VAR_SCROLL], R0
    mov   R0, [R1+LV_WAVES]
    mov   [VAR_WAVEPTR], R0
    call  _ship_spawn_start
    call  _music_start
    POPALL R0, R1, CR, SR, DR
    ret

_play_leave:
    call  _music_stop
    ret

; _play_update: one frame of a level, in the order of starfall.md: pause, the timer and
; the camera, the waves, the ship, the pools, the collisions, then the end of the level.
_play_update:
    PUSHALL R0, R1
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jf    R0, .paused_check
    mov   R0, [VAR_PAUSED]
    xor   R0, 1
    mov   [VAR_PAUSED], R0
    jf    R0, .resume
    call  _music_pause
    jmp   .paused_check
.resume:
    call  _music_resume
.paused_check:
    mov   R0, [VAR_PAUSED]
    jt    R0, .done                 ; paused: nothing moves
    call  _world_update
    mov   R0, [VAR_TIMER]
    igt   R0, 0
    jt    R0, .done                 ; the timer of an end phase is still running
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_CLEARED
    jt    R0, .cleared
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_LOST
    jf    R0, .done
    mov   R0, 0                     ; lost: GAME OVER
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
    jmp   .done
.cleared:
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS
    jt    R0, .win
    mov   [VAR_LEVEL], R1           ; the next level: play again, with the next number
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0
    jmp   .done
.win:
    mov   R0, 1
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
.done:
    POPALL R0, R1
    ret

; _world_update: the part of a frame that only runs when the game is not paused
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_PLAYING
    jf    R0, .camera                 ; playing: no timer
    mov   R0, [VAR_TIMER]             ; cleared or lost: the timer counts down to 0
    jf    R0, .camera
    isub  R0, 1
    mov   [VAR_TIMER], R0
.camera:
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; the camera stops at the end of the map ...
    mov   R0, [VAR_PHASE]
    jt    R0, .things
    mov   R0, PHASE_CLEARED           ; ... the first time, that clears the level
    mov   [VAR_PHASE], R0
    mov   R0, CLEAR_TIME
    mov   [VAR_TIMER], R0
    SFX   SND_CLEAR, 0.7
.things:
    call  _spawn_waves
    call  _ship_update
    call  _update_tanks
    call  _update_drones
    call  _update_shots
    call  _update_eshots
    call  _update_blasts
    call  _collide
    POPALL R0, R1
    ret

; _play_draw: back to front. The stars are opaque and cover the screen, so no clear is needed.
_play_draw:
    call  _draw_background
    call  _draw_ground
    call  _draw_enemies
    call  _draw_shots
    call  _draw_eshots
    call  _draw_blasts
    call  _ship_draw
    call  _draw_hud
    ret

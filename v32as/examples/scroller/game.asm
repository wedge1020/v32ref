; game.asm: the main loop, the game states and the level flow
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    mov   R0, [VAR_STATE]           ; the state number picks a routine from a table
    mov   R1, _state_table
    iadd  R1, R0
    mov   R1, [R1]
    call  R1
    wait
    jmp   _frame

_state_table:
    pointer _title_frame, _play_frame     ; indexed by STATE_TITLE, STATE_PLAY

; ---------------------------------------------------------------------------
; _new_game: start a game
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    mov   R0, 0
    mov   [VAR_LEVEL], R0
    mov   [VAR_SCORE], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    call  _reset_level
    call  _music_start
    mov   R0, STATE_PLAY
    mov   [VAR_STATE], R0
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _reset_level: start the level from the beginning. All of the level's state
; is the RAM block LEVEL_RAM .. LEVEL_RAM_END, so clearing it is one SETS (a
; hardware memset: CR words of the value SR starting at DR); then the few values
; that are not 0 are put back. There is no heap to free and nothing to forget.
; ---------------------------------------------------------------------------
_reset_level:
    PUSHALL R0, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    iadd  R0, 2                     ; level 1 scrolls at 2 pixels a frame, level 2 at 3
    mov   [VAR_SCROLL], R0
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
    mov   R0, [VAR_LEVEL]
    mov   DR, _levels
    iadd  R0, DR
    mov   R0, [R0]                  ; _levels[level]: the address of that level's table
    mov   [VAR_SPAWN_PTR], R0
    POPALL R0, CR, SR, DR
    ret

; ---------------------------------------------------------------------------
; The title screen: the parallax scene keeps scrolling behind the text
; ---------------------------------------------------------------------------
_title_frame:
    push  R0
    mov   R0, [VAR_CAMERA]
    iadd  R0, 1
    mov   [VAR_CAMERA], R0
    call  _draw_background
    CENTER_TEXT 110, _str_title
    CENTER_TEXT 190, _str_press
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .stay
    call  _new_game
.stay:
    pop   R0
    ret

_play_frame:
    call  _play_update
    call  _play_draw
    ret

; _level_over: the end phase of a level has run its 2 seconds
_level_over:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_CLEAR           ; dead: back to the title
    jt    R0, .to_title
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS            ; that was the last level: back to the title
    jt    R0, .to_title
    mov   [VAR_LEVEL], R1           ; next level: re-initialise the RAM
    call  _reset_level
    jmp   .done
.to_title:
    call  _music_stop
    mov   R0, STATE_TITLE
    mov   [VAR_STATE], R0
.done:
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _play_update: one frame of game logic
; ---------------------------------------------------------------------------
_play_update:
    PUSHALL R0, R1
    mov   R0, [VAR_TICK]
    iadd  R0, 1
    mov   [VAR_TICK], R0
    mov   R0, [VAR_PHASE]
    jt    R0, .ending               ; PHASE_PLAY is 0: anything else is an end phase
    mov   R0, [VAR_CAMERA]          ; advance the camera, but not past the end
    mov   R1, R0
    ige   R1, LEVEL_LEN
    jt    R1, .no_scroll
    mov   R1, [VAR_SCROLL]
    iadd  R0, R1
    mov   [VAR_CAMERA], R0
.no_scroll:
    call  _spawn_from_level
    call  _update_ship
    call  _update_bullets
    call  _update_enemies
    call  _collide_bullets
    call  _collide_ship
    mov   R0, [VAR_LIVES]
    igt   R0, 0
    jt    R0, .alive
    mov   R0, PHASE_DEAD            ; out of lives
    mov   [VAR_PHASE], R0
    mov   R0, 0
    mov   [VAR_PHASE_T], R0
    call  _music_stop
    jmp   .done
.alive:
    mov   R0, [VAR_CAMERA]
    ige   R0, LEVEL_LEN
    jf    R0, .done
    mov   R0, PHASE_CLEAR           ; the camera reached the end
    mov   [VAR_PHASE], R0
    mov   R0, 0
    mov   [VAR_PHASE_T], R0
    SFX   SND_CLEAR
    jmp   .done
.ending:
    mov   R0, [VAR_PHASE_T]
    iadd  R0, 1
    mov   [VAR_PHASE_T], R0
    ilt   R0, END_PHASE_TIME
    jt    R0, .done
    call  _level_over
.done:
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _play_draw: one frame of drawing, back to front
; ---------------------------------------------------------------------------
_play_draw:
    call  _draw_background
    call  _draw_terrain
    call  _draw_enemies
    call  _draw_bullets
    call  _draw_ship
    call  _draw_hud
    call  _draw_banner
    call  _draw_debug
    ret

; _draw_banner: "LEVEL n" at the start of a level, and the end messages
_draw_banner:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_PHASE]
    jt    R0, .end_phase
    mov   R0, [VAR_TICK]
    ige   R0, 90                    ; the banner stays for 1.5 seconds
    jt    R0, .done
    mov   R0, 285                   ; "LEVEL 1" is 7 characters of 10 pixels
    mov   R1, 150
    mov   R2, _str_level
    call  _print_string             ; returns R0 = the x after the text
    mov   R2, [VAR_LEVEL]
    iadd  R2, 1
    call  _print_int
    jmp   .done
.end_phase:
    ieq   R0, PHASE_CLEAR
    jt    R0, .clear
    CENTER_TEXT 150, _str_over
    jmp   .done
.clear:
    CENTER_TEXT 150, _str_clear
.done:
    POPALL R0, R1, R2
    ret

; shots.asm: the player's shots (a structure of arrays), the enemy shots and the explosions
; ---------------------------------------------------------------------------
; The player's shots are a structure of arrays: SHOT_ON, SHOT_X and SHOT_Y are three arrays
; of MAX_SHOTS words. A shot is an INDEX i; its fields are [R1+SHOT_ON], [R1+SHOT_X]...: the
; array base is the constant offset and the register holds the index. X and Y are floats.
; ---------------------------------------------------------------------------

; _fire_shot: R0 = x, R1 = y (floats): claim a free slot. Does nothing when the pool is
; full. Preserves all registers.
_fire_shot:
    PUSHALL R2, R3
    mov   R2, 0                     ; R2 = slot index
.search:
    mov   R3, [R2+SHOT_ON]
    jf    R3, .found                ; a free slot
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, MAX_SHOTS
    jt    R3, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R3, 1
    mov   [R2+SHOT_ON], R3
    mov   [R2+SHOT_X], R0
    mov   [R2+SHOT_Y], R1
.done:
    POPALL R2, R3
    ret

; _update_shots: a shot moves 7 + the scroll speed (so it outruns the screen) and dies
; past the right edge (camera + 640 + 20) or when its center is in a solid tile.
; Preserves all registers.
_update_shots:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SCROLL]
    fadd  R3, 7.0                   ; 7 + scroll: how far a shot moves each frame
    mov   R4, [VAR_CAMERA]
    fadd  R4, 660.0                 ; the right edge plus 20 (exact in a float)
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    fadd  R0, R3
    mov   [R2+SHOT_X], R0
    mov   R1, R0
    fgt   R1, R4
    jt    R1, .free
    mov   R1, [R2+SHOT_Y]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R2+SHOT_ON], R0          ; freeing a slot is clearing its flag
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_shots: draw the live shots that are on the screen. Preserves all registers.
_draw_shots:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_SHOT
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    mov   R1, 10.0                  ; half its width (6) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    call  _to_screen
    mov   R1, [R2+SHOT_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; Enemy shots: an array of records of ES_SIZE words (ES_ON, ES_X, ES_Y, ES_VX, ES_VY).
; An enemy shot is the ADDRESS of its record and a field is [R5+ES_X].
; ---------------------------------------------------------------------------

; _fire_eshot: R0 = x, R1 = y, R2 = vx, R3 = vy (floats). Preserves all registers.
_fire_eshot:
    PUSHALL R4, R5
    mov   R4, ESHOTS
.search:
    mov   R5, [R4+ES_ON]
    jf    R5, .found
    iadd  R4, ES_SIZE
    mov   R5, R4
    ilt   R5, ESHOTS_END
    jt    R5, .search
    jmp   .done
.found:
    mov   R5, 1
    mov   [R4+ES_ON], R5
    mov   [R4+ES_X], R0
    mov   [R4+ES_Y], R1
    mov   [R4+ES_VX], R2
    mov   [R4+ES_VY], R3
.done:
    POPALL R4, R5
    ret

; _update_eshots: move by the velocity; die when off the screen (8 pixels of margin),
; above or below the world, or in a solid tile. Preserves all registers.
_update_eshots:
    PUSHALL R0, R1, R2, R3
    mov   R3, ESHOTS
.next:
    mov   R0, [R3+ES_ON]
    jf    R0, .skip
    mov   R0, [R3+ES_X]
    mov   R1, [R3+ES_VX]
    fadd  R0, R1
    mov   [R3+ES_X], R0
    mov   R1, [R3+ES_Y]
    mov   R2, [R3+ES_VY]
    fadd  R1, R2
    mov   [R3+ES_Y], R1
    mov   R1, 8.0
    call  _sees
    jf    R0, .free
    mov   R1, [R3+ES_Y]
    mov   R0, R1
    flt   R0, 0.0
    jt    R0, .free
    mov   R0, R1
    fgt   R0, 360.0
    jt    R0, .free
    mov   R0, [R3+ES_X]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+ES_ON], R0
.skip:
    iadd  R3, ES_SIZE
    mov   R0, R3
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

_draw_eshots:
    PUSHALL R0, R1, R2
    SELECT_REGION REG_ENEMYSHOT
    mov   R2, ESHOTS
.next:
    mov   R0, [R2+ES_ON]
    jf    R0, .skip
    mov   R0, [R2+ES_X]
    mov   R1, 8.0                   ; half its width (4) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+ES_X]
    call  _to_screen
    mov   R1, [R2+ES_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, ES_SIZE
    mov   R0, R2
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; Explosions: records of BL_SIZE words. BL_AGE counts frames; the frame shown is
; REG_BOOM0 + age / 4, and at age 20 the slot is freed.
; ---------------------------------------------------------------------------

; _explode: R0 = x, R1 = y (floats): a blast there, and the boom. Preserves all registers.
_explode:
    PUSHALL R2, R3
    mov   R2, BLASTS
.search:
    mov   R3, [R2+BL_ON]
    jf    R3, .found
    iadd  R2, BL_SIZE
    mov   R3, R2
    ilt   R3, BLASTS_END
    jt    R3, .search
    jmp   .sound                    ; no free slot: no picture, but the sound
.found:
    mov   R3, 1
    mov   [R2+BL_ON], R3
    mov   [R2+BL_X], R0
    mov   [R2+BL_Y], R1
    mov   R3, 0
    mov   [R2+BL_AGE], R3
.sound:
    SFX   SND_BOOM, 0.6
    POPALL R2, R3
    ret

_update_blasts:
    PUSHALL R0, R1
    mov   R1, BLASTS
.next:
    mov   R0, [R1+BL_ON]
    jf    R0, .skip
    mov   R0, [R1+BL_AGE]
    iadd  R0, 1
    mov   [R1+BL_AGE], R0
    ilt   R0, BLAST_LIFE
    jt    R0, .skip
    mov   R0, 0
    mov   [R1+BL_ON], R0
.skip:
    iadd  R1, BL_SIZE
    mov   R0, R1
    ilt   R0, BLASTS_END
    jt    R0, .next
    POPALL R0, R1
    ret

_draw_blasts:
    PUSHALL R0, R1, R2
    mov   R2, BLASTS
.next:
    mov   R0, [R2+BL_ON]
    jf    R0, .skip
    mov   R0, [R2+BL_X]
    mov   R1, 12.0                  ; the default half width (8) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+BL_AGE]
    idiv  R0, 4
    iadd  R0, REG_BOOM0
    out   GPU_SelectedRegion, R0
    mov   R0, [R2+BL_X]
    call  _to_screen
    mov   R1, [R2+BL_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, BL_SIZE
    mov   R0, R2
    ilt   R0, BLASTS_END
    jt    R0, .next
    POPALL R0, R1, R2
    ret

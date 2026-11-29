; enemies.asm: the enemy pool, the level table, AABB overlap and the collisions
; ---------------------------------------------------------------------------
; The enemy pool is an array of records of E_SIZE words. An enemy is the ADDRESS of its
; record, so a field is  mov R2, [R5+E_X]  with R5 = the address. Walking the pool is
; adding E_SIZE until ENEMIES_END.
; ---------------------------------------------------------------------------

; _spawn_enemy: R0 = x (world pixels), R1 = y, R2 = kind (KIND_*): claim a free record
; and fill it in. Does nothing when the pool is full. Preserves all registers.
_spawn_enemy:
    PUSHALL R0, R1, R2, R3, R4, R5
    mov   R3, ENEMIES
.search:
    mov   R4, [R3+E_ON]
    jf    R4, .found
    iadd  R3, E_SIZE
    mov   R4, R3
    ilt   R4, ENEMIES_END
    jt    R4, .search
    jmp   .done                     ; no free slot: the enemy is lost
.found:
    mov   R4, 1
    mov   [R3+E_ON], R4
    imul  R0, 256                   ; x in 8.8 fixed point: pixels * 256
    mov   [R3+E_X], R0
    mov   [R3+E_Y], R1
    mov   [R3+E_Y0], R1
    mov   R4, _kinds
    iadd  R4, R2
    mov   R4, [R4]                  ; _kinds[kind]: the address of the descriptor
    mov   [R3+E_KIND], R4
    mov   R5, [R4+K_HP]
    mov   [R3+E_HP], R5
    mov   R5, 0
    mov   [R3+E_AGE], R5
    mov   [R3+E_FLASH], R5
.done:
    POPALL R0, R1, R2, R3, R4, R5
    ret

; _spawn_from_level: create the enemies whose x the camera is about to reach. The table
; is sorted by x, so only its next entry is ever looked at: VAR_SPAWN_PTR points at it.
; An entry is three words (x, y, kind); an x of -1 ends the table. Preserves all registers.
_spawn_from_level:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SPAWN_PTR]
    mov   R4, [VAR_CAMERA]
    iadd  R4, SPAWN_AHEAD           ; spawn just beyond the right edge of the screen
.next:
    mov   R0, [R3]                  ; x
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .done                 ; the end marker
    mov   R2, R0
    igt   R2, R4
    jt    R2, .done                 ; not yet: neither is anything after it
    mov   R1, [R3+1]                ; y
    mov   R2, [R3+2]                ; kind
    call  _spawn_enemy
    iadd  R3, 3
    jmp   .next
.done:
    mov   [VAR_SPAWN_PTR], R3
    POPALL R0, R1, R2, R3, R4
    ret

; _update_enemies: age, flash, move, wave, and free the ones that have left on the left.
; The wave is the one float calculation of the game: y = y0 + sin(age * 0.06) * amplitude.
; Preserves all registers.
_update_enemies:
    PUSHALL R0, R1, R2, R4, R5
    mov   R5, ENEMIES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R4, [R5+E_KIND]           ; the descriptor
    mov   R0, [R5+E_AGE]
    iadd  R0, 1
    mov   [R5+E_AGE], R0
    mov   R1, [R5+E_FLASH]
    jf    R1, .no_flash
    isub  R1, 1
    mov   [R5+E_FLASH], R1
.no_flash:
    mov   R1, [R4+K_VX]             ; x += velocity, both in 8.8 fixed point
    mov   R2, [R5+E_X]
    iadd  R2, R1
    mov   [R5+E_X], R2
    mov   R1, [R4+K_AMP]
    jf    R1, .no_wave
    cif   R0                        ; age as a float ...
    fmul  R0, 0.06
    sin   R0
    cif   R1
    fmul  R0, R1                    ; ... times the amplitude ...
    cfi   R0                        ; ... and back to whole pixels
    mov   R1, [R5+E_Y0]
    iadd  R0, R1
    mov   [R5+E_Y], R0
.no_wave:
    mov   R0, R2                    ; has it left for good? x + width < camera - 20
    idiv  R0, 256
    mov   R1, [R4+K_W]
    iadd  R0, R1
    mov   R1, [VAR_CAMERA]
    isub  R1, 20
    ilt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, ENEMIES_END
    jt    R0, .next
    POPALL R0, R1, R2, R4, R5
    ret

; ---------------------------------------------------------------------------
; _overlap: do two boxes overlap (AABB)? R0, R1 = x, y and R2, R3 = width, height of box A;
; R4, R5 = x, y and R6, R7 = width, height of box B -> R0 = 1 or 0. Preserves all but R0.
; They overlap when, on each axis, each one starts before the other ends.
; ---------------------------------------------------------------------------
_overlap:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    iadd  R6, R4                    ; R6 = right of B
    iadd  R7, R5                    ; R7 = bottom of B
    iadd  R2, R0                    ; R2 = right of A
    iadd  R3, R1                    ; R3 = bottom of A
    ilt   R0, R6                    ; A.left  < B.right
    ilt   R4, R2                    ; B.left  < A.right
    ilt   R1, R7                    ; A.top   < B.bottom
    ilt   R5, R3                    ; B.top   < A.bottom
    and   R0, R4                    ; comparisons give 0 or 1, so AND is "all of them"
    and   R0, R1
    and   R0, R5
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret

; _collide_bullets: every live bullet against every live enemy. Preserves all registers.
_collide_bullets:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10
    mov   R8, 0                     ; R8 = bullet index
.bullet:
    mov   R0, [R8+BUL_ON]
    jf    R0, .next_bullet
    mov   R9, ENEMIES               ; R9 = enemy record
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+BUL_X]            ; box A: the bullet
    mov   R1, [R8+BUL_Y]
    mov   R2, BULLET_W
    mov   R3, BULLET_H
    mov   R4, [R9+E_X]              ; box B: the enemy
    idiv  R4, 256                   ; 8.8 fixed point -> whole pixels
    mov   R5, [R9+E_Y]
    mov   R10, [R9+E_KIND]
    mov   R6, [R10+K_W]
    mov   R7, [R10+K_H]
    call  _overlap
    jf    R0, .next_enemy
    mov   R0, 0                     ; a hit: the bullet is used up ...
    mov   [R8+BUL_ON], R0
    mov   R0, [R9+E_HP]
    isub  R0, 1
    mov   [R9+E_HP], R0
    mov   R1, 6
    mov   [R9+E_FLASH], R1          ; ... and the enemy flashes for 6 frames
    ile   R0, 0
    jf    R0, .next_bullet
    mov   R0, R9
    call  _kill_enemy
    jmp   .next_bullet              ; this bullet is gone: do not test the rest
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, R9
    ilt   R0, ENEMIES_END
    jt    R0, .enemy
.next_bullet:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_BULLETS
    jt    R0, .bullet
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10
    ret

; _kill_enemy: R0 = the enemy record. Frees it, scores, plays the explosion.
_kill_enemy:
    PUSHALL R0, R1, R2
    mov   R1, 0
    mov   [R0+E_ON], R1
    mov   R1, [R0+E_KIND]
    mov   R1, [R1+K_PTS]
    mov   R2, [VAR_SCORE]
    iadd  R2, R1
    mov   [VAR_SCORE], R2
    SFX   SND_BOOM
    POPALL R0, R1, R2
    ret

; _collide_ship_enemies: the ship's hit box against every live enemy (called by
; _collide_ship). Preserves all registers.
_collide_ship_enemies:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9, R10
    mov   R9, ENEMIES
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next
    mov   R0, [VAR_CAMERA]          ; box A: the ship's hit box, as in _collide_ship
    mov   R1, [VAR_SHIP_X]
    iadd  R0, R1
    iadd  R0, 2
    mov   R1, [VAR_SHIP_Y]
    iadd  R1, 4
    mov   R2, SHIP_W
    mov   R3, SHIP_H
    mov   R4, [R9+E_X]              ; box B: the enemy
    idiv  R4, 256
    mov   R5, [R9+E_Y]
    mov   R10, [R9+E_KIND]
    mov   R6, [R10+K_W]
    mov   R7, [R10+K_H]
    call  _overlap
    jf    R0, .next
    call  _hurt_ship
.next:
    iadd  R9, E_SIZE
    mov   R0, R9
    ilt   R0, ENEMIES_END
    jt    R0, .enemy
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9, R10
    ret

; ---------------------------------------------------------------------------
; _draw_enemies: draw the live enemies that are on the screen. Two animation frames
; (the kind's K_REG and the next region), switching every 8 frames of the enemy's age.
; A hit enemy is drawn with a red multiply colour. Preserves all registers.
; ---------------------------------------------------------------------------
_draw_enemies:
    PUSHALL R0, R1, R2, R3, R4, R5
    mov   R5, ENEMIES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R1, [R5+E_X]
    idiv  R1, 256
    mov   R0, [VAR_CAMERA]
    isub  R1, R0                    ; R1 = screen x
    mov   R0, R1
    ige   R0, SCREEN_W
    jt    R0, .skip                 ; spawned but not on the screen yet: do not draw
    mov   R4, [R5+E_KIND]
    mov   R0, [R5+E_AGE]
    idiv  R0, 8
    and   R0, 1                     ; animation frame 0 or 1
    mov   R2, [R4+K_REG]
    iadd  R0, R2
    out   GPU_SelectedRegion, R0
    mov   R2, [R5+E_Y]
    mov   R3, [R5+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; the multiply colour stays set until we reset it
.draw:
    DRAW  R1, R2
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, ENEMIES_END
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4, R5
    ret

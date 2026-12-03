; collide.asm: hit boxes, damage, and what happens to the ship
; ---------------------------------------------------------------------------
; Two boxes (a center and a half-size each) overlap when |dx| < half_w_a + half_w_b and
; |dy| < half_h_a + half_h_b. Half-sizes: ship 18 x 9, shot 6 x 2, enemy shot 4 x 4, and the
; kind descriptors for drones (13 x 12) and tanks (19 x 15).
; ---------------------------------------------------------------------------

; _touches: box A: R0 = x, R1 = y, R2 = half width, R3 = half height; box B: R4, R5, R6, R7
; the same (all floats) -> R0 = 1 or 0. Preserves all but R0.
_touches:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    fsub  R0, R4
    fabs  R0
    fadd  R2, R6
    flt   R0, R2                    ; |dx| < half_w_a + half_w_b
    fsub  R1, R5
    fabs  R1
    fadd  R3, R7
    flt   R1, R3                    ; |dy| < half_h_a + half_h_b
    and   R0, R1                    ; comparisons give 0 or 1, so AND is "both"
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret

; _collide: the collisions of a frame, in the order of starfall.md
_collide:
    PUSHALL R0, R10
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .shots
    call  _ship_in_terrain
    jf    R0, .shots
    call  _ship_hit
.shots:
    mov   R10, _kind_drone          ; shots against drones, then against tanks
    call  _shots_vs_pool
    mov   R10, _kind_tank
    call  _shots_vs_pool
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R10, _kind_drone          ; the ship against drones, tanks and enemy shots (each one:
    call  _ship_vs_pool             ; the first thing it overlaps)
    mov   R10, _kind_tank
    call  _ship_vs_pool
    call  _ship_vs_eshots
.done:
    POPALL R0, R10
    ret

; ---------------------------------------------------------------------------
; _shots_vs_pool: every live shot against every live enemy of a kind's pool (R10 = the
; kind descriptor, which says where its pool is). A hit gives the enemy 1 damage and uses
; the shot up, and a shot hits at most one enemy: the first one found.
; Preserves all registers.
; ---------------------------------------------------------------------------
_shots_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    mov   R8, 0                     ; R8 = shot index
.shot:
    mov   R0, [R8+SHOT_ON]
    jf    R0, .next_shot
    mov   R9, [R10+K_POOL]          ; R9 = enemy record
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+SHOT_X]           ; box A: the shot
    mov   R1, [R8+SHOT_Y]
    mov   R2, 6.0
    mov   R3, 2.0
    mov   R4, [R9+E_X]              ; box B: the enemy
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next_enemy
    mov   R0, 0                     ; a hit: the shot is used up ...
    mov   [R8+SHOT_ON], R0
    mov   R0, R9                    ; ... and the enemy takes 1 damage
    mov   R1, 1
    call  _enemy_hit
    jmp   .next_shot                ; this shot is gone: do not test the rest
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.next_shot:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_SHOTS
    jt    R0, .shot
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    ret

; _enemy_hit: R0 = the enemy record, R1 = damage, R10 = its kind. Takes the hit points,
; starts the red flash and, at 0 or less, frees the record, explodes it and scores.
; Preserves all registers.
_enemy_hit:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [R0+E_HP]
    isub  R2, R1
    mov   [R0+E_HP], R2
    mov   R3, FLASH_TIME
    mov   [R0+E_FLASH], R3
    igt   R2, 0
    jt    R2, .done
    mov   R3, 0
    mov   [R0+E_ON], R3
    mov   R2, R0
    mov   R0, [R2+E_X]
    mov   R1, [R2+E_Y]
    call  _explode
    mov   R3, [R10+K_POINTS]
    mov   R4, [VAR_SCORE]
    iadd  R4, R3
    mov   [VAR_SCORE], R4
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; _ship_box: box A of the ship: R0 = x, R1 = y, R2 = 18.0, R3 = 9.0. Preserves all but R0 to R3.
_ship_box:
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    mov   R2, 18.0
    mov   R3, 9.0
    ret

; _ship_vs_pool: the ship against the enemies of a kind's pool (R10 = kind). The first one it
; overlaps takes 5 damage (so it dies) and the ship is hit; then the search ends.
; Preserves all registers.
_ship_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    mov   R9, [R10+K_POOL]
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next
    call  _ship_box
    mov   R4, [R9+E_X]
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next
    mov   R0, R9
    mov   R1, 5
    call  _enemy_hit
    call  _ship_hit
    jmp   .done
.next:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    ret

; _ship_vs_eshots: the same for the enemy shots (4 x 4): the shot is spent. Preserves all registers.
_ship_vs_eshots:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    mov   R9, ESHOTS
.shot:
    mov   R0, [R9+ES_ON]
    jf    R0, .next
    call  _ship_box
    mov   R4, [R9+ES_X]
    mov   R5, [R9+ES_Y]
    mov   R6, 4.0
    mov   R7, 4.0
    call  _touches
    jf    R0, .next
    mov   R0, 0
    mov   [R9+ES_ON], R0
    call  _ship_hit
    jmp   .done
.next:
    iadd  R9, ES_SIZE
    mov   R0, R9
    ilt   R0, ESHOTS_END
    jt    R0, .shot
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R9
    ret

; _ship_in_terrain: is any of five points of the ship over a solid tile? (x+18, y), (x-18, y-8),
; (x-18, y+8), (x, y+11), (x, y-11) -> R0 = 1 or 0. Preserves all but R0.
_ship_in_terrain:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_SHIP_X]
    mov   R3, [VAR_SHIP_Y]
    mov   R0, R2
    fadd  R0, 18.0
    mov   R1, R3
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fsub  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fadd  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fadd  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fsub  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; _ship_hit: nothing happens if the ship is protected or gone. Otherwise: an explosion at
; the ship, the hurt sound, one life less. With none left the ship is gone and the level
; is lost (the end screen follows after 150 frames); otherwise the ship starts again
; 100 pixels in from the camera, protected. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_hit:
    PUSHALL R0, R1
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    jt    R0, .done
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    call  _explode
    SFX   SND_HURT, 0.8
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    igt   R0, 0
    jt    R0, .respawn
    mov   R0, 0
    mov   [VAR_SHIP_ALIVE], R0
    mov   R0, PHASE_LOST
    mov   [VAR_PHASE], R0
    mov   R0, LOST_TIME
    mov   [VAR_TIMER], R0
    jmp   .done
.respawn:
    call  _ship_spawn_start
.done:
    POPALL R0, R1
    ret

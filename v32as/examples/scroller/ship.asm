; ship.asm: the ship
; ---------------------------------------------------------------------------
; _update_ship: read the d-pad, clamp to the screen, count down the invulnerability
; and the gun, fire. Preserves all registers.
; ---------------------------------------------------------------------------
_update_ship:
    PUSHALL R0, R1, R2
    SELECT_PAD 0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    HELD  R0, INP_GamepadLeft       ; HELD gives 0 or 1: times the speed, it is a step
    imul  R0, SHIP_SPEED
    isub  R1, R0
    HELD  R0, INP_GamepadRight
    imul  R0, SHIP_SPEED
    iadd  R1, R0
    HELD  R0, INP_GamepadUp
    imul  R0, SHIP_SPEED
    isub  R2, R0
    HELD  R0, INP_GamepadDown
    imul  R0, SHIP_SPEED
    iadd  R2, R0
    CLAMP R1, 0, SHIP_MAX_X         ; the usual clamp: imax then imin
    CLAMP R2, 0, SHIP_MAX_Y
    mov   [VAR_SHIP_X], R1
    mov   [VAR_SHIP_Y], R2

    mov   R0, [VAR_INVULN]
    jf    R0, .no_invuln
    isub  R0, 1
    mov   [VAR_INVULN], R0
.no_invuln:
    mov   R0, [VAR_FIRE_CD]
    jf    R0, .no_cooldown
    isub  R0, 1
    mov   [VAR_FIRE_CD], R0
.no_cooldown:
    jt    R0, .done                 ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .done
    call  _fire_bullet
    mov   R0, FIRE_DELAY
    mov   [VAR_FIRE_CD], R0
.done:
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; _collide_ship: the ship against the terrain and (from step 6) the enemies. The hit
; box is in WORLD coordinates: screen position + camera. It is smaller than the 40 x 24
; sprite (36 x 16, inset 2 and 4): a shooter that kills you on a corner pixel feels unfair.
; ---------------------------------------------------------------------------
_collide_ship:
    PUSHALL R0, R1, R2, R3
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SHIP_X]
    iadd  R0, R1
    iadd  R0, 2                     ; hit box x
    mov   R1, [VAR_SHIP_Y]
    iadd  R1, 4                     ; hit box y
    mov   R2, SHIP_W
    mov   R3, SHIP_H
    call  _box_solid
    jf    R0, .enemies
    call  _hurt_ship
.enemies:
    call  _collide_ship_enemies
    POPALL R0, R1, R2, R3
    ret

; _hurt_ship: lose a life, unless blinking; start again from the ship's start position
_hurt_ship:
    push  R0
    mov   R0, [VAR_INVULN]
    jt    R0, .done                 ; invulnerable: nothing happens
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    mov   R0, INVULN_TIME
    mov   [VAR_INVULN], R0
    SFX   SND_HURT
    mov   R0, 60
    mov   [VAR_SHIP_X], R0
    mov   R0, 168
    mov   [VAR_SHIP_Y], R0
.done:
    pop   R0
    ret

; ---------------------------------------------------------------------------
; _draw_ship: the animated ship; blinks while invulnerable. Preserves all registers.
; Animation is "a different region every few frames": the three frames are regions
; 4, 5, 6, so frame = REG_SHIP + (tick / 4) mod 3.
; ---------------------------------------------------------------------------
_draw_ship:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_INVULN]
    idiv  R0, 4
    and   R0, 1
    mov   R1, [VAR_INVULN]
    jf    R1, .show                 ; not invulnerable: always visible
    jt    R0, .done                 ; blink: hidden on every other group of 4 frames
.show:
    mov   R0, [VAR_TICK]
    idiv  R0, 4
    imod  R0, 3
    iadd  R0, REG_SHIP
    out   GPU_SelectedRegion, R0
    mov   R1, [VAR_SHIP_X]
    mov   R2, [VAR_SHIP_Y]
    DRAW  R1, R2
.done:
    POPALL R0, R1, R2
    ret

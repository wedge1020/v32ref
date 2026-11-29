; bullets.asm: the bullet pool
; ---------------------------------------------------------------------------
; The bullet pool is a structure of arrays: BUL_ON, BUL_X and BUL_Y are three arrays
; of MAX_BULLETS words. A bullet is an INDEX i; its fields are [BUL_ON + i], [BUL_X + i]...
; which the CPU writes as  mov R2, [R1+BUL_X]  with R1 = i: the base is a constant.
; ---------------------------------------------------------------------------

; _fire_bullet: claim a free slot at the ship's nose. Does nothing when the pool is full.
; Preserves all registers.
_fire_bullet:
    PUSHALL R0, R1, R2
    mov   R1, 0                     ; R1 = slot index
.search:
    mov   R2, [R1+BUL_ON]
    jf    R2, .found                ; a free slot
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, MAX_BULLETS
    jt    R2, .search
    jmp   .done                     ; the pool is full: no shot
.found:
    mov   R2, 1
    mov   [R1+BUL_ON], R2
    mov   R2, [VAR_CAMERA]          ; bullets live in WORLD coordinates
    mov   R0, [VAR_SHIP_X]
    iadd  R2, R0
    iadd  R2, 36                    ; the nose of the ship
    mov   [R1+BUL_X], R2
    mov   R2, [VAR_SHIP_Y]
    iadd  R2, 10
    mov   [R1+BUL_Y], R2
    SFX   SND_SHOOT
.done:
    POPALL R0, R1, R2
    ret

; _update_bullets: move every live bullet; free it at the right edge or on terrain.
; Preserves all registers.
_update_bullets:
    PUSHALL R0, R1, R2, R3
    mov   R3, 0                     ; R3 = slot index
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R2, [R3+BUL_X]
    iadd  R2, BULLET_SPEED
    mov   [R3+BUL_X], R2
    mov   R0, [VAR_CAMERA]
    isub  R0, R2
    NEG   R0                        ; screen x = world x - camera
    igt   R0, SCREEN_W
    jt    R0, .free                 ; past the right edge
    mov   R0, R2
    iadd  R0, BULLET_W
    mov   R1, [R3+BUL_Y]
    call  _solid
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+BUL_ON], R0           ; freeing a slot is clearing its flag
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; _draw_bullets: draw the live bullets. Preserves all registers.
_draw_bullets:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_BULLET
    mov   R3, 0
.next:
    mov   R0, [R3+BUL_ON]
    jf    R0, .skip
    mov   R1, [R3+BUL_X]
    mov   R0, [VAR_CAMERA]
    isub  R1, R0                    ; world -> screen
    mov   R2, [R3+BUL_Y]
    DRAW  R1, R2
.skip:
    iadd  R3, 1
    mov   R0, R3
    ilt   R0, MAX_BULLETS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

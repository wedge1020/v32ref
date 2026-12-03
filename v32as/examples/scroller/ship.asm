; ship.asm: the player's ship
; ---------------------------------------------------------------------------
; The ship lives in WORLD coordinates, as floats: VAR_SHIP_X and VAR_SHIP_Y are the
; center of the sprite. It rides the camera: every frame it moves by the scroll speed
; plus the d-pad, and is then kept inside the screen.
; ---------------------------------------------------------------------------

; _ship_spawn: R0 = x, R1 = y (floats): the ship appears there, alive, with its gun
; ready and protected for 120 frames. Preserves all registers.
_ship_spawn:
    push  R2
    mov   [VAR_SHIP_X], R0
    mov   [VAR_SHIP_Y], R1
    mov   R2, 1
    mov   [VAR_SHIP_ALIVE], R2
    mov   R2, 0
    mov   [VAR_SHIP_CD], R2
    mov   R2, PROTECT_TIME
    mov   [VAR_SHIP_PROT], R2
    pop   R2
    ret

; _ship_spawn_start: the starting place, 100 pixels in from the camera, at height 180.
_ship_spawn_start:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    fadd  R0, 100.0
    mov   R1, 180.0
    call  _ship_spawn
    POPALL R0, R1
    ret

; ---------------------------------------------------------------------------
; _ship_update: move, keep inside the screen, animate the flame, fire, count down the
; protection. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_update:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    HELD  R0, INP_GamepadRight      ; dx = right - left: -1, 0 or 1
    HELD  R1, INP_GamepadLeft
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0                   ; the ship's own speed: 3 pixels a frame
    mov   R1, [VAR_SCROLL]
    fadd  R1, R0                    ; scroll + dx * 3
    mov   R2, [VAR_SHIP_X]
    fadd  R2, R1
    HELD  R0, INP_GamepadDown       ; dy = down - up (y grows downwards)
    HELD  R1, INP_GamepadUp
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0
    mov   R3, [VAR_SHIP_Y]
    fadd  R3, R0
    mov   R4, [VAR_CAMERA]          ; keep it on the screen: x in [camera + 24, camera + 616]
    fadd  R4, 24.0
    fmax  R2, R4
    mov   R4, [VAR_CAMERA]
    fadd  R4, 640.0
    fsub  R4, 24.0
    fmin  R2, R4
    fmax  R3, 20.0                  ; and y in [20, 340]
    fmin  R3, 340.0
    mov   [VAR_SHIP_X], R2
    mov   [VAR_SHIP_Y], R3
    mov   R0, [VAR_SHIP_ANIM]       ; the flame: 3 frames of 4 ticks, looping
    iadd  R0, 1
    mov   R1, R0
    ige   R1, 12
    jf    R1, .anim_ok
    mov   R0, 0
.anim_ok:
    mov   [VAR_SHIP_ANIM], R0
    mov   R0, [VAR_SHIP_CD]
    jf    R0, .cooled
    isub  R0, 1
    mov   [VAR_SHIP_CD], R0
.cooled:
    jt    R0, .protect              ; the gun is still cooling down
    HELD  R0, INP_GamepadButtonA    ; held, not pressed: holding A is autofire
    jf    R0, .protect
    mov   R0, R2                    ; the shot leaves from the nose, 24 pixels ahead
    fadd  R0, 24.0
    mov   R1, R3
    call  _fire_shot                ; (when the pool is full there is no shot, but ...)
    mov   R0, FIRE_DELAY
    mov   [VAR_SHIP_CD], R0
    SFX   SND_SHOOT, 0.35           ; ... the sound and the cooldown happen anyway
.protect:
    mov   R0, [VAR_SHIP_PROT]
    jf    R0, .done
    isub  R0, 1
    mov   [VAR_SHIP_PROT], R0
.done:
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; _ship_draw: three flame frames of 4 ticks. While protected the ship is drawn only when
; (protection / 4) is even: it blinks. Preserves all registers.
; ---------------------------------------------------------------------------
_ship_draw:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    idiv  R0, 4
    and   R0, 1
    jt    R0, .done                 ; an odd group of 4 frames: hidden (0 is always shown)
    mov   R0, [VAR_SHIP_ANIM]
    idiv  R0, 4
    iadd  R0, REG_SHIP0
    out   GPU_SelectedRegion, R0
    mov   R0, [VAR_SHIP_X]
    call  _to_screen
    mov   R1, [VAR_SHIP_Y]
    cfi   R1
    DRAW  R0, R1
.done:
    POPALL R0, R1, R2
    ret

; enemies.asm: the waves, the tanks, the drones, and drawing them
; ---------------------------------------------------------------------------
; Drones and tanks share the record E_SIZE words long (defs.inc) and have a pool each:
; TANKS .. TANKS_END and DRONES .. DRONES_END. An enemy is the ADDRESS of its record,
; so a field is  mov R2, [R5+E_X]  with R5 the address. What differs between the two
; kinds that the common code needs (size, points, regions) is a descriptor in ROM
; (_kind_drone, _kind_tank in data.asm). Positions are floats.
; ---------------------------------------------------------------------------

; ---------------------------------------------------------------------------
; _spawn_waves: launch every wave that is due. A wave is  x, kind, count, y, gap  and the
; table is sorted by x, so only the next one is ever looked at (VAR_WAVEPTR points at it):
; it is due when camera + 640 + 60 >= x. An x of -1 ends the table. Several waves can
; launch in one frame. Preserves all registers.
; ---------------------------------------------------------------------------
_spawn_waves:
    PUSHALL R0, R1, R5
    mov   R5, [VAR_WAVEPTR]
.next:
    mov   R0, [R5]                  ; x
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                 ; the end marker
    cif   R0
    mov   R1, [VAR_CAMERA]
    fadd  R1, 640.0
    fadd  R1, 60.0                  ; 60 pixels beyond the right edge of the screen
    fge   R1, R0
    jf    R1, .done                 ; not yet: neither is anything after it
    call  _launch_wave
    iadd  R5, WAVE_SIZE
    jmp   .next
.done:
    mov   [VAR_WAVEPTR], R5
    POPALL R0, R1, R5
    ret

; _launch_wave: R5 = the wave. The first enemy is at x, the next ones `gap` pixels further
; right, all at height y; when the pool has no free slot the rest of the wave is skipped.
; Preserves all registers.
_launch_wave:
    PUSHALL R0, R1, R2, R3, R4, R6, R7
    mov   R6, DRONES
    mov   R7, DRONES_END
    mov   R4, [R5+1]                ; kind
    ieq   R4, KIND_TANK
    jf    R4, .pool
    mov   R6, TANKS
    mov   R7, TANKS_END
.pool:
    mov   R3, 0                     ; R3 = i, the enemy of the wave being launched
.enemy:
    mov   R0, R3
    mov   R1, [R5+2]
    ige   R0, R1                    ; count reached?
    jt    R0, .done
    call  _acquire
    jf    R0, .done                 ; no free slot: the rest of the wave is lost
    mov   R1, [R5+4]                ; x = wave x + i * gap  (integers, then a float)
    imul  R1, R3
    mov   R2, [R5]
    iadd  R1, R2
    cif   R1
    mov   R2, [R5+3]
    cif   R2                        ; y
    mov   R4, [R5+1]
    jt    R4, .tank
    call  _spawn_drone
    jmp   .launched
.tank:
    call  _spawn_tank
.launched:
    iadd  R3, 1
    jmp   .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R6, R7
    ret

; _acquire: R6 = first record of a pool, R7 = its end -> R0 = a free record, or 0.
; Preserves all but R0.
_acquire:
    push  R1
    mov   R0, R6
.search:
    mov   R1, [R0+E_ON]
    jf    R1, .found
    iadd  R0, E_SIZE
    mov   R1, R0
    ilt   R1, R7
    jt    R1, .search
    mov   R0, 0
.found:
    pop   R1
    ret

; _spawn_drone: R0 = a free record, R1 = x, R2 = y (floats). 2 hit points; it weaves
; around y, and the phase of its sine starts at x * 0.02 so that neighbours in a line
; are out of step. (The animation counter is not touched: a slot keeps counting.)
; Preserves all registers.
_spawn_drone:
    PUSHALL R3
    mov   R3, 1
    mov   [R0+E_ON], R3
    mov   [R0+E_X], R1
    mov   [R0+E_Y], R2
    mov   [R0+E_A], R2              ; the height it weaves around
    mov   R3, 2
    mov   [R0+E_HP], R3
    mov   R3, 0
    mov   [R0+E_FLASH], R3
    mov   R3, R1
    fmul  R3, 0.02
    mov   [R0+E_B], R3
    POPALL R3
    ret

; _spawn_tank: R0 = a free record, R1 = x (float). 5 hit points, and the gun reloads
; for 60 frames before its first shot. Preserves all registers.
_spawn_tank:
    PUSHALL R3
    mov   R3, 1
    mov   [R0+E_ON], R3
    mov   [R0+E_X], R1
    mov   [R0+E_Y], R2              ; (a tank's y from the wave is ignored: _update_tanks sets it)
    mov   R3, 5
    mov   [R0+E_HP], R3
    mov   R3, 0
    mov   [R0+E_FLASH], R3
    mov   R3, 60
    mov   [R0+E_A], R3              ; the reload counter
    POPALL R3
    ret

; ---------------------------------------------------------------------------
; _update_drones: tint counts down, the sine phase grows by 0.07 BEFORE it is used,
;   x -= 1.2,   y = base + 32 * sin(phase)
; and it dies silently 40 pixels left of the camera. Preserves all registers.
; ---------------------------------------------------------------------------
_update_drones:
    PUSHALL R0, R1, R2, R5
    mov   R5, DRONES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_B]              ; phase += 0.07
    fadd  R0, 0.07
    mov   [R5+E_B], R0
    sin   R0                        ; the CPU's SIN: one instruction, radians
    fmul  R0, 32.0                  ; 32 pixels of amplitude
    mov   R1, [R5+E_A]
    fadd  R1, R0
    mov   [R5+E_Y], R1
    mov   R0, [R5+E_X]
    fadd  R0, -1.2
    mov   [R5+E_X], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 12 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, DRONE_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R1, [VAR_CAMERA]
    fsub  R1, 40.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, DRONES_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret

; ---------------------------------------------------------------------------
; _update_tanks: x -= 0.4, and its y comes from the MAP every frame: it stands on the
; ground and follows it. Then the gun: the reload counts down to 0 and, when the ship is
; alive, more than 100 pixels ahead of the tank and the tank is on the screen, it fires
; (_tank_fire) and reloads for 100 frames. Dies silently 60 pixels left of the camera.
; Preserves all registers.
; ---------------------------------------------------------------------------
_update_tanks:
    PUSHALL R0, R1, R2, R5
    mov   R5, TANKS
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_X]
    fadd  R0, -0.4
    mov   [R5+E_X], R0
    mov   R1, R0                    ; the column under it: (int)x / 40
    cfi   R1
    idiv  R1, TILE
    mov   R0, R1
    call  _ground_top               ; a scan down that column of the tile map
    fsub  R0, 15.0                  ; its half height: it stands ON the ground
    mov   [R5+E_Y], R0
    mov   R1, [R5+E_ANIM]           ; 2 frames of 10 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, TANK_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R0, [R5+E_A]              ; the reload counter
    jf    R0, .reloaded
    isub  R0, 1
    mov   [R5+E_A], R0
.reloaded:
    jt    R0, .leave
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, [VAR_SHIP_X]
    fsub  R0, R1
    fgt   R0, 100.0                 ; more than 100 pixels ahead of it
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, 0.0
    call  _sees                     ; and on the screen
    jf    R0, .leave
    call  _tank_fire
    mov   R0, 100
    mov   [R5+E_A], R0
.leave:
    mov   R0, [R5+E_X]
    mov   R1, [VAR_CAMERA]
    fsub  R1, 60.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, TANKS_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret

; ---------------------------------------------------------------------------
; _tank_fire: R5 = the tank. Aim at the ship: the vector from the tank to the ship is
; (dx, dy); divided by its length (a square root, taken as a power of 0.5 because the
; CPU has POW and no SQRT) it has length 1, and times 2.5 it is the shot's speed in
; pixels per frame. The shot appears 14 pixels above the tank's center. Preserves all registers.
; ---------------------------------------------------------------------------
_tank_fire:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [VAR_SHIP_X]
    mov   R3, [R5+E_X]
    fsub  R2, R3                    ; R2 = dx
    mov   R3, [VAR_SHIP_Y]
    mov   R4, [R5+E_Y]
    fsub  R3, R4                    ; R3 = dy
    mov   R0, R2
    fmul  R0, R2
    mov   R1, R3
    fmul  R1, R3
    fadd  R0, R1                    ; dx*dx + dy*dy
    mov   R1, 0.5
    pow   R0, R1                    ; the length
    fdiv  R2, R0                    ; the unit vector ...
    fdiv  R3, R0
    fmul  R2, 2.5                   ; ... times the shot speed
    fmul  R3, 2.5
    mov   R0, [R5+E_X]
    mov   R1, R4
    fsub  R1, 14.0
    call  _fire_eshot
    POPALL R0, R1, R2, R3, R4
    ret

; ---------------------------------------------------------------------------
; _draw_enemies: tanks first, then drones. Only the ones whose box (plus 4 pixels) touches
; the screen. A hit enemy is drawn with a red multiply colour for 4 frames.
; ---------------------------------------------------------------------------
_draw_enemies:
    PUSHALL R8, R9, R10
    mov   R8, TANKS
    mov   R9, TANKS_END
    mov   R10, _kind_tank
    call  _draw_pool
    mov   R8, DRONES
    mov   R9, DRONES_END
    mov   R10, _kind_drone
    call  _draw_pool
    POPALL R8, R9, R10
    ret

; _draw_pool: R8 = first record, R9 = end, R10 = the kind descriptor. Preserves all registers.
_draw_pool:
    PUSHALL R0, R1, R2, R3, R8
.next:
    mov   R0, [R8+E_ON]
    jf    R0, .skip
    mov   R0, [R8+E_X]
    mov   R1, [R10+K_HALFW]
    fadd  R1, 4.0
    call  _sees
    jf    R0, .skip
    mov   R0, [R8+E_ANIM]           ; frame = region + anim / ticks-per-frame
    mov   R1, [R10+K_TICKS]
    idiv  R0, R1
    mov   R1, [R10+K_REGION]
    iadd  R0, R1
    out   GPU_SelectedRegion, R0
    mov   R0, [R8+E_X]
    call  _to_screen
    mov   R2, R0                    ; (TINT uses R0 as a scratch register)
    mov   R1, [R8+E_Y]
    cfi   R1
    mov   R3, [R8+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; the multiply colour stays set until we reset it
.draw:
    DRAW  R2, R1
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R8, E_SIZE
    mov   R0, R8
    ilt   R0, R9
    jt    R0, .next
    POPALL R0, R1, R2, R3, R8
    ret

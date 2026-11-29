; ship.asm: the ship's routines. Included at the END of main.asm (it holds code).

; ---------------------------------------------------------------------------
; _ship_init: define the regions and put the ship in the middle
;   in: nothing.  out: nothing.  Clobbers R0.
; ---------------------------------------------------------------------------
_ship_init:
    SELECT_TEXTURE TEX_SHIP
    DEFINE_REGION REGION_PLAIN, 0,  0, 31, 31, 16, 16
    DEFINE_REGION REGION_FLAME, 32, 0, 63, 31, 16, 16
    mov   R0, 320
    mov   [VAR_X], R0
    mov   R0, 180
    mov   [VAR_Y], R0
    ret

; ---------------------------------------------------------------------------
; _ship_update: read gamepad 0, move the ship, play a beep on A
;   in: nothing.  out: nothing.  Preserves every register except R0.
; ---------------------------------------------------------------------------
_ship_update:
    push  R5
    push  R6
    SELECT_PAD 0
    mov   R5, [VAR_X]
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0
    jf    R0, _ship_update_no_left
    isub  R5, SPEED
_ship_update_no_left:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _ship_update_no_right
    iadd  R5, SPEED
_ship_update_no_right:
    in    R0, INP_GamepadUp
    igt   R0, 0
    jf    R0, _ship_update_no_up
    isub  R6, SPEED
_ship_update_no_up:
    in    R0, INP_GamepadDown
    igt   R0, 0
    jf    R0, _ship_update_no_down
    iadd  R6, SPEED
_ship_update_no_down:

    imax  R5, MIN_X
    imin  R5, MAX_X
    imax  R6, MIN_Y
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    in    R0, INP_GamepadButtonA    ; 1 only on the frame A goes down
    ieq   R0, 1
    jf    R0, _ship_update_done
    out   SPU_SelectedChannel, 0
    out   SPU_ChannelAssignedSound, SND_BEEP
    out   SPU_Command, SPUCommand_PlaySelectedChannel
_ship_update_done:
    pop   R6
    pop   R5
    ret

; ---------------------------------------------------------------------------
; _ship_draw: draw the ship (with its flame while Up is held)
;   in: nothing.  out: nothing.  Preserves every register except R0.
; ---------------------------------------------------------------------------
_ship_draw:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHIP
    in    R2, INP_GamepadUp
    igt   R2, 0                     ; 0 = REGION_PLAIN, 1 = REGION_FLAME
    out   GPU_SelectedRegion, R2
    mov   R1, [VAR_X]
    mov   R2, [VAR_Y]
    DRAW  R1, R2
    pop   R2
    pop   R1
    ret

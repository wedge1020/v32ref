; gap.asm: a stand-in for a translated cartridge (v32sim chapter 16).
;
; A translator (GBtoV32, NEStoV32, ...) turns another machine's program into Vircon32 code, one
; block of Vircon32 code per block of guest code, and names each block after the guest address it
; came from: _b<bank>_<address>. What it cannot translate yet it replaces with a call to a trap
; routine, and it writes a .v32trace.meta file that names those routines and the RAM words worth
; reading when a trap fires.
;
; This program does the same by hand. The "guest" counts frames in RAM[0x100]. Its main loop is
; guest block 0:0150; when A is pressed it goes to guest block 0:0160, which holds opcode DD, an
; opcode the "translator" could not handle. That block stores the guest address of the opcode in
; RAM[0x101] and calls _trap_unknown_op, which waits for ever, as a translator's trap routine does.

%define GUEST_FRAMES 0x100
%define TRAP_PC      0x101

_main:
    mov   R6, GUEST_FRAMES
    mov   R0, 0
    mov   [R6], R0

_b0_0150:                           ; guest block 0:0150, the main loop
    mov   R0, [R6]
    iadd  R0, 1
    mov   [R6], R0
    in    R1, INP_GamepadButtonA
    igt   R1, 0
    jt    R1, _b0_0160
    wait
    jmp   _b0_0150

_b0_0160:                           ; guest block 0:0160: opcode DD at 0:0163, no translation
    mov   R0, 0x0163
    mov   [TRAP_PC], R0
    call  _trap_unknown_op
    jmp   _b0_0150

_trap_unknown_op:                   ; runtime code: a trap routine
    wait
    jmp   _trap_unknown_op

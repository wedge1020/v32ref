; selfpatch-rom.asm: the same module left in the cartridge, where it cannot patch itself (a demonstration of the failure)
%title   "Ch16: patching ROM"
%version 1.0

_main:
    mov   R2, 0
    call  _direction                ; R2 = the encoded iadd
    mov   R0, 100
    mov   R1, 3
    call  _walk                     ; tries to overwrite an instruction in the cartridge
_idle:
    wait
    jmp   _idle

%include "walk.asm"

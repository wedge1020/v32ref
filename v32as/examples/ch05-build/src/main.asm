; main.asm: the build-pipeline demo. Fly the ship with the d-pad, A beeps.
;
; The project layout (see chapter 5):
;   src/     sources            assets/  PNG and WAV files
;   obj/     build products     bin/     the finished cartridge
%include "../../lib/hw.inc"
%include "resources.inc"            ; %title, %version, %texture, %sound
%include "defs.inc"

_main:
    call  _ship_init

_frame:
    call  _ship_update
    CLEAR COLOR_DARKBLUE
    call  _ship_draw
    wait
    jmp   _frame

%include "ship.asm"

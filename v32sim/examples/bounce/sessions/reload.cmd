# chapter 8: undo a patch by loading the cartridge again
asm @0x2000004D ige R0, 8
x/D 0x2000004D 1
load cart:bin/bounce.v32
x/D 0x2000004D 1
quit

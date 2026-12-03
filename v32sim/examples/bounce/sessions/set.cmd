# chapter 8: set registers, memory and ports
run 30
x/d 0x00000000 4
set 0x00000000=500
set 0x00000002=-5
x/d 0x00000000 4
run 1
x/d 0x00000000 2
set R4=0x00000007
print R4
asm -x iadd R4, 3
print/d R4
asm -x mov R5, [0x00000000]
print/d R5
print GPU_ClearColor
set GPU_ClearColor=0xFF0000FF
print GPU_ClearColor
run 1
print GPU_ClearColor
set IP=0x20000000
quit

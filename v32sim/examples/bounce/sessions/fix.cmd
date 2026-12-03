# chapter 8: fix the bug of chapter 5 without rebuilding
x/D 0x2000004D 1
asm @0x2000004D ige R0, 8
x/D 0x2000004D 1
label 0x00000014 bounces
watch bounces != 0 changed
continue
print/d TIM_FrameCounter
print/d bounces
until "BOUNCES 1$"
console
quit

# chapter 8: save the machine, run on, go back
run 30
x/d 0x00000000 4
save at30.sav
run 60
x/d 0x00000000 4
save at90.sav
restore at30.sav
x/d 0x00000000 4
print/d TIM_FrameCounter
quit

# chapter 5: a condition that is already true
run 28
print/d ram:0x0
watch 0x00000000 > 200 past
continue
print/d ram:0x0
print/d TIM_FrameCounter
quit

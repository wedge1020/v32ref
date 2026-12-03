# chapter 5: a watchpoint on a port
watch TIM_FrameCounter == 100 f100
continue
print/d ram:0x0
quit

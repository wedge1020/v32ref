# chapter 5: edge-triggered and signed watchpoints
label 0x00000002 dx
watch dx < 0 left
watch/d dx < 0 sleft
watch
continue
print/d TIM_FrameCounter
continue
print/d TIM_FrameCounter
print/d dx
continue
print/d TIM_FrameCounter
quit

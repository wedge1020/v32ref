# chapter 5: how stops interact
break _count_bounce
watch TIM_FrameCounter == 50 f50
run 200
print/d TIM_FrameCounter
unwatch f50
run 200
print/d TIM_FrameCounter
unbreak 0
tbreak _frame
continue
break _move_ball
next
next
continue
quit

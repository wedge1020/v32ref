# stop where the program is about to print its exception, and look at the callers
break cs_panic_s0
continue
bt
frame 3
locals l_door
up
locals l_side
locals l_room
quit

# chapter 4: a display list, and a gamepad pressed by hand
label 0x00000002 presses
display/d presses
display/d INP_GamepadButtonA
break _count_presses
continue
gamepad 0 a
continue
gamepad 0 connect
gamepad 0 a
continue
continue
gamepad 0 a
continue
undisplay 1
continue
console
quit

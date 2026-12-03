# chapter 10: press A twice from a script, with the gamepad command
label 0x00000002 presses
gamepad 0 connect
run 10
gamepad 0 a
run 3
gamepad 0 a
run 10
gamepad 0 a
run 1
gamepad 0 a
run 10
print/d presses
expect presses == 2

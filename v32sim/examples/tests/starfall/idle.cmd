# A ship that does nothing loses its three lives, and the end screen comes up.
label 0x00000000 state
label 0x00000004 lives
label 0x00000006 won
run 1100
expect state == 2
expect lives == 0
expect won == 0

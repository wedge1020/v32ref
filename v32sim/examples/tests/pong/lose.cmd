# A player who leaves the paddle at the top loses 0 to 7 to the computer.
label 0x00000007 state
label 0x00000009 winner
label 0x0000000B score_left
label 0x0000000C score_right
run 2000
expect state == 4
expect winner == 2
expect score_left == 0
expect score_right == 7

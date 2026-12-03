# Run after eat.cmd with the same card: the best score is read back at start-up.
label 0x0000000A state
label 0x0000000E best
run 5
expect state == 0
expect best == 10

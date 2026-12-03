# Two players, each moving a paddle (run with --input and --input2, see run-tests.sh).
label 0x00000000 left_y
label 0x00000001 right_y
label 0x00000007 state
label 0x0000000D players
run 60
expect players == 2
expect state == 1
expect left_y == 28
expect right_y == 268

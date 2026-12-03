# One turn up at the right moment eats the first food, then the snake hits the top wall.
# The score is the new best, and it is saved on the memory card.
label 0x0000000A state
label 0x0000000C eaten
label 0x0000000D score
label 0x0000000E best
run 30
expect state == 1
run 100
expect eaten == 1
expect score == 10
expect best == 10
expect state == 2

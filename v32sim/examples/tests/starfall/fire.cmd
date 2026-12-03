# Holding A from frame 60: enemies are shot down, the ship survives, and the GPU
# never runs out of pixels.
label 0x00000000 state
label 0x00000003 score
label 0x00000004 lives
run 400
expect state == 1
expect score > 0
expect lives == 3
expect stats gpu.dropped.max == 0

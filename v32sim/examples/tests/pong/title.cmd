# Pong's title screen: one player is chosen, and nothing moves until START.
label 0x00000007 state
label 0x0000000D players
run 20
expect state == 0
expect players == 1
expect console "> 1 PLAYER <"

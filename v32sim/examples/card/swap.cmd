# Chapter 15: put a card in while Snake runs, then play one game. Run with no -M:
#   v32sim -q --fast --input='START@10,UP@22-24' ../../../v32as/examples/snake/bin/snake.v32 < swap.cmd
label 0x0000000A state
label 0x0000000D score
label 0x0000000E best
label 0x30000000 card
label 0x30000014 card_best
run 5
print/d best
load memc:swap.memc
print/s &card
print/d card_best
run 125
print/d state
print/d score
print/d best
print/d card_best

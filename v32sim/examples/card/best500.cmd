# Chapter 15: turn Snake's card (after one game, best score 10) into one with a best score of 500.
#   v32sim -q --fast -M best500.memc ../../../v32as/examples/snake/bin/snake.v32 < best500.cmd
label 0x30000000 card
label 0x30000014 card_best
run 1
print/s &card
print/d card_best
set 0x30000014=500
run 1
print/d card_best

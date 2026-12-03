# chapter 9: two seconds of tally, checked
label 0x00000001 seconds
run 122
print/d seconds
expect seconds == 2
expect console "TIME    2"
quit

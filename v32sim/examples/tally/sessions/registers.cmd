# chapter 4: the registers, and one value in several formats
break _count_presses
run 60
print reg
print SP
print [SP]
print/d R1
print/x R1
print/b R1
print/u R1
set R6=-5
print R6
print/d R6
print/u R6
set R5=0x3FC00000
print/f R5
print/d R5
quit

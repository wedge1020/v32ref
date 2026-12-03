# chapter 4: RAM words, ports, labels, x
run 120
print 0x1
print 0x00000001
print ram:0x1
print/d ram:0x1
label 0x00000000 frames
label 0x00000001 seconds
label 0x00000002 presses
print/d seconds
x/d frames 3
print/d &presses
x/D _count_time 6
x/X _text_time 4
quit

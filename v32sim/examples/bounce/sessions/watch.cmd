# chapter 5: stop when BOUNCES changes
label 0x00000014 bounces
watch bounces != 0 changed
continue
print/d bounces
print R2
print/d ram:0x15
x/D _record_trail 6
quit

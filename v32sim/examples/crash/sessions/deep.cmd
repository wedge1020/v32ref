# chapter 6: catch a runaway recursion before the stack overflows
watch SP < 0x003FFF00 deep
continue
print/d R0
print [SP]
x/X 0x003FFEFF 6
unwatch deep
continue
print/d R0
print SP
quit

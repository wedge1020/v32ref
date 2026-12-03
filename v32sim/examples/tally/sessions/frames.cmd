# chapter 3: whole frames at a time, a one-shot breakpoint, a picture
run 90
print/d ram:0x0
print/d ram:0x1
tbreak _count_time
break
continue
run 30
screenshot obj/tally.png
quit

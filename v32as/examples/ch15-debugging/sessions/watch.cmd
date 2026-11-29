# a watchpoint: stop the moment the word at address 1 (VAR_COUNT) becomes 5
break _main
continue
watch 0x00000001 = 5
continue
print/d R1
print/d ram:0x1
quit

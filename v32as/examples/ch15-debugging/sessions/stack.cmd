# what does SP look like at the start of main, inside the routine and at the way out?
break _main
break _find
break _find_found
continue
print SP
continue
print SP
continue
print SP
# step over "mov R0, R2": the next instruction is the early "ret"
step
print [SP]
step
print IP
quit

# the loop label is reached once per cell: R1 should count 0, 1, 2 ...
break _cells
continue
print/d R1
run 3
print/d R1
print IP
quit

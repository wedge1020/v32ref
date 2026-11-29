# a first tour: a label, a source line, stepping, registers and memory
label 0x00000000 result
label 0x00000001 count
break _sum_to
break sum.asm:35
continue
print/d R0
continue
print/d R1
print/d R2
x/d result 2
tbreak _show
unbreak 1
continue
print/d result
quit

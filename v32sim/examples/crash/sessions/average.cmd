# chapter 6: what the CPU leaves behind after an error
continue
print R0
print R1
print R2
print/D R2
print R3
print SP
break 0x2000001A
until "V32ERR"
console
x/X 0x003FFFE0 6
quit

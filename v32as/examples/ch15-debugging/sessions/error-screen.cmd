# a CPU error stops v32sim at the start of the BIOS error handler: read what the CPU left in R0-R3
continue
print R0
print R1
print R2
print R3
print/D R2
# the handler is CALL (2 words), WAIT, HLT: stop at the WAIT, when its screen is drawn
break 0x10000002
continue
screenshot obj/error-screen.png
quit

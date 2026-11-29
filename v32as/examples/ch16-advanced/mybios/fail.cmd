# a CPU error stops v32sim at the error vector; let the BIOS handler run to its WAIT, then look
continue
break 0x10000002
continue
print/d ram:0x0
print ram:0x1
screenshot obj/bios-fail.png
quit

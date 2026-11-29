# a CPU error stops v32sim at the BIOS error vector; let error_handler() run, then look
continue
break 0x10000002
continue
print/d ram:0x3
screenshot obj/bios-fail.png
quit

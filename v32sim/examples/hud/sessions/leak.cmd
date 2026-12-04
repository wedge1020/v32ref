# leak.cmd: stop when the heap pointer (RAM word 0) passes 0x200, then ask who allocated
label 0x00000000 heap_top
watch heap_top > 0x00000200 grown
continue
bt
frame 2
list
quit

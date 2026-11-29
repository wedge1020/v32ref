# _walk rewrites the word at 0x200A (its `iadd R0, R1`) before every use: look at it going right, then going left
break _draw
continue
x/D 0x0000200A 1
unbreak 0
watch 0x00000001 = 1
continue
tbreak _draw
continue
tbreak _draw
continue
x/D 0x0000200A 1
quit

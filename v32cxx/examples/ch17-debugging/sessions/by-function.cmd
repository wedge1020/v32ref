# break on a method by its C name, step by source line, watch a global change
break Rect__area__void
continue
next
next
print/d result
continue
bt
unbreak 0
watch grandTotal != 0
continue
print/d grandTotal
quit

# one call of Hurt, by the method's C name: step, look at the object, go back
break Monster_Hurt_s0
continue
next
locals l_damage
locals self
x/d 0x0010000D 3
finish
next
print/d Program_s_total
unbreak 0
watch Program_s_total != 10
continue
bt
quit

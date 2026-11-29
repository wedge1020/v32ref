# let the machine find the culprit: stop the moment R1 jumps above 5
break _main
continue
watch/d R1 > 5
continue
print/d R1
print IP
quit

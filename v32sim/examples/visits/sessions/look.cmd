# Chapter 15: the v32dev mailbox before and after the program opens its channels.
#   v32sim -q --fast -M card.memc --v32dev-host=0=serial:stdio,in=typed.txt --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 < sessions/look.cmd
dev
run 10
dev
mailbox 0
mailbox 1

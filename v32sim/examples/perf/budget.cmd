# Chapter 13: the frame counters in a session. Run from v32as/examples/scroller:
#   v32sim -q --fast -C ../../../v32sim/examples/perf/budget.cmd --input='START@30,A@60-1190' bin/scroller.v32
# The first 300 frames (title, then play), the counters; then 60 frames of play alone.
run 300
stats
stats regions 3
stats reset
run 60
expect stats gpu.dropped.max == 0
expect stats cpu.cycles.p95 < 25000
expect stats gpu.draws.mean > 60

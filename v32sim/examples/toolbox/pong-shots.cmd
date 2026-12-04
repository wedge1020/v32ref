# pong-shots.cmd: pong.script as v32sim commands (tools/vprof2cmd.py), with screenshots at frames 290 and 420
gamepad 0 connect
run 290
screenshot out/sim290.png
run 10
gamepad 0 start
run 4
gamepad 0 start
run 26
gamepad 0 up
run 50
gamepad 0 up
run 40
screenshot out/sim420.png
quit

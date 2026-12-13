' move.bas -- chapter 3: text that the d-pad of gamepad 1 moves, drawn afresh every frame.
'$TITLE: 'Hello, mover'
'$VERSION: '1.0'
CONST SPEED = 4                     ' pixels per frame
CONST MAXX = 520, MAXY = 340        ' 640 - 12 letters of 10 pixels; 360 - one 20-pixel row
x = 260: y = 170
DO
    IF PAD(0) THEN x = x - SPEED    ' PAD(button) is -1 while the button is held: 0 left, 1 right,
    IF PAD(1) THEN x = x + SPEED    ' 2 up, 3 down
    IF PAD(2) THEN y = y - SPEED
    IF PAD(3) THEN y = y + SPEED
    IF x < 0 THEN x = 0
    IF x > MAXX THEN x = MAXX
    IF y < 0 THEN y = 0
    IF y > MAXY THEN y = MAXY
    CLS
    DRAWTEXT (x, y), "HELLO, WORLD"
    VSYNC                           ' show this frame and wait for the next
LOOP

' pads.bas -- chapter 8: the four gamepads. Each row is one gamepad: a button lights while it is
' held (PAD), flashes white on the frame it goes down (PADPRESSED), and its bar grows while it is
' held (PADHELD). Under them, a square that one gamepad's d-pad moves, and the presses counted.
'$TITLE: 'Gamepads'
DEFINT A-Z

CONST PORTS = 4, BUTTONS = 11
DIM SHARED label$(BUTTONS - 1), presses(BUTTONS - 1)
FOR b = 0 TO BUTTONS - 1: READ label$(b): NEXT
DATA "LEFT", "RIGHT", "UP", "DOWN", "A", "B", "X", "Y", "L", "R", "START"

DIM SHARED colOff, colOn, colFlash, colBar
colOff = RGB(50, 55, 70)
colOn = RGB(80, 200, 120)
colFlash = RGB(255, 255, 255)
colBar = RGB(255, 190, 60)

x = 320: y = 300
DO
    ' gamepad 1 (port 0) moves the square; PAD is -1 while held, so a difference is -1, 0 or 1
    x = x + 3 * (PAD(0) - PAD(1))
    y = y + 3 * (PAD(2) - PAD(3))
    FOR b = 0 TO BUTTONS - 1
        IF PADPRESSED(b) THEN presses(b) = presses(b) + 1
    NEXT

    CLS
    FOR port = 0 TO PORTS - 1
        top = 10 + port * 56
        DRAWTEXT (6, top + 12), "PAD" + STR$(port + 1), 1
        FOR b = 0 TO BUTTONS - 1
            bx = 70 + b * 51
            c = colOff
            IF PAD(b, port) THEN c = colOn
            IF PADPRESSED(b, port) THEN c = colFlash
            LINE (bx, top)-(bx + 47, top + 30), c, BF
            DRAWTEXT (bx + 24 - LEN(label$(b)) * 4, top + 8), label$(b), .8
            held = PADHELD(b, port)                 ' frames held: 0 when it is up
            IF held > 0 THEN LINE (bx, top + 34)-(bx + held MOD 48, top + 39), colBar, BF
        NEXT
    NEXT
    LINE (x - 8, y - 8)-(x + 8, y + 8), colOn, BF
    t$ = "A PRESSED" + STR$(presses(4)) + " TIMES   START" + STR$(presses(10))
    DRAWTEXT (10, 238), t$, 1
    VSYNC
LOOP

' pong1.bas -- step 1 of chapter 10: the court and two paddles.
' Gamepad 1 moves the left paddle, gamepad 2 the right one.
'$TITLE: 'Pong step 1'

CONST WALLH = 12, FIELDTOP = 12, FIELDBOTTOM = 348
CONST MIDX = 320, MIDY = 180
CONST PADDLEW = 12, PADDLEH = 72, PADDLEMARGIN = 28, PADDLESPEED = 6
CONST BUP = 2, BDOWN = 3

CONST SHEET = TEXTURE("assets/pong.png")
CONST SPPADDLE = 0, SPNET = 2
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)     ' placed by its centre
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)                ' placed by its top left corner

DIM SHARED leftY AS SINGLE, rightY AS SINGLE
leftY = MIDY: rightY = MIDY

COLOR , RGB(12, 16, 32)
DO
    ' update: read the pads and move the paddles
    leftY = MovePaddle!(leftY, 0)
    rightY = MovePaddle!(rightY, 1)

    ' draw: clear, then the court, then the paddles
    CLS
    LINE (0, 0)-(639, WALLH - 1), RGB(70, 90, 150), BF
    LINE (0, FIELDBOTTOM)-(639, 359), RGB(70, 90, 150), BF
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        SPRITE SPNET, (MIDX - 2, y), , , , RGB(60, 72, 110)
    NEXT
    SPRITE SPPADDLE, (PADDLEMARGIN + PADDLEW \ 2, leftY), , , , RGB(120, 210, 255)
    SPRITE SPPADDLE, (640 - PADDLEMARGIN - PADDLEW \ 2, rightY), , , , RGB(255, 170, 90)
    VSYNC
LOOP

' the new height of a paddle at y, moved by the d-pad of gamepad g, kept between the walls
FUNCTION MovePaddle! (y!, g)
    ny! = y! + (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED     ' PAD is -1 while held
    IF ny! < FIELDTOP + PADDLEH \ 2 THEN ny! = FIELDTOP + PADDLEH \ 2
    IF ny! > FIELDBOTTOM - PADDLEH \ 2 THEN ny! = FIELDBOTTOM - PADDLEH \ 2
    MovePaddle! = ny!
END FUNCTION

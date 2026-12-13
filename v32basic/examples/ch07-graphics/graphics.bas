' graphics.bas -- chapter 7: a texture cut into sprites, and every way SPRITE can draw one, beside
' the shapes and the text. Nothing moves but the turning sprites.
'$TITLE: 'Graphics'
DEFINT A-Z

CONST SHEET = TEXTURE("assets/snake.png")   ' 128 x 64: white shapes, and a red apple

' sprite numbers are yours to choose, 0 to 4095
CONST SPHEAD = 1, SPBODY = 2, SPAPPLE = 3, SPCORNER = 4
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)     ' the hotspot in the middle: it turns about it
SPRITEDEF SPBODY, SHEET, (24, 0)-(43, 19), (10, 10)
SPRITEDEF SPAPPLE, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPCORNER, SHEET, (0, 0)-(19, 19)             ' the same picture, hotspot (0, 0): its top left

DIM SHARED white, gold, sky
white = RGB(255, 255, 255)
gold = RGB(255, 210, 80)
sky = RGB(70, 150, 255)
COLOR , RGB(24, 28, 40)             ' the background colour that CLS paints

DO
    angle! = FRAMES * .03           ' radians: a full turn every 3.5 seconds
    CLS

    ' shapes
    LINE (20, 20)-(140, 80), sky, B                   ' a box
    LINE (30, 30)-(130, 70), RGBA(255, 80, 80, 128), BF   ' a filled box, half transparent
    LINE (20, 100)-(140, 140), gold                   ' a line
    CIRCLE (80, 200), 40, sky
    FOR i = 0 TO 120 STEP 4: PSET (20 + i, 280), RGB(i * 2, 255 - i * 2, 160): NEXT

    ' sprites: plain, scaled, mirrored, turned, tinted, translucent
    SPRITE SPAPPLE, (220, 50)
    SPRITE SPAPPLE, (300, 50), 3                     ' three times as big, both ways
    SPRITE SPAPPLE, (380, 50), 3, 1                  ' wide
    SPRITE SPHEAD, (460, 50), 2                      ' facing right ...
    SPRITE SPHEAD, (540, 50), -2, 2                  ' ... and mirrored left to right
    SPRITE SPHEAD, (220, 150), 2, , angle!           ' turned about its middle
    SPRITE SPCORNER, (300, 130), 2, , angle!         ' turned about its top left corner
    PSET (300, 130), gold                            ' (the hotspot)
    FOR i = 0 TO 5                                   ' one white picture, six colours
        SPRITE SPBODY, (380 + i * 30, 150), 1.4, , , RGB(40 * i, 255 - 30 * i, 120 + 20 * i)
    NEXT
    SPRITE SPHEAD, (460, 230), 4, , , RGBA(255, 255, 255, 90 + 80 * SIN(angle!))   ' fading in and out

    ' text in the console's font: 10 x 20 a character, any scale, any colour
    DRAWTEXT (200, 280), "DRAWTEXT", 1
    DRAWTEXT (300, 270), "BIG", 2, gold
    DRAWTEXT (380, 300), "ANY COLOUR", 1, sky
    LOCATE 24, 2: PRINT "frame"; FRAMES;
    VSYNC
LOOP

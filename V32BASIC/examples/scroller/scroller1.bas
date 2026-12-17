' scroller1.bas -- step 1 of chapter 12: the camera, the parallax backdrop and the ground.
'
' The camera is a number: the world x of the screen's left edge. It moves right at the level's speed,
' two backdrop layers slide at a fraction of it (the stars barely, the mountains a little more), and the
' ground is drawn from the tile map, only the columns that are on the screen. At the end of the world
' (x = 3360) the camera starts again, so that you can watch the layers repeat.
'$TITLE: 'scroller1'
DEFINT A-Z

'$INCLUDE: 'assets/layout.bi'

' ------------------------------------------------------------------------------------- constants

CONST WORLDW = MAPCOLS * TILE       ' 4000 pixels: the world is wider than the screen
CONST CAMERAEND = WORLDW - 640      ' 3360: the last position of the camera
CONST SCROLLSPEED! = 1.5            ' world pixels per frame (level 1)

CONST LAYERW = 640                  ' both backdrop pictures are as wide as the screen
CONST STARSTOP = 0, MOUNTAINSTOP = 220
CONST STARSFACTOR! = .1             ' of the camera's movement: far away
CONST MOUNTAINSFACTOR! = .35        ' nearer

' ------------------------------------------------------------------------------------- the world

' the map: a tile code for each row and column (0 empty, then the sprite of the tile: RGRASS, RDIRT,
' RROCK), and the top of the ground in each column (step 2 uses it)
DIM SHARED tiles(MAPROWS - 1, MAPCOLS - 1), groundTop(MAPCOLS - 1)
DIM SHARED camera AS SINGLE         ' the world x of the screen's left edge

LoadMap
DO
    camera = camera + SCROLLSPEED
    IF camera >= CAMERAEND THEN camera = 0
    CLS
    DrawBackdrop camera
    DrawGround
    DRAWTEXT (10, 6), "CAMERA " + RIGHT$("000" + LTRIM$(STR$(FIX(camera))), 4)
    VSYNC
LOOP

'$INCLUDE: 'assets/terrain1.bi'

' ------------------------------------------------------------------------------------- the map

' reads the map of level 1. The map's rows are strings of '.', '=', '#'
' and 'R', turned into tile codes once, here, and so is the top of the ground of every column, rather
' than every time a tank asks. ASC(line$, n) reads the nth character without making a string
SUB LoadMap
    RESTORE Terrain1
    FOR row = 0 TO MAPROWS - 1
        READ line$
        FOR col = 0 TO MAPCOLS - 1
            SELECT CASE ASC(line$, col + 1)
            CASE 61                         ' =
                tiles(row, col) = RGRASS
            CASE 35                         ' #
                tiles(row, col) = RDIRT
            CASE 82                         ' R
                tiles(row, col) = RROCK
            CASE ELSE
                tiles(row, col) = 0
            END SELECT
        NEXT
    NEXT
    FOR col = 0 TO MAPCOLS - 1
        groundTop(col) = MAPROWS * TILE         ' no grass: the bottom of the world
        FOR row = MAPROWS - 1 TO 0 STEP -1      ' the first grass from the top is the last one found
            IF tiles(row, col) = RGRASS THEN groundTop(col) = row * TILE
        NEXT
    NEXT
END SUB

' ------------------------------------------------------------------------------------- draw

' one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and repeats:
' when the shift is more than 0, a second copy fills the gap on the right
SUB DrawLayer (n, top, factor AS SINGLE, cam AS SINGLE)
    offset = FIX(cam * factor) MOD LAYERW       ' 0 .. 639
    SPRITE n, (-offset, top)
    IF offset > 0 THEN SPRITE n, (LAYERW - offset, top)
END SUB

' the two backdrop layers, the far one first
SUB DrawBackdrop (cam AS SINGLE)
    DrawLayer BSTARS, STARSTOP, STARSFACTOR, cam
    DrawLayer BMOUNTAINS, MOUNTAINSTOP, MOUNTAINSFACTOR, cam
END SUB

' the ground: only the columns that are on the screen, and only the tiles that are not empty
SUB DrawGround
    camX = FIX(camera)
    first = camX \ TILE
    last = first + 640 \ TILE                   ' 16 columns further: 17 cover the screen at any offset
    IF last >= MAPCOLS THEN last = MAPCOLS - 1
    FOR row = 0 TO MAPROWS - 1
        y = row * TILE
        FOR col = first TO last
            t = tiles(row, col)
            IF t THEN SPRITE t, (col * TILE - camX, y)      ' the tile code is its sprite
        NEXT
    NEXT
END SUB

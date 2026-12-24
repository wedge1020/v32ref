' room.bas -- two layers of a Tiled map: one only drawn, one drawn and solid
'$TITLE: 'V32BASIC ROOM'
DEFINT A-Z

CONST SHEET = TEXTURE("assets/room.png")
CONST SPBUSH = 1, SPBRICK = 2, SPPLAYER = 3     ' a tile's number is its sprite's number
CONST SIZE = 24                                 ' the player is 24 x 24 pixels
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3

TILEMAP scenery, "assets/room.tmx"              ' the map's first tile layer
TILEMAP walls, "assets/room.tmx", "walls"       ' the layer called "walls"

SPRITEDEF SPBUSH, SHEET, (32, 0)-(63, 31)
SPRITEDEF SPBRICK, SHEET, (64, 0)-(95, 31)
SPRITEDEF SPPLAYER, SHEET, (96, 0)-(119, 23)

px = 64: py = 64
COLOR , RGB(100, 170, 255)
DO
    nx = px + 2 * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD is -1 while the button is held
    ny = py + 2 * (PAD(BUP) - PAD(BDOWN))
    IF IsFree(nx, py) THEN px = nx              ' one axis at a time
    IF IsFree(px, ny) THEN py = ny

    CLS
    FOR row = 0 TO scenery_HEIGHT - 1
        FOR column = 0 TO scenery_WIDTH - 1
            x = column * scenery_TILE_WIDTH
            y = row * scenery_TILE_HEIGHT
            t = scenery(row, column)
            IF t THEN SPRITE t, (x, y)          ' 0 is an empty place
            t = walls(row, column)
            IF t THEN SPRITE t, (x, y)
        NEXT
    NEXT
    SPRITE SPPLAYER, (px, py)
    VSYNC
LOOP

' is the pixel (x, y) in a wall?
FUNCTION WallAt (x, y)
    WallAt = walls(y \ walls_TILE_HEIGHT, x \ walls_TILE_WIDTH) <> 0
END FUNCTION

' can the player stand with the top left corner at (x, y)?
FUNCTION IsFree (x, y)
    r = x + SIZE - 1
    b = y + SIZE - 1
    IsFree = NOT (WallAt(x, y) OR WallAt(r, y) OR WallAt(x, b) OR WallAt(r, b))
END FUNCTION

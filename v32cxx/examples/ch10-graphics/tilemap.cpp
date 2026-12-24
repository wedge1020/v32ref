// tilemap.cpp: a 40 x 12 map from assets/level.tmx, two layers, and a camera that follows a
// player who cannot walk through the walls.  The d-pad moves.

#title "Ch 10: tile maps"
#version 1.0
#texture Tiles "assets/tiles.png"
#tilemap Scenery "assets/level.tmx" "scenery"
#tilemap Walls   "assets/level.tmx" "walls"

#include "../lib/gamelib.hpp"

enum Sizes { TileSize = 32, PlayerSize = 24, PlayerTile = 7 };

SpriteSheet tiles(Tiles);

// One layer of a map: where its numbers are, and how many columns and rows.
class TileMap {
public:
    const int *cells;     // cols * rows tile numbers, row after row
    int cols;
    int rows;

    TileMap(const int *table, int c, int r) : cells(table), cols(c), rows(r) {}

    int width() const  { return cols * TileSize; }     // in pixels
    int height() const { return rows * TileSize; }

    // Is the point inside a tile?  Everything outside the map counts as solid.
    bool solidAt(int x, int y) const {
        if (x < 0 || y < 0 || x >= width() || y >= height()) return true;
        return cells[y / TileSize * cols + x / TileSize] != 0;
    }

    // Does a box touch a solid tile?  Testing the four corners is enough for a box that
    // is no larger than a tile.
    bool boxHits(int x, int y, int w, int h) const {
        return solidAt(x, y) || solidAt(x + w - 1, y)
            || solidAt(x, y + h - 1) || solidAt(x + w - 1, y + h - 1);
    }

    // Draws the tiles the screen can see; (camX, camY) is the map pixel at its top-left.
    void draw(const SpriteSheet &sheet, int camX, int camY) const {
        int firstCol = camX / TileSize;
        int firstRow = camY / TileSize;
        int lastCol = (camX + screen_width - 1) / TileSize;
        int lastRow = (camY + screen_height - 1) / TileSize;
        if (lastCol >= cols) lastCol = cols - 1;
        if (lastRow >= rows) lastRow = rows - 1;

        select_texture(sheet.texture);
        for (int row = firstRow; row <= lastRow; row++) {
            for (int col = firstCol; col <= lastCol; col++) {
                int tile = cells[row * cols + col];
                if (tile == 0) continue;                  // nothing there
                select_region(tile);                      // region n shows tile n
                draw_region_at(col * TileSize - camX, row * TileSize - camY);
            }
        }
    }
};

// The camera's position on one axis: the player in the middle, the screen inside the map.
int follow(int player, int screen, int map) {
    int cam = player - screen / 2;
    if (cam > map - screen) cam = map - screen;
    if (cam < 0) cam = 0;
    return cam;
}

class MapScene : public Scene {
public:
    TileMap scenery;
    TileMap walls;
    int x;                // the player's top-left corner, in map pixels
    int y;
    Text t;

    MapScene()
        : scenery(&Scenery[0][0], Scenery_WIDTH, Scenery_HEIGHT),
          walls(&Walls[0][0], Walls_WIDTH, Walls_HEIGHT),
          x(64), y(64), t() {}

    void update() {
        int dx = 3 * game->pad1.dx();
        int dy = 3 * game->pad1.dy();
        // one axis at a time, so that the player can slide along a wall
        if (!walls.boxHits(x + dx, y, PlayerSize, PlayerSize)) x += dx;
        if (!walls.boxHits(x, y + dy, PlayerSize, PlayerSize)) y += dy;
    }

    void draw() {
        int camX = follow(x, screen_width, walls.width());
        int camY = follow(y, screen_height, walls.height());
        scenery.draw(tiles, camX, camY);
        walls.draw(tiles, camX, camY);
        select_region(PlayerTile);
        draw_region_at(x - 4 - camX, y - 4 - camY);       // the tile has a 4 pixel margin
        t.draw(40, 40, "X");
        t.number(60, 40, x);
        t.draw(120, 40, "Y");
        t.number(140, 40, y);
    }
};

void main() {
    // one region per tile, hotspot at its top-left corner
    for (int n = 0; n < 8; n++)
        tiles.define(n, n * TileSize, 0, TileSize, TileSize, 0, 0);
    Game game;
    game.run(new MapScene());
}

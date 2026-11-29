//@file 2
#pragma once
// tilemap.hpp: the ground as a grid of 40 x 40 tiles, and the Layer that draws it.

const int TileSize = 40;

// A grid of tiles stored as strings, one per row (see terrain.hpp).  It does not own the rows.
class TileMap {
public:
    const char **rows;
    int cols;
    int rowCount;

    TileMap() : rows(0), cols(0), rowCount(0) {}

    void set(const char **r, int c, int rc) { rows = r; cols = c; rowCount = rc; }

    // The tile character at a column and row; '.' (empty) outside the map.
    char at(int col, int row) const {
        if (col < 0 || col >= cols || row < 0 || row >= rowCount) return '.';
        return rows[row][col];
    }

    // Is the world point (x, y) inside a solid tile?
    bool solidAt(float x, float y) const {
        return at((int)x / TileSize, (int)y / TileSize) != '.';
    }

    // The y of the top of the ground in a column: the first grass tile from the top.
    float groundTop(int col) const {
        for (int row = 0; row < rowCount; row++) {
            if (at(col, row) == '=') return row * TileSize;
        }
        return rowCount * TileSize;
    }

    float width() const { return cols * TileSize; }
};

//@ 2-4
// The GPU region that shows each tile character.
int tileRegion(char tile) {
    if (tile == '=') return RegGrass;
    if (tile == '#') return RegDirt;
    return RegRock;
}
//@ end

// Draws only the columns that are on the screen, and only the tiles that are not empty.
class TileLayer : public Layer {
public:
    int texture;
    const TileMap *map;

    TileLayer(int tex = -1) : texture(tex), map(0) {}

//@ 2-4
    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize + 1;        // one extra: the partly visible one
        select_texture(texture);
        for (int col = first; col <= last; col++) {
            for (int row = 0; row < map->rowCount; row++) {
                char tile = map->at(col, row);
                if (tile == '.') continue;
                select_region(tileRegion(tile));
                draw_region_at(col * TileSize - camX, row * TileSize);
            }
        }
    }
//@ end
//@ 5
    // The same picture, found by a cheaper loop (see "Measuring the frame budget"): rows
    // outside, so each row's string is fetched once, no bounds-checked at() call per tile, and
    // the region chosen in place instead of by a function call.
    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize;
        if (last >= map->cols) last = map->cols - 1;
        select_texture(texture);
        for (int row = 0; row < map->rowCount; row++) {
            const char *line = map->rows[row];
            int y = row * TileSize;
            for (int col = first; col <= last; col++) {
                char tile = line[col];
                if (tile == '.') continue;
                if (tile == '=') select_region(RegGrass);
                else if (tile == '#') select_region(RegDirt);
                else select_region(RegRock);
                draw_region_at(col * TileSize - camX, y);
            }
        }
    }
//@ end
};

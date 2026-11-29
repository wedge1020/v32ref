#pragma once
// levels.hpp: what a level is, as data.  A level is a tile map, a scroll speed and (from step 4)
// a table of waves; the game code never mentions a particular level.

struct LevelDef {
    const char *name;
    const char **terrain;              // the tile map rows
    int cols;
    float scroll;                      // camera speed, pixels per frame
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
    }
};

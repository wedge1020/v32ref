#pragma once
// levels.hpp: what a level is, as data.  A level is a tile map, a scroll speed and (from step 4)
// a table of waves; the game code never mentions a particular level.

enum Kind { KindDrone, KindTank };

// "When the right edge of the screen reaches world x, launch `count` enemies of this kind,
// the first at x and the others `gap` pixels further right, at height y."
struct Wave {
    int x;
    int kind;
    int count;
    int y;
    int gap;
};

// Sorted by x.  A tank's y is ignored: it stands on the ground wherever it is.
const Wave level1Waves[] = {
    {  700, KindDrone, 4, 150, 50 },
    { 1000, KindDrone, 3, 120, 60 },
    { 1150, KindTank,  1,   0,  0 },
    { 1400, KindDrone, 5, 180, 45 },
    { 1700, KindTank,  1,   0,  0 },
    { 1800, KindDrone, 4, 130, 55 },
    { 2050, KindDrone, 4, 200, 55 },
    { 2250, KindTank,  2,   0, 140 },
    { 2600, KindDrone, 6, 150, 40 },
    { 2900, KindTank,  1,   0,  0 },
    { 3050, KindDrone, 5, 120, 45 },
    { 3200, KindDrone, 5, 200, 45 },
    { 3400, KindTank,  2,   0, 160 },
    {   -1, 0,         0,   0,   0 }          // the end of the table: no wave has a negative x
};

struct LevelDef {
    const char *name;
    const char **terrain;              // the tile map rows
    int cols;
    float scroll;                      // camera speed, pixels per frame
    const Wave *waves;                 // ends with a wave whose x is -1
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
      , level1Waves
    }
};

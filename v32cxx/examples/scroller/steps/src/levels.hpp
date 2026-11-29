//@file 2
#pragma once
// levels.hpp: what a level is, as data.  A level is a tile map, a scroll speed and (from step 4)
// a table of waves; the game code never mentions a particular level.

//@ 4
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
//@ 5
const Wave level2Waves[] = {
    {  700, KindDrone, 5, 140, 40 },
    {  900, KindTank,  2,   0, 120 },
    { 1100, KindDrone, 6, 190, 35 },
    { 1350, KindDrone, 6, 120, 35 },
    { 1500, KindTank,  2,   0, 100 },
    { 1800, KindDrone, 7, 160, 35 },
    { 2000, KindTank,  3,   0, 100 },
    { 2300, KindDrone, 6, 130, 40 },
    { 2300, KindDrone, 6, 200, 40 },
    { 2700, KindTank,  3,   0, 110 },
    { 2900, KindDrone, 8, 160, 30 },
    { 3150, KindDrone, 6, 120, 35 },
    { 3300, KindDrone, 6, 210, 35 },
    { 3450, KindTank,  3,   0, 120 },
    {   -1, 0,         0,   0,   0 }
};
//@ end
//@ end

struct LevelDef {
    const char *name;
    const char **terrain;              // the tile map rows
    int cols;
    float scroll;                      // camera speed, pixels per frame
//@ 4
    const Wave *waves;                 // ends with a wave whose x is -1
//@ end
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
//@ 4
      , level1Waves
//@ end
    }
//@ 5
    , { "SECTOR 2", terrain2, Terrain2Cols, 2.0, level2Waves }
//@ end
};

// levels.h -- what a level is, as data: a tile map, a scroll speed and a table of waves. The game code never
// mentions a particular level; it asks the table. Everything here is `const`, so it lives in ROM.
// Include art.h first: the maps are sized by MAP_ROWS, which art.h gets from assets/layout.h.
#ifndef LEVELS_H
#define LEVELS_H

#include "assets/terrain1.h"
#include "assets/terrain2.h"

// a map is an array of MAP_ROWS strings, one character per tile
typedef const char* const* TileMap;

enum Kind { KIND_DRONE, KIND_TANK };

// "When the right edge of the screen (plus a little) reaches world x, launch `count` enemies of this
// kind, the first at x and the others `gap` pixels further right, at height y." A tank ignores y: it
// stands on the ground wherever it is.
typedef struct
{
    int x;
    int kind;
    int count;
    int y;
    int gap;
} Wave;

// sorted by x, and ended by a wave with a negative x, which no real wave has: the table needs no length
const Wave level1_waves[] =
{
    {  700, KIND_DRONE, 4, 150,  50 },
    { 1000, KIND_DRONE, 3, 120,  60 },
    { 1150, KIND_TANK,  1,   0,   0 },
    { 1400, KIND_DRONE, 5, 180,  45 },
    { 1700, KIND_TANK,  1,   0,   0 },
    { 1800, KIND_DRONE, 4, 130,  55 },
    { 2050, KIND_DRONE, 4, 200,  55 },
    { 2250, KIND_TANK,  2,   0, 140 },
    { 2600, KIND_DRONE, 6, 150,  40 },
    { 2900, KIND_TANK,  1,   0,   0 },
    { 3050, KIND_DRONE, 5, 120,  45 },
    { 3200, KIND_DRONE, 5, 200,  45 },
    { 3400, KIND_TANK,  2,   0, 160 },
    {   -1, 0,          0,   0,   0 },      // the end of the table
};

const Wave level2_waves[] =
{
    {  700, KIND_DRONE, 5, 140,  40 },
    {  900, KIND_TANK,  2,   0, 120 },
    { 1100, KIND_DRONE, 6, 190,  35 },
    { 1350, KIND_DRONE, 6, 120,  35 },
    { 1500, KIND_TANK,  2,   0, 100 },
    { 1800, KIND_DRONE, 7, 160,  35 },
    { 2000, KIND_TANK,  3,   0, 100 },
    { 2300, KIND_DRONE, 6, 130,  40 },
    { 2300, KIND_DRONE, 6, 200,  40 },
    { 2700, KIND_TANK,  3,   0, 110 },
    { 2900, KIND_DRONE, 8, 160,  30 },
    { 3150, KIND_DRONE, 6, 120,  35 },
    { 3300, KIND_DRONE, 6, 210,  35 },
    { 3450, KIND_TANK,  3,   0, 120 },
    {   -1, 0,          0,   0,   0 },
};

// one level: its name for the HUD, its map, how fast the camera moves, its waves
typedef struct
{
    const char* name;
    TileMap     map;
    float       scroll;         // camera speed, world pixels per frame
    const Wave* waves;
} Level;

#define LEVEL_COUNT  2

const Level levels[ LEVEL_COUNT ] =
{
    { "SECTOR 1", terrain1, 1.5, level1_waves },
    { "SECTOR 2", terrain2, 2.0, level2_waves },
};

#endif

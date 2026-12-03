// scroller8.c -- step 8 of chapter 12: sound and music.
// Step 7 plus sfx.h: the music starts with the level and loops on its own channel, and four effects (a shot, an
// explosion, a hit, the clear) take whichever effect channel is free. The sound is started by the EVENTS in the
// rules (shot_fire's caller, explode, ship_hit, camera_update), not by what is on the screen.
#title "scroller8"

#include "video.h"
#include "time.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "levels.h"
#include "sfx.h"

// ---------------------------------------------------------------------------------------- constants

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 pixels: the world is wider than the screen
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360: the last position of the camera
#define WAVE_LEAD         60                          // a wave launches when the screen's right edge is this near

#define LAYER_W           640                         // both backdrop pictures are as wide as the screen
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // of the camera's movement: far away
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // nearer

#define SHIP_SPEED        3                           // pixels per frame, in each direction
#define SHIP_START_X      100                         // where it appears, from the camera's left edge
#define SHIP_START_Y      180
#define SHIP_MARGIN_X     24                          // how close to the screen's sides it may fly
#define SHIP_MIN_Y        20
#define SHIP_MAX_Y        340
#define SHIP_HALF_W       18                          // half the hit box
#define SHIP_HALF_H       9
#define SHIP_FRAMES       3                           // the flame has three pictures ...
#define SHIP_FRAME_TICKS  4                           // ... of four frames each
#define SHIP_PROTECTION   120                         // frames of protection after a start
#define SHIP_COOLDOWN     7                           // frames between two shots
#define SHIP_MUZZLE_X     24                          // a shot starts this far in front of the ship's centre
#define START_LIVES       3

#define MAX_SHOTS         24                          // the pool of the player's shots
#define SHOT_SPEED        7                           // on top of the camera's, so that it outruns the screen
#define SHOT_HALF_W       6
#define SHOT_HALF_H       2

#define MAX_DRONES        12
#define DRONE_SPEED       1.2                         // it flies left ...
#define DRONE_AMPLITUDE   32                          // ... in a sine wave of this height ...
#define DRONE_PHASE_STEP  0.07                        // ... that advances this many radians a frame
#define DRONE_PHASE_SKEW  0.02                        // radians per pixel of x: neighbours are out of step
#define DRONE_HALF_W      13
#define DRONE_HALF_H      12
#define DRONE_FRAMES      2
#define DRONE_FRAME_TICKS 12
#define DRONE_HP          2
#define DRONE_SCORE       100

#define MAX_TANKS         6
#define TANK_SPEED        0.4
#define TANK_HALF_W       19
#define TANK_HALF_H       15                          // so a tank's centre is 15 above the top of the ground
#define TANK_FRAMES       2
#define TANK_FRAME_TICKS  10
#define TANK_HP           5
#define TANK_SCORE        250
#define TANK_FIRST_RELOAD 60                          // frames after it appears until it may fire
#define TANK_RELOAD       100                         // frames between two shots
#define TANK_RANGE        100                         // it fires only at a ship this far (or more) in front of it
#define TANK_MUZZLE_Y     14                          // a shot starts this far above the tank's centre

#define MAX_ENEMY_SHOTS   12
#define ENEMY_SHOT_SPEED  2.5                         // world pixels per frame, whatever the direction
#define ENEMY_SHOT_HALF   4

#define MAX_BLASTS        12                          // explosions
#define BLAST_FRAMES      5                           // five pictures ...
#define BLAST_FRAME_TICKS 4                           // ... of four frames each

#define HIT_FLASH         4                           // frames an enemy stays red after a hit
#define HIT_TINT          0xFF6060FF                  // 0xAABBGGRR: a reddish multiply colour
#define SHIP_DAMAGE       5                           // what the ship does to what it runs into
#define CLEAR_FRAMES      180                         // from the end of the level to what follows it
#define LOST_FRAMES       150                         // from the last life to what follows it

// what the level is doing
enum Phase { PHASE_PLAYING, PHASE_CLEARED, PHASE_LOST };

// ---------------------------------------------------------------------------------------- types

// the player's ship: a position (its centre, in the world), and what it is doing
typedef struct
{
    int   alive;            // 1 while it flies
    float x, y;             // the centre, in world pixels
    int   cooldown;         // frames until it may fire again
    int   protection;       // frames of protection left: it cannot be hit, and it blinks
    int   anim;             // frame counter of the flame
} Ship;

// one of the player's shots: it flies right
typedef struct
{
    int   alive;            // 1 while it flies; a slot with 0 is free
    float x, y;             // the centre, in world pixels
} Shot;

// a drone: a saucer that flies left on a sine wave
typedef struct
{
    int   alive;
    float x, y;
    float base_y;           // the middle of its wave
    float phase;            // where it is in its wave, in radians
    int   hp;               // hit points left
    int   flash;            // frames of red left after a hit
    int   anim;             // frame counter of its animation
} Drone;

// a tank: it drives left along the ground and shoots at the ship
typedef struct
{
    int   alive;
    float x, y;
    int   hp;
    int   flash;
    int   reload;           // frames until it may fire
    int   anim;
} Tank;

// a tank's shot: it flies in a straight line, in the direction it was aimed
typedef struct
{
    int   alive;
    float x, y;
    float vx, vy;           // world pixels per frame
} EnemyShot;

// an explosion: it plays its five pictures and frees its slot
typedef struct
{
    int   alive;
    float x, y;
    int   age;              // frames since it began: 0 .. 19
} Blast;

// everything the scroller keeps between frames
typedef struct
{
    float camera;           // the world x of the screen's left edge
    float scroll;           // how far it moves each frame: the level's speed
    const Level* level;     // the level being played
    TileMap map;            // its tiles
    int   next_wave;        // the index of the next wave of the level's table
    int   score;
    int   lives;
    int   phase;            // PHASE_PLAYING, PHASE_CLEARED or PHASE_LOST
    int   timer;            // frames left until the end of the level counts, once it is cleared or lost
    Ship  ship;
    Shot  shots[ MAX_SHOTS ];
    Drone drones[ MAX_DRONES ];
    Tank  tanks[ MAX_TANKS ];
    EnemyShot enemy_shots[ MAX_ENEMY_SHOTS ];
    Blast blasts[ MAX_BLASTS ];
} World;

World world;

// ---------------------------------------------------------------------------------------- the map

// the tile character at a column and row of the map; '.' (empty) outside it
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// is the world point (x, y) inside a tile that is not empty?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// the y of the top of the ground in a column: the first grass tile from the top, or the bottom of the
// world (MAP_ROWS * TILE = 360) when the column has no grass
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}

// ---------------------------------------------------------------------------------------- pools

// the index of the first free slot of a pool, or -1 when every slot is alive. A pool is an array of structs
// that each have an `alive` member: `alive` points at the first slot's flag, and the next slot's flag is
// `stride` words further on (a struct's size, which on this machine counts words, is exactly that)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free for a whole pool: its first flag, its length and the size of one slot
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )

// is something centred at world x, `half` pixels wide on each side, on the screen?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// do two hit boxes overlap? Two centres, and the sums of the two half sizes
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}

// ---------------------------------------------------------------------------------------- starting things

// puts the ship at its starting place, relative to the camera, protected for a while
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// launches one of the player's shots from (x, y); with every slot alive it does nothing
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// launches a drone at (x, y). Returns 0, doing nothing, if every slot is alive.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW, .hp = DRONE_HP };
    return 1;
}

// launches a tank at world x. Its y is not asked for: the first update puts it on the ground.
int tank_spawn( World* w, float x )
{
    int i = FREE_SLOT( w->tanks );

    if( i < 0 )
        return 0;
    w->tanks[ i ] = ( Tank ){ .alive = 1, .x = x, .hp = TANK_HP, .reload = TANK_FIRST_RELOAD };
    return 1;
}

// fires an enemy shot from (x, y) in the direction (dx, dy), which need not have length 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}

// starts an explosion at (x, y): the picture, if there is a slot, and the sound
void explode( World* w, float x, float y )
{
    int i = FREE_SLOT( w->blasts );

    if( i >= 0 )
        w->blasts[ i ] = ( Blast ){ .alive = 1, .x = x, .y = y };
    sfx_play( FX_BOOM );
}

// launches the enemies of one wave: `count` of them, `gap` pixels apart, the first at the wave's x
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;
        int launched = wave->kind == KIND_TANK ? tank_spawn( w, x ) : drone_spawn( w, x, wave->y );

        if( !launched )
            break;                                  // no free slot: the rest of the wave is skipped
    }
}

// puts the world at the start of a level, with the score and the lives the player brings
void world_start( World* w, int level, int score, int lives )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    w->score = score;
    w->lives = lives;
    ship_spawn( w );
}

// begins a level: the world, and the music from its first note
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}

// ---------------------------------------------------------------------------------------- damage

// the ship is hit: an explosion, one life less, and either the end or a new start. Nothing happens while the
// ship is protected, or already gone.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    sfx_play( FX_HURT );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // back to the start position, protected for a while
}

// a drone loses hit points and flashes; at none it explodes and its score is paid
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// the same for a tank
void tank_hit( World* w, Tank* t, int damage )
{
    t->hp -= damage;
    t->flash = HIT_FLASH;
    if( t->hp <= 0 )
    {
        t->alive = 0;
        explode( w, t->x, t->y );
        w->score += TANK_SCORE;
    }
}

// ---------------------------------------------------------------------------------------- update

// flies the ship: the camera's speed plus the player's, kept inside the screen; it fires while A is held
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += w->scroll + dx * SHIP_SPEED;            // it rides the camera, and moves on top of it
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );

    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
        sfx_play( FX_SHOOT );
    }

    if( s->protection > 0 )
        s->protection--;
}

// moves every shot; one that has left the screen on the right, or is inside the ground, is gone
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + w->scroll;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// moves every drone along its wave; one that has fallen behind the camera is gone
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        if( d->flash > 0 )
            d->flash--;
        d->phase += DRONE_PHASE_STEP;               // before it is used: the first frame is already a step on
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}

// moves every tank: it follows the ground, fires when it may, and is gone once it is behind the camera
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        if( t->flash > 0 )
            t->flash--;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // on the ground, every frame
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}

// moves every enemy shot; one that leaves the screen or the world, or enters the ground, is gone
void enemy_shots_update( World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* s = &w->enemy_shots[ i ];

        if( !s->alive )
            continue;
        s->x += s->vx;
        s->y += s->vy;
        if( !on_screen( w, s->x, 8 ) || s->y < 0 || s->y > screen_height || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// ages every explosion; at twenty frames its slot is free again
void blasts_update( World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        Blast* b = &w->blasts[ i ];

        if( !b->alive )
            continue;
        b->age++;
        if( b->age >= BLAST_FRAMES * BLAST_FRAME_TICKS )
            b->alive = 0;
    }
}

// launches every wave that is due: the table is sorted, so only the next one needs asking
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// the camera moves right; at the end of the world it stops, and the level is cleared (once)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
        sfx_play( FX_CLEAR );
    }
}

// ---------------------------------------------------------------------------------------- collisions

// is any of five points of the ship's outline inside a solid tile?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// a shot against the enemies: the first drone or tank it overlaps takes one damage, and the shot is spent
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// the ship against drones, then tanks, then enemy shots: in each group the first thing it overlaps takes
// five damage (so it is destroyed), and the ship is hit
void ship_collide( World* w )
{
    const Ship* s = &w->ship;

    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHIP_HALF_W + DRONE_HALF_W, SHIP_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHIP_HALF_W + TANK_HALF_W, SHIP_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* e = &w->enemy_shots[ i ];

        if( e->alive && overlap( s->x, s->y, e->x, e->y, SHIP_HALF_W + ENEMY_SHOT_HALF, SHIP_HALF_H + ENEMY_SHOT_HALF ) )
        {
            e->alive = 0;
            ship_hit( w );
            break;
        }
    }
}

// all the collisions of a frame, in the order the rules give
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}

// ---------------------------------------------------------------------------------------- one frame of logic

// one frame of the level, in the order of the rules: timer, camera, waves, movers, collisions
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}

// has the level been cleared, and the pause that follows run out?
int world_cleared( const World* w )
{
    return w->phase == PHASE_CLEARED && w->timer <= 0;
}

// has the last life been lost, and the pause that follows run out?
int world_lost( const World* w )
{
    return w->phase == PHASE_LOST && w->timer <= 0;
}

// ---------------------------------------------------------------------------------------- draw

// draws one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and
// repeats: when the shift is more than 0, a second copy fills the gap on the right
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}

// draws the ground: only the columns that are on the screen, and only the tiles that are not empty
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columns further: 17 cover the screen at any offset

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}

// draws an enemy: red while it flashes, as it is otherwise
void draw_enemy( const World* w, int region, float x, float y, int flash )
{
    int sx = ( int )( x - w->camera );

    if( flash > 0 )
        put_tinted( region, sx, ( int )y, HIT_TINT );
    else
        put( region, sx, ( int )y );
}

// draws the tanks that are on the screen
void tanks_draw( const World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        const Tank* t = &w->tanks[ i ];

        if( t->alive && on_screen( w, t->x, TANK_HALF_W + 4 ) )
            draw_enemy( w, R_TANK0 + t->anim / TANK_FRAME_TICKS, t->x, t->y, t->flash );
    }
}

// draws the drones that are on the screen
void drones_draw( const World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        const Drone* d = &w->drones[ i ];

        if( d->alive && on_screen( w, d->x, DRONE_HALF_W + 4 ) )
            draw_enemy( w, R_DRONE0 + d->anim / DRONE_FRAME_TICKS, d->x, d->y, d->flash );
    }
}

// draws the shots that are on the screen
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// draws the enemy shots that are on the screen
void enemy_shots_draw( const World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        const EnemyShot* s = &w->enemy_shots[ i ];

        if( s->alive && on_screen( w, s->x, ENEMY_SHOT_HALF + 4 ) )
            put( R_ENEMYSHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// draws the explosions that are on the screen: one picture for each four frames of age
void blasts_draw( const World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        const Blast* b = &w->blasts[ i ];

        if( b->alive && on_screen( w, b->x, 12 ) )
            put( R_BOOM0 + b->age / BLAST_FRAME_TICKS, ( int )( b->x - w->camera ), ( int )b->y );
    }
}

// draws the ship, with its flame frame; while it is protected it is drawn on every other group of four frames
void ship_draw( const World* w )
{
    const Ship* s = &w->ship;

    if( ( s->protection / 4 ) % 2 == 0 )
        put( R_SHIP0 + s->anim / SHIP_FRAME_TICKS, ( int )( s->x - w->camera ), ( int )s->y );
}

// the heads-up display: the score, a life icon for each life left, and the name of the level
void hud_draw( const World* w )
{
    text_at( 10, 6, 1, color_white, "SCORE" );
    number_at( 70, 6, color_white, w->score, 6 );
    for( int i = 0; i < w->lives; i++ )
        put( R_LIFE, 300 + 26 * i, 16 );
    text_right( 630, 6, color_white, w->level->name );
}

// one frame of picture, back to front: backdrop, ground, enemies, shots, explosions, ship, HUD
void world_draw( const World* w )
{
    clear_screen( color_black );
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, w->camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, w->camera );
    draw_ground( w->map, w->camera );
    tanks_draw( w );
    drones_draw( w );
    shots_draw( w );
    enemy_shots_draw( w );
    blasts_draw( w );
    if( w->ship.alive )
        ship_draw( w );
    hud_draw( w );
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    Pad pad;

    define_regions();
    sfx_init();
    level_begin( &world, 0, 0, START_LIVES );

    while( 1 )
    {
        pad_read( &pad, 0 );
        world_update( &world, &pad );
        if( world_cleared( &world ) || world_lost( &world ) )
            level_begin( &world, 0, 0, START_LIVES );       // for now: the same level again
        world_draw( &world );
        end_frame();
    }
    return 0;
}

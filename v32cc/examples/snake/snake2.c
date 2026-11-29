// snake2.c -- step 2 of chapter 11: step 1 plus an occupancy grid, food, growth, the score and speed.
//
// The snake eats the food (an apple on a free cell), grows, scores and speeds up. A wall or its own body
// ends nothing yet: the snake simply starts again.
#title "snake2"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "string.h"

// ---------------------------------------------------------------------------------------- constants

#define CELL          20                    // a cell is 20 x 20 pixels
#define GRID_W        32                    // 32 cells across: 640 pixels
#define GRID_H        17                    // 17 cells down: 340 pixels, below a 20-pixel strip for the text
#define BOARD_X       0                     // where cell (0, 0) starts on the screen
#define BOARD_Y       20
#define MAX_LEN       ( GRID_W * GRID_H )   // the longest a snake can ever be: it fills the board
#define QUEUE_LEN     2                     // turns that can wait for the next step
#define STEP_START    12                    // frames per step at the start: 5 steps a second
#define STEP_MIN      5                     // and the fewest it ever gets to: 12 steps a second
#define FOODS_PER_LEVEL 2                   // the snake gets a frame faster every this many apples
#define GROW_PER_FOOD 3                     // cells gained for each apple
#define FOOD_POINTS   10                    // the score for an apple, plus the level
#ifndef WRAP_WALLS
#define WRAP_WALLS    0                     // 1: the board wraps round; 0: a wall kills
#endif
#define HALF_PI       1.5707963

#define COLOR_BOARD   make_color_rgb( 22, 34, 26 )
#define COLOR_BORDER  make_color_rgb( 70, 110, 80 )
#define COLOR_HEAD    make_color_rgb( 170, 255, 120 )
#define COLOR_TAIL    make_color_rgb( 40, 150, 90 )

// ---------------------------------------------------------------------------------------- types

// a position on the board, in cells
typedef struct
{
    int x, y;
} Cell;

// the four directions, clockwise from "right", so that +1 turns right, +2 reverses and the angle is dir * 90 degrees
enum Dir { DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_UP };

const int dir_dx[ 4 ] = { 1, 0, -1, 0 };
const int dir_dy[ 4 ] = { 0, 1, 0, -1 };

// what a step of the snake came to
enum StepResult { STEP_MOVED, STEP_WALL, STEP_SELF };

// the snake: a ring buffer of cells, the direction it is going, the turns waiting, and growth owed
typedef struct
{
    Cell cells[ MAX_LEN ];      // the ring: the cells live here, and only the indexes move
    int  occupied[ GRID_H ][ GRID_W ];  // the board as the snake covers it: 1 where a cell of the snake is
    int  head;                  // index in `cells` of the head
    int  length;                // how many cells of the ring are the snake: the head and length - 1 before it
    int  dir;                   // the direction of the last step
    int  queue[ QUEUE_LEN ];    // turns that wait for the next steps, oldest first
    int  queued;                // how many are waiting
    int  grow;                  // cells the snake still has to grow: it does not lose its tail on a step
} Snake;

Snake snake;
Pad   pad;
int   timer;
Cell  food;
int   score;
int   foods;                    // apples eaten

// ---------------------------------------------------------------------------------------- the ring

// the opposite of a direction
int dir_opposite( int dir )
{
    return ( dir + 2 ) % 4;
}

// the index in the ring of the snake's i-th cell, counted from the tail: 0 is the tail, length - 1 the head
int snake_index( const Snake* s, int i )
{
    return ( s->head - s->length + 1 + i + MAX_LEN ) % MAX_LEN;
}

// the snake's i-th cell, counted from the tail
Cell snake_cell( const Snake* s, int i )
{
    return s->cells[ snake_index( s, i ) ];
}

// puts a snake of three cells in the middle of the board, going right
void snake_init( Snake* s )
{
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            s->occupied[ y ][ x ] = 0;

    s->length = 3;
    s->head = 2;
    for( int i = 0; i < 3; i++ )
    {
        s->cells[ i ].x = GRID_W / 2 - 2 + i;
        s->cells[ i ].y = GRID_H / 2;
        s->occupied[ s->cells[ i ].y ][ s->cells[ i ].x ] = 1;
    }
    s->dir = DIR_RIGHT;
    s->queued = 0;
    s->grow = 0;
}

// ---------------------------------------------------------------------------------------- steering

// asks for a turn. It is compared with the direction the snake will have when it gets there, which is the
// last queued turn if there is one: so two quick taps make two turns, and "left" then "right" while going
// right cannot reverse the snake onto itself.
void snake_turn( Snake* s, int dir )
{
    int last = s->queued > 0 ? s->queue[ s->queued - 1 ] : s->dir;

    if( dir == last || dir == dir_opposite( last ) )
        return;                                     // no change, or a reversal: both are ignored

    if( s->queued < QUEUE_LEN )
        s->queue[ s->queued++ ] = dir;
}

// ---------------------------------------------------------------------------------------- one step

// the cell one step from `from` in a direction, wrapped round the board if the game wraps
Cell cell_ahead( Cell from, int dir )
{
    Cell c = { from.x + dir_dx[ dir ], from.y + dir_dy[ dir ] };
#if WRAP_WALLS
    c.x = ( c.x + GRID_W ) % GRID_W;
    c.y = ( c.y + GRID_H ) % GRID_H;
#endif
    return c;
}

// is the cell on the board?
int cell_inside( Cell c )
{
    return c.x >= 0 && c.x < GRID_W && c.y >= 0 && c.y < GRID_H;
}

// moves the snake one cell and says how that went. A wall or its own body stops it where it is.
enum StepResult snake_step( Snake* s )
{
    // the oldest waiting turn becomes the direction
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return STEP_WALL;

    // the body is in the way unless the cell is the tail's and the tail is about to move out of it
    Cell tail = snake_cell( s, 0 );
    int  tail_leaves = s->grow == 0;
    int  is_tail = next.x == tail.x && next.y == tail.y;

    if( s->occupied[ next.y ][ next.x ] && !( tail_leaves && is_tail ) )
        return STEP_SELF;

    // the tail leaves its cell now, unless the snake is growing: in the ring this costs nothing,
    // in the grid the cell is cleared. This comes first: if the head is about to enter that very cell,
    // clearing it afterwards would erase the head.
    if( tail_leaves )
        s->occupied[ tail.y ][ tail.x ] = 0;
    else
    {
        s->grow--;
        s->length++;
    }

    // the head moves on one place in the ring, and into its new cell in the grid
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;
    s->occupied[ next.y ][ next.x ] = 1;
    return STEP_MOVED;
}

// ---------------------------------------------------------------------------------------- food

// puts the food on a cell that is free, chosen uniformly: count the free cells, pick the n-th of them
// by chance, and walk the board to find it. Returns 0 if there is no free cell: the snake fills the board.
int food_place( const Snake* s, Cell* food )
{
    int free_cells = GRID_W * GRID_H - s->length;
    if( free_cells <= 0 )
        return 0;

    int n = rand() % free_cells;
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            if( !s->occupied[ y ][ x ] )
            {
                if( n == 0 )
                {
                    food->x = x;
                    food->y = y;
                    return 1;
                }
                n--;
            }
    return 0;                                       // not reached: there were free_cells of them
}

// how fast the snake goes after `eaten` apples: frames per step
int step_frames( int eaten )
{
    int frames = STEP_START - eaten / FOODS_PER_LEVEL;
    return frames < STEP_MIN ? STEP_MIN : frames;
}

// starts a game: a short snake, a first apple, no score
void new_game( void )
{
    snake_init( &snake );
    food_place( &snake, &food );
    score = 0;
    foods = 0;
    timer = step_frames( 0 );
}

// ---------------------------------------------------------------------------------------- drawing

// the screen position of the middle of a cell
int cell_center_x( Cell c )
{
    return BOARD_X + c.x * CELL + CELL / 2;
}

int cell_center_y( Cell c )
{
    return BOARD_Y + c.y * CELL + CELL / 2;
}

// the angle (clockwise, in radians) of the step from cell a to cell b, which are next to each other
// on the board (or across the wrap)
float cell_angle( Cell a, Cell b )
{
    int dx = b.x - a.x;
    int dy = b.y - a.y;

    if( dx > 1 )  dx = -1;                          // across the wrap
    if( dx < -1 ) dx = 1;
    if( dy > 1 )  dy = -1;
    if( dy < -1 ) dy = 1;

    return atan2( dy, dx );
}

// a colour between two colours: t = 0 is a, t = 1 is b
int color_mix( int a, int b, float t )
{
    return make_color_rgb( get_color_red( a )   + ( get_color_red( b )   - get_color_red( a ) )   * t,
                           get_color_green( a ) + ( get_color_green( b ) - get_color_green( a ) ) * t,
                           get_color_blue( a )  + ( get_color_blue( b )  - get_color_blue( a ) )  * t );
}

// the snake, from the tail to the head, each cell a little lighter than the one before
void draw_snake( const Snake* s )
{
    for( int i = 0; i < s->length; i++ )
    {
        Cell c = snake_cell( s, i );
        int  color = color_mix( COLOR_TAIL, COLOR_HEAD, (float)i / s->length );
        int  x = cell_center_x( c );
        int  y = cell_center_y( c );

        if( i == s->length - 1 )
            put_rotated( R_HEAD, x, y, s->dir * HALF_PI, COLOR_HEAD );
        else if( i == 0 )
            put_rotated( R_TAIL, x, y, cell_angle( snake_cell( s, 1 ), c ), color );
        else
            put( R_BODY, x, y, color );
    }
}

// the board: a frame and a dark field
void draw_board( void )
{
    fill_rect( BOARD_X - 2, BOARD_Y - 2, GRID_W * CELL + 4, GRID_H * CELL + 4, COLOR_BORDER );
    fill_rect( BOARD_X, BOARD_Y, GRID_W * CELL, GRID_H * CELL, COLOR_BOARD );
}

// ---------------------------------------------------------------------------------------- the program

// one frame: read the pad, queue turns, and step when the timer runs out (draws nothing)
void update( void )
{
    pad_read( &pad, 0 );

    if( pad_pressed( &pad, PAD_RIGHT ) ) snake_turn( &snake, DIR_RIGHT );
    if( pad_pressed( &pad, PAD_DOWN ) )  snake_turn( &snake, DIR_DOWN );
    if( pad_pressed( &pad, PAD_LEFT ) )  snake_turn( &snake, DIR_LEFT );
    if( pad_pressed( &pad, PAD_UP ) )    snake_turn( &snake, DIR_UP );

    if( --timer <= 0 )
    {
        timer = step_frames( foods );

        if( snake_step( &snake ) != STEP_MOVED )
            new_game();                             // a wall or the body: start again
        else
        {
            Cell head = snake.cells[ snake.head ];
            if( head.x == food.x && head.y == food.y )
            {
                snake.grow += GROW_PER_FOOD;
                foods++;
                score += FOOD_POINTS + foods / FOODS_PER_LEVEL;
                if( !food_place( &snake, &food ) )
                    new_game();                     // the board is full: the game is won; start again
            }
        }
    }
}

// "label" and a number, in the strip above the board
void hud_number( int x, const char* label, int value )
{
    char line[ 32 ];
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
    text_at( x, 0, color_white, line );
}

// the strip above the board: score, length and level
void draw_hud( void )
{
    hud_number( 8, "SCORE ", score );
    hud_number( 240, "LENGTH ", snake.length );
    hud_number( 460, "LEVEL ", foods / FOODS_PER_LEVEL + 1 );
}

// the picture of the game (changes nothing in it)
void draw( void )
{
    clear_screen( color_black );
    draw_board();
    put( R_FOOD, cell_center_x( food ), cell_center_y( food ), color_white );
    draw_snake( &snake );
    draw_hud();
}

int main( void )
{
    define_regions();
    new_game();

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}

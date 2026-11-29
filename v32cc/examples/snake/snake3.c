// snake3.c -- step 3 of chapter 11: the whole game, without the memory card.
//
//   title      UP / DOWN choose PLAY or DEMO (the computer plays); START begins
//   play       the d-pad steers; apples make the snake grow, score and speed up; START pauses
//   paused     START resumes
//   dying      the snake is frozen for a moment, blinking, after a wall or its own body
//   game over  the score and what killed the snake; START returns to the title
#title "snake3"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "sfx.h"

// ---------------------------------------------------------------------------------------- constants

#define CELL          20                    // a cell is 20 x 20 pixels
#define GRID_W        32                    // 32 cells across: 640 pixels
#define GRID_H        17                    // 17 cells down: 340 pixels, below a 20-pixel strip for the text
#define BOARD_X       0                     // where cell (0, 0) starts on the screen
#define BOARD_Y       20
#define MAX_LEN       ( GRID_W * GRID_H )   // the longest a snake can ever be: it fills the board
#define QUEUE_LEN     2                     // turns that can wait for the next step
#ifndef WRAP_WALLS
#define WRAP_WALLS    0                     // 1: the board wraps round; 0: a wall kills
#endif

#define START_LENGTH  3                     // cells of a new snake
#define STEP_START    12                    // frames per step at the start: 5 steps a second
#define STEP_MIN      5                     // and the fewest it ever gets to: 12 steps a second
#define FOODS_PER_LEVEL 2                   // the snake gets a frame faster every this many apples
#define GROW_PER_FOOD 3                     // cells gained for each apple
#define FOOD_POINTS   10                    // the score for an apple, plus the level
#define DYING_FRAMES  75                    // how long the dead snake blinks

#define HALF_PI       1.5707963

#define COLOR_BOARD   make_color_rgb( 22, 34, 26 )
#define COLOR_BORDER  make_color_rgb( 70, 110, 80 )
#define COLOR_HEAD    make_color_rgb( 170, 255, 120 )
#define COLOR_TAIL    make_color_rgb( 40, 150, 90 )
#define COLOR_DEAD    make_color_rgb( 230, 70, 60 )
#define COLOR_TITLE   make_color_rgb( 150, 240, 110 )
#define COLOR_DIM     make_color_rgb( 150, 170, 150 )
#define COLOR_SHADE   make_color_rgba( 0, 0, 0, 190 )

// ---------------------------------------------------------------------------------------- types

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_DYING, STATE_GAME_OVER };

// what ended the game, to say so on the game over screen
enum Ending { END_NONE, END_WALL, END_SELF, END_FULL };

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

// the snake: a ring buffer of cells, the board as it covers it, the direction it is going,
// the turns waiting, and growth owed
typedef struct
{
    Cell cells[ MAX_LEN ];              // the ring: the cells live here, and only the indexes move
    int  occupied[ GRID_H ][ GRID_W ];  // the board as the snake covers it: 1 where a cell of the snake is
    int  head;                          // index in `cells` of the head
    int  length;                        // how many cells of the ring are the snake: the head and length - 1 before it
    int  dir;                           // the direction of the last step
    int  queue[ QUEUE_LEN ];            // turns that wait for the next steps, oldest first
    int  queued;                        // how many are waiting
    int  grow;                          // cells the snake still has to grow: it does not lose its tail on a step
} Snake;

// the whole game
typedef struct
{
    enum State  state;
    enum Ending ending;         // what ended the game
    Snake       snake;
    Cell        food;
    Pad         pad;            // the gamepad, read once per frame
    int         score;
    int         foods;          // apples eaten in this game
    int         timer;          // frames to the next step; in `dying`, frames left of the blink
    int         menu;           // the title screen's choice: 0 is PLAY, 1 is DEMO
    int         bot;            // 1 while the computer steers
} Game;

const char* menu_labels[ 2 ] = { "PLAY", "DEMO" };

Game game;

// ---------------------------------------------------------------------------------------- cells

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

// do two cells name the same place?
int cell_same( Cell a, Cell b )
{
    return a.x == b.x && a.y == b.y;
}

// the opposite of a direction
int dir_opposite( int dir )
{
    return ( dir + 2 ) % 4;
}

// ---------------------------------------------------------------------------------------- the snake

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

// the snake's head
Cell snake_head( const Snake* s )
{
    return s->cells[ s->head ];
}

// puts a snake of START_LENGTH cells in the middle of the board, going right
void snake_init( Snake* s )
{
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            s->occupied[ y ][ x ] = 0;

    s->length = START_LENGTH;
    s->head = START_LENGTH - 1;
    for( int i = 0; i < START_LENGTH; i++ )
    {
        s->cells[ i ].x = GRID_W / 2 - START_LENGTH + 1 + i;
        s->cells[ i ].y = GRID_H / 2;
        s->occupied[ s->cells[ i ].y ][ s->cells[ i ].x ] = 1;
    }
    s->dir = DIR_RIGHT;
    s->queued = 0;
    s->grow = 0;
}

// asks for a turn; returns 1 if it was queued. It is compared with the direction the snake will have
// when it gets there, which is the last queued turn if there is one: so two quick taps make two turns,
// and "left" then "right" while going right cannot reverse the snake onto itself.
int snake_turn( Snake* s, int dir )
{
    int last = s->queued > 0 ? s->queue[ s->queued - 1 ] : s->dir;

    if( dir == last || dir == dir_opposite( last ) )
        return 0;                                   // no change, or a reversal: both are ignored

    if( s->queued >= QUEUE_LEN )
        return 0;                                   // the queue is full

    s->queue[ s->queued++ ] = dir;
    return 1;
}

// can the head move into this cell on the next step? Not through a wall, and not into the body: except
// into the tail's own cell, when the tail is about to leave it.
int snake_can_enter( const Snake* s, Cell c )
{
    if( !cell_inside( c ) )
        return 0;
    if( !s->occupied[ c.y ][ c.x ] )
        return 1;
    return s->grow == 0 && cell_same( c, snake_cell( s, 0 ) );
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

    Cell next = cell_ahead( snake_head( s ), s->dir );
    if( !cell_inside( next ) )
        return STEP_WALL;
    if( !snake_can_enter( s, next ) )
        return STEP_SELF;

    // the tail leaves its cell now, unless the snake is growing
    Cell tail = snake_cell( s, 0 );
    if( s->grow == 0 )
        s->occupied[ tail.y ][ tail.x ] = 0;
    else
    {
        s->grow--;
        s->length++;
    }

    // the head moves on one place in the ring
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;
    s->occupied[ next.y ][ next.x ] = 1;
    return STEP_MOVED;
}

// ---------------------------------------------------------------------------------------- food and speed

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

// the level shown to the player: 1 for the first two apples, then one more for every two
int level_of( int eaten )
{
    return eaten / FOODS_PER_LEVEL + 1;
}

// ---------------------------------------------------------------------------------------- the computer

// the turns the computer considers, as added to the direction: straight on, a right turn, a left turn
const int bot_turns[ 3 ] = { 0, 1, 3 };

// the computer's choice of direction: of going straight and turning either way, the ones that do not
// kill it, and of those the one that ends nearest the food (by cells, as the crow flies, ignoring the body).
// It does not look ahead, so it traps itself sooner or later: which is what the demo and the tests want.
int bot_choose( const Game* g )
{
    const Snake* s = &g->snake;
    Cell head = snake_head( s );
    int  best = s->dir;
    int  best_distance = 100000;

    for( int i = 0; i < 3; i++ )
    {
        int  dir = ( s->dir + bot_turns[ i ] ) % 4;
        Cell c = cell_ahead( head, dir );

        if( !snake_can_enter( s, c ) )
            continue;

        int distance = abs( c.x - g->food.x ) + abs( c.y - g->food.y );
        if( distance < best_distance )          // `<`, so that on a tie straight on (tried first) wins
        {
            best_distance = distance;
            best = dir;
        }
    }
    return best;
}

// ---------------------------------------------------------------------------------------- the states

// starts a new game: a short snake, a first apple, no score; the generator is seeded from the frame on
// which the player started, which is not the same twice
void game_reset( Game* g )
{
    srand( get_frame_counter() + 1 );
    snake_init( &g->snake );
    food_place( &g->snake, &g->food );
    g->score = 0;
    g->foods = 0;
    g->ending = END_NONE;
    g->timer = step_frames( 0 );
}

// every change of state goes through here, so entering a state has one place to set things up
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // coming back from a pause is not a new game
                game_reset( g );
            break;

        case STATE_PAUSED:
            break;

        case STATE_DYING:
            g->timer = DYING_FRAMES;
            sfx_play( FX_DIE );
            break;

        case STATE_GAME_OVER:
            break;
    }
    g->state = next;
}

// what the player has asked of the d-pad this frame: queues the turns that were pressed
void read_steering( Game* g )
{
    if( pad_pressed( &g->pad, PAD_RIGHT ) && snake_turn( &g->snake, DIR_RIGHT ) ) sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_DOWN )  && snake_turn( &g->snake, DIR_DOWN ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_LEFT )  && snake_turn( &g->snake, DIR_LEFT ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_UP )    && snake_turn( &g->snake, DIR_UP ) )    sfx_play( FX_TURN );
}

// the snake has reached the apple: it grows, the score rises, there is a new apple
void eat_food( Game* g )
{
    g->snake.grow += GROW_PER_FOOD;
    g->foods++;
    g->score += FOOD_POINTS + level_of( g->foods );
    sfx_play( FX_EAT );

    if( !food_place( &g->snake, &g->food ) )
    {
        g->ending = END_FULL;                       // no free cell for an apple: the board is full
        change_state( g, STATE_GAME_OVER );
    }
}

// where the game goes when the snake has finished dying: the demo goes back to the title
void end_of_game( Game* g )
{
    change_state( g, g->bot ? STATE_TITLE : STATE_GAME_OVER );
}

void update_title( Game* g )
{
    if( pad_pressed( &g->pad, PAD_UP ) || pad_pressed( &g->pad, PAD_DOWN ) )
    {
        g->menu = 1 - g->menu;
        sfx_play( FX_TURN );
    }

    if( pad_pressed( &g->pad, PAD_START ) || pad_pressed( &g->pad, PAD_A ) )
    {
        g->bot = g->menu == 1;
        change_state( g, STATE_PLAY );
    }
}

void update_play( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
    {
        change_state( g, STATE_PAUSED );
        return;
    }

    if( !g->bot )
        read_steering( g );

    if( --g->timer > 0 )
        return;                                     // not a step frame
    g->timer = step_frames( g->foods );

    if( g->bot )
        snake_turn( &g->snake, bot_choose( g ) );

    enum StepResult result = snake_step( &g->snake );
    if( result != STEP_MOVED )
    {
        g->ending = result == STEP_WALL ? END_WALL : END_SELF;
        change_state( g, STATE_DYING );
    }
    else if( cell_same( snake_head( &g->snake ), g->food ) )
        eat_food( g );
}

void update_paused( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
        change_state( g, STATE_PLAY );
}

void update_dying( Game* g )
{
    if( --g->timer <= 0 )
        end_of_game( g );
}

void update_game_over( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) || pad_pressed( &g->pad, PAD_A ) )
        change_state( g, STATE_TITLE );
}

// one frame of the game: read the pad, then do what the current state says (draws nothing)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_DYING:     update_dying( g );     break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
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

// the snake, from the tail to the head, each cell a little lighter than the one before. A dead snake
// has crossed eyes and blinks between its colours and red.
void draw_snake( const Snake* s, int dead, int red )
{
    for( int i = 0; i < s->length; i++ )
    {
        Cell c = snake_cell( s, i );
        int  color = color_mix( COLOR_TAIL, COLOR_HEAD, (float)i / s->length );
        int  x = cell_center_x( c );
        int  y = cell_center_y( c );

        if( red )
            color = COLOR_DEAD;

        if( i == s->length - 1 )
            put_rotated( dead ? R_DEAD : R_HEAD, x, y, s->dir * HALF_PI, red ? COLOR_DEAD : COLOR_HEAD );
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
void draw_hud( const Game* g )
{
    hud_number( 8, "SCORE ", g->score );
    hud_number( 240, "LENGTH ", g->snake.length );
    hud_number( 460, "LEVEL ", level_of( g->foods ) );
}

// the title screen
void draw_title( const Game* g )
{
    title_centered( 50, 6, COLOR_TITLE, "SNAKE" );

    for( int i = 0; i < 2; i++ )
    {
        int color = i == g->menu ? color_white : COLOR_DIM;
        text_centered( 220 + i * 30, color, menu_labels[ i ] );
        if( i == g->menu )
        {
            put( R_FOOD, 320 - 5 * strlen( menu_labels[ i ] ) - 24, 220 + i * 30 + 10, color_white );
        }
    }
    text_centered( 320, COLOR_DIM, "D-PAD CHOOSES  START BEGINS" );
}

// a dimmed board with a heading and a line below it
void draw_overlay( const char* heading, const char* line )
{
    fill_rect( 0, 0, screen_width, screen_height, COLOR_SHADE );
    title_centered( 120, 3, color_white, heading );
    if( line )
        text_centered( 200, color_white, line );
}

// the words for what ended the game
const char* ending_text( enum Ending e )
{
    switch( e )
    {
        case END_WALL: return "YOU HIT THE WALL";
        case END_SELF: return "YOU ATE YOURSELF";
        case END_FULL: return "YOU FILLED THE BOARD";
    }
    return "";
}

// the picture of the game (changes nothing in it)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    if( g->state == STATE_TITLE )
    {
        draw_title( g );
        return;
    }

    int dying = g->state == STATE_DYING;

    draw_board();
    put( R_FOOD, cell_center_x( g->food ), cell_center_y( g->food ), color_white );
    draw_snake( &g->snake, dying || g->state == STATE_GAME_OVER, dying && ( g->timer / 8 ) % 2 );
    draw_hud( g );

    if( g->state == STATE_PAUSED )
        draw_overlay( "PAUSED", "START TO CONTINUE" );
    else if( g->state == STATE_GAME_OVER )
    {
        draw_overlay( "GAME OVER", ending_text( g->ending ) );

        char line[ 32 ];
        char number[ 16 ];
        strcpy( line, "SCORE " );
        itoa( g->score, number, 10 );
        strcat( line, number );
        text_centered( 230, COLOR_TITLE, line );
        text_centered( 300, COLOR_DIM, "PRESS START" );
    }
}

// ---------------------------------------------------------------------------------------- the program

int main( void )
{
    define_regions();
    sfx_init();
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
    return 0;
}

// snake.c -- Snake in C: the finished game of chapter 11.
//
//   title      UP / DOWN choose PLAY or DEMO (the computer plays); START begins; the high scores are shown
//   play       the d-pad steers; apples make the snake grow, score and speed up; START pauses
//   paused     START resumes
//   dying      the snake is frozen for a moment, blinking, after a wall or its own body
//   entry      a score that makes the table of five asks for three initials (UP / DOWN letter, LEFT / RIGHT place)
//   game over  the score, what killed the snake and the table; START returns to the title
//
// The table is loaded from the memory card when the game starts and saved to it after each new entry
// (scores.h). Build with -DDEMO_SAVES=1 to let the demo's games enter the table too: that is how the
// card is tested without a human.
#title "snake"

#include "video.h"
#include "time.h"
#include "input.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "sfx.h"
#include "scores.h"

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

#ifndef DEMO_SAVES
#define DEMO_SAVES    0                     // 1: games the computer plays enter the high scores (for tests)
#endif

#define COLOR_BOARD   make_color_rgb( 22, 34, 26 )
#define COLOR_BORDER  make_color_rgb( 70, 110, 80 )
#define HEAD_R 170                          // the snake shades from the tail's colour to the head's
#define HEAD_G 255
#define HEAD_B 120
#define TAIL_R 40
#define TAIL_G 150
#define TAIL_B 90
#define COLOR_HEAD    make_color_rgb( HEAD_R, HEAD_G, HEAD_B )
#define COLOR_TAIL    make_color_rgb( TAIL_R, TAIL_G, TAIL_B )
#define COLOR_DEAD    make_color_rgb( 230, 70, 60 )
#define COLOR_TITLE   make_color_rgb( 150, 240, 110 )
#define COLOR_DIM     make_color_rgb( 150, 170, 150 )
#define COLOR_SHADE   make_color_rgba( 0, 0, 0, 190 )
#define COLOR_GOLD    make_color_rgb( 255, 214, 80 )
#define COLOR_WARN    make_color_rgb( 240, 170, 70 )

// ---------------------------------------------------------------------------------------- types

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_DYING, STATE_ENTRY, STATE_GAME_OVER };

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
    Card        card;           // the high-score table and what the card was like
    int         rank;           // the place this game's score takes in the table (SCORE_COUNT: none)
    int         name[ NAME_LEN ];   // the initials being entered
    int         cursor;         // which of them
    int         saved;          // 1 if the table was written to the card after this game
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
    g->rank = SCORE_COUNT;
    g->saved = 0;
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

        case STATE_ENTRY:
            for( int i = 0; i < NAME_LEN; i++ )
                g->name[ i ] = 'A';
            g->cursor = 0;
            g->timer = 0;
            sfx_play( FX_HISCORE );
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

// where the game goes when it is over: a score that makes the table asks for initials; the demo's
// games do not count (unless a test asks for it) and go back to the title
void end_of_game( Game* g )
{
    if( g->bot && !DEMO_SAVES )
    {
        change_state( g, STATE_TITLE );
        return;
    }

    g->rank = scores_rank( &g->card.data, g->score );
    change_state( g, g->rank < SCORE_COUNT ? STATE_ENTRY : STATE_GAME_OVER );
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
        end_of_game( g );
    }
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

// the initials are done: the score enters the table and the table goes to the card
void finish_entry( Game* g )
{
    scores_insert( &g->card.data, g->rank, g->score, g->name );
    g->saved = card_save( &g->card );
    change_state( g, STATE_GAME_OVER );
}

// UP and DOWN change the letter (and repeat while held), LEFT / RIGHT / A / B move between the three,
// A on the last one and START finish
void update_entry( Game* g )
{
    const Pad* p = &g->pad;
    int* letter = &g->name[ g->cursor ];

    g->timer++;                                     // for the blinking of the cursor

    if( pad_repeat( p, PAD_UP, 20, 6 ) )
    {
        *letter = *letter == 'Z' ? 'A' : *letter + 1;
        sfx_play( FX_TURN );
    }
    if( pad_repeat( p, PAD_DOWN, 20, 6 ) )
    {
        *letter = *letter == 'A' ? 'Z' : *letter - 1;
        sfx_play( FX_TURN );
    }

    if( pad_pressed( p, PAD_RIGHT ) && g->cursor < NAME_LEN - 1 )
        g->cursor++;
    if( ( pad_pressed( p, PAD_LEFT ) || pad_pressed( p, PAD_B ) ) && g->cursor > 0 )
        g->cursor--;

    if( pad_pressed( p, PAD_A ) )
    {
        if( g->cursor < NAME_LEN - 1 )
            g->cursor++;
        else
            finish_entry( g );
    }
    else if( pad_pressed( p, PAD_START ) )
        finish_entry( g );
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
        case STATE_ENTRY:     update_entry( g );     break;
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

// the snake, from the tail to the head, each cell a little lighter than the one before. A dead snake
// has crossed eyes and blinks between its colours and red.
//
// The body is the bulk of the drawing (up to 540 cells), so it is drawn the cheap way: the texture and region
// are selected once for all of it, the ring is walked by an index instead of asking for each cell, and the shade
// is integer arithmetic. Only the colour and the position change from one segment to the next.
void draw_snake( const Snake* s, int dead, int red )
{
    int n = s->length;
    int index = snake_index( s, 0 );

    select_texture( TEX_SNAKE );
    select_region( R_BODY );

    for( int i = 0; i < n; i++ )
    {
        if( i > 0 && i < n - 1 )                    // the body: all but the tail (i = 0) and the head (i = n - 1)
        {
            int color = red ? COLOR_DEAD : make_color_rgb( TAIL_R + ( HEAD_R - TAIL_R ) * i / n,
                                                           TAIL_G + ( HEAD_G - TAIL_G ) * i / n,
                                                           TAIL_B + ( HEAD_B - TAIL_B ) * i / n );
            set_multiply_color( color );
            draw_region_at( BOARD_X + s->cells[ index ].x * CELL + CELL / 2,
                            BOARD_Y + s->cells[ index ].y * CELL + CELL / 2 );
        }
        if( ++index == MAX_LEN )
            index = 0;
    }
    set_multiply_color( color_white );

    // the tail points away from the cell in front of it, the head the way the snake is going
    Cell tail = snake_cell( s, 0 );
    Cell head = snake_head( s );
    put_rotated( R_TAIL, cell_center_x( tail ), cell_center_y( tail ), cell_angle( snake_cell( s, 1 ), tail ),
                 red ? COLOR_DEAD : COLOR_TAIL );
    put_rotated( dead ? R_DEAD : R_HEAD, cell_center_x( head ), cell_center_y( head ), s->dir * HALF_PI,
                 red ? COLOR_DEAD : COLOR_HEAD );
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

// a number as text, right-aligned so that its last digit is at the column ending at x_right
void number_right( int x_right, int y, int color, int value )
{
    char number[ 16 ];
    itoa( value, number, 10 );
    text_at( x_right - strlen( number ) * bios_character_width, y, color, number );
}

// the table of high scores: a heading and five lines (rank, initials, score), one of them highlighted
void draw_scores( const SaveData* d, int y, int highlight )
{
    text_centered( y, COLOR_TITLE, "HIGH SCORES" );

    for( int i = 0; i < SCORE_COUNT; i++ )
    {
        int  color = i == highlight ? COLOR_GOLD : color_white;
        int  line_y = y + 26 + i * 20;
        char rank[ 4 ] = { '1' + i, '.', 0 };
        char name[ NAME_LEN + 1 ];

        for( int j = 0; j < NAME_LEN; j++ )
            name[ j ] = d->scores[ i ].name[ j ];
        name[ NAME_LEN ] = 0;

        text_at( 224, line_y, color, rank );
        text_at( 264, line_y, color, name );
        number_right( 416, line_y, color, d->scores[ i ].score );
    }
}

// the line about the card: normal if all is well, amber if scores will not be kept
void draw_card_status( const Card* card, int y )
{
    int ok = card->status == CARD_OK || card->status == CARD_BLANK;
    text_centered( y, ok ? COLOR_DIM : COLOR_WARN, card_status_text( card->status ) );
}

// the title screen
void draw_title( const Game* g )
{
    title_centered( 10, 4, COLOR_TITLE, "SNAKE" );

    for( int i = 0; i < 2; i++ )
    {
        int y = 104 + i * 24;
        text_centered( y, i == g->menu ? color_white : COLOR_DIM, menu_labels[ i ] );
        if( i == g->menu )
            put( R_FOOD, 320 - 5 * strlen( menu_labels[ i ] ) - 24, y + 10, color_white );
    }

    draw_scores( &g->card.data, 170, -1 );
    draw_card_status( &g->card, 306 );
    text_centered( 336, COLOR_DIM, "D-PAD CHOOSES  START BEGINS" );
}

// the name entry screen: three big letters, the one being changed underlined
void draw_entry( const Game* g )
{
    char line[ 40 ];
    char number[ 16 ];

    title_centered( 24, 4, COLOR_GOLD, "NEW HIGH SCORE" );

    strcpy( line, "SCORE " );
    itoa( g->score, number, 10 );
    strcat( line, number );
    strcat( line, "   PLACE " );
    itoa( g->rank + 1, number, 10 );
    strcat( line, number );
    text_centered( 124, color_white, line );

    for( int i = 0; i < NAME_LEN; i++ )
    {
        char letter[ 2 ] = { g->name[ i ], 0 };
        int  x = 200 + i * 80;

        text_scaled_at( x, 170, 6, color_white, letter );
        if( i == g->cursor && ( g->timer / 20 ) % 2 == 0 )
            fill_rect( x, 300, 60, 6, COLOR_GOLD );
    }
    text_centered( 336, COLOR_DIM, "UP/DOWN LETTER  LEFT/RIGHT MOVE  START OK" );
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

// the game over screen: what happened, the score, and the table with this game's entry highlighted
void draw_game_over( const Game* g )
{
    char line[ 32 ];
    char number[ 16 ];

    fill_rect( 0, 0, screen_width, screen_height, COLOR_SHADE );
    title_centered( 20, 3, color_white, "GAME OVER" );
    text_centered( 96, color_white, ending_text( g->ending ) );

    strcpy( line, "SCORE " );
    itoa( g->score, number, 10 );
    strcat( line, number );
    text_centered( 122, COLOR_TITLE, line );

    draw_scores( &g->card.data, 166, g->rank );

    if( g->saved )
        text_centered( 306, COLOR_DIM, "SCORE SAVED TO THE MEMORY CARD" );
    else
        draw_card_status( &g->card, 306 );
    text_centered( 336, COLOR_DIM, "PRESS START" );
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
    if( g->state == STATE_ENTRY )
    {
        draw_entry( g );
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
        draw_game_over( g );
}

// ---------------------------------------------------------------------------------------- the program

int main( void )
{
    define_regions();
    sfx_init();
    card_load( &game.card );
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
    return 0;
}

// dbg.h -- a debugging toolbox for the programs of chapter 17.
//
// With -D DEBUG=1 these are real: a watch overlay, ASSERT, a frame stepper and a cycle meter.  Without
// it every macro is an empty statement, so the same source is the release build and nothing is left
// in the cartridge.  Include it after video.h, time.h and input.h.
//
//   DBG_BEGIN()      first thing in the frame: L pauses and resumes, R steps one frame when paused
//   DBG_INT( x )     show "x: value" in the overlay (call it between DBG_BEGIN and DBG_END)
//   DBG_END()        last thing before end_frame(): draws the overlay, remembers the cycles used
//   ASSERT( c )      if c is false, stop and show the file, the line and the condition
#ifndef DBG_H
#define DBG_H

#ifdef DEBUG

#include "string.h"

#define DBG_X        360
#define DBG_FRAME_CYCLES 250000

int dbg_row = 0;             // the next free row of the overlay
int dbg_paused = 0;          // 1 while the game is held
int dbg_last_cycles = 0;     // the cycles the previous frame had used when it reached DBG_END

// one line of the overlay: "label: value"
void dbg_int( char* label, int value )
{
    char line[ 40 ];
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
    set_multiply_color( color_yellow );
    print_at( DBG_X, 8 + dbg_row * 20, line );
    set_multiply_color( color_white );
    dbg_row++;
}

// stop for ever with the place of the failed check on the screen
void dbg_fail( char* file, int line, char* condition )
{
    char number[ 16 ];
    itoa( line, number, 10 );

    while( 1 )
    {
        clear_screen( make_color_rgb( 120, 0, 0 ) );
        set_multiply_color( color_white );
        print_at( 8,  8, "ASSERT FAILED" );
        print_at( 8, 48, file );
        print_at( 8, 68, number );
        print_at( 8, 88, condition );
        end_frame();
    }
}

// start of the frame: L holds or releases the game, R lets one frame through while it is held
void dbg_gate( void )
{
    select_gamepad( 0 );

    if( gamepad_button_l() == 1 )
        dbg_paused = !dbg_paused;

    if( dbg_paused )
    {
        set_multiply_color( color_red );
        print_at( DBG_X, 340, "PAUSED: R = step, L = go" );
        set_multiply_color( color_white );
    }

    while( dbg_paused )
    {
        end_frame();                // the screen keeps the last picture: nothing is drawn
        select_gamepad( 0 );

        if( gamepad_button_l() == 1 )
            dbg_paused = 0;
        else if( gamepad_button_r() == 1 )
            break;
    }

    dbg_row = 0;
}

// end of the frame: the cycle meter, then forget the overlay
void dbg_overlay_end( void )
{
    dbg_int( "cycles last frame: ", dbg_last_cycles );
    dbg_int( "percent of budget: ", dbg_last_cycles * 100 / DBG_FRAME_CYCLES );
    dbg_last_cycles = get_cycle_counter();
}

#define DBG_BEGIN()    dbg_gate()
#define DBG_INT( x )   dbg_int( #x ": ", x )
#define DBG_END()      dbg_overlay_end()
#define ASSERT( c )    do { if( !( c ) ) dbg_fail( __FILE__, __LINE__, #c ); } while( 0 )

#else

#define DBG_BEGIN()    ((void)0)
#define DBG_INT( x )   ((void)0)
#define DBG_END()      ((void)0)
#define ASSERT( c )    ((void)0)

#endif

#endif

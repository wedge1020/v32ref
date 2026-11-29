// timers.c -- time in frames: elapsed time, a countdown, blinking text, seconds, and the console's clock.
#title "timers"
#include "video.h"
#include "time.h"
#include "hud.h"

#define COUNTDOWN_FRAMES ( 10 * frames_per_second )     // ten seconds

int main( void )
{
    // the frame counter counts from power-on, so a timer remembers the frame it started on
    int start = get_frame_counter();

    while( 1 )
    {
        int elapsed   = get_frame_counter() - start;
        int remaining = COUNTDOWN_FRAMES - elapsed;
        if( remaining < 0 )
            remaining = 0;

        clear_screen( make_color_rgb( 20, 24, 40 ) );

        // frames and seconds
        draw_int(   8,   8, "frames since start:     ", elapsed );
        draw_int(   8,  28, "whole seconds:          ", elapsed / frames_per_second );
        draw_float( 8,  48, "seconds (float):        ", elapsed * frame_time );
        draw_int(   8,  68, "countdown, frames left: ", remaining );
        draw_int(   8,  88, "countdown, seconds left: ", ( remaining + frames_per_second - 1 ) / frames_per_second );

        // blinking text: on for 30 frames, off for 30 frames
        if( ( elapsed / 30 ) % 2 == 0 )
            print_at( 8, 118, "** BLINK **" );

        // the integer-division pitfall: milliseconds, two ways
        draw_int( 8, 148, "ms, elapsed / 60 * 1000:  ", elapsed / frames_per_second * 1000 );
        draw_int( 8, 168, "ms, elapsed * 1000 / 60:  ", elapsed * 1000 / frames_per_second );

        // the console's clock, with the helpers of time.h
        date_info date;
        time_info time;
        translate_date( get_date(), &date );
        translate_time( get_time(), &time );
        draw_int( 8, 208, "date:  year  ", date.year );
        draw_int( 8, 228, "       month ", date.month );
        draw_int( 8, 248, "       day   ", date.day );
        draw_int( 8, 268, "time:  hours   ", time.hours );
        draw_int( 8, 288, "       minutes ", time.minutes );
        draw_int( 8, 308, "       seconds ", time.seconds );

        end_frame();
    }
    return 0;
}

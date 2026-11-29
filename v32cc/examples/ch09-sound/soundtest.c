// soundtest.c -- a sound-test cartridge: pick a sound, shape it, play it, watch the 16 channels.
//
//   UP / DOWN     pick the sound
//   LEFT / RIGHT  speed (pitch) down / up by 0.1       L / R   volume down / up by 0.1
//   A             play it on a free channel, with that speed and volume
//   B             stop all channels                    X       pause all, or resume all
//   Y             loop on / off for the picked sound   START   back to speed 1.0 and volume 0.5
//
// The loop flag belongs to the sound and is copied to the channel when it starts, so Y affects
// the next A, not a sound that is already playing. The music has its loop start set at the start
// (its intro is not repeated).
#title "sound test"

#include "video.h"
#include "time.h"
#include "input.h"
#include "audio.h"
#include "string.h"
#include "sfx.h"
#include "hud.h"

#define MUSIC_INTRO_SAMPLES 17640         // the length of the intro of music.wav (see make_assets.py)

char* sound_names[ SOUND_COUNT ] = { "beep", "explosion", "jump", "music" };

int   picked    = 0;
float speed     = 1.0;
float volume    = 0.5;           // the SPU's own default for a channel
int   looping[ SOUND_COUNT ];    // our copy of each sound's loop flag
int   all_paused = 0;

// the first channel whose state is stopped, or -1
int free_channel( void )
{
    for( int c = 0; c < sound_channels; c++ )
        if( get_channel_state( c ) == channel_stopped )
            return c;
    return -1;
}

// a float as text with one decimal (the helper of chapter 6 prints more)
void draw_tenths( int x, int y, char* label, float value )
{
    char line[ 32 ];
    char number[ 8 ];
    int tenths = ( int )( value * 10.0 + 0.5 );
    strcpy( line, label );
    itoa( tenths / 10, number, 10 );
    strcat( line, number );
    strcat( line, "." );
    itoa( tenths % 10, number, 10 );
    strcat( line, number );
    print_at( x, y, line );
}

// "pressed now, or held for 20 frames or more and then every 4th frame": a repeat for the pitch keys
int repeat( int button )
{
    return button == 1 || ( button > 20 && button % 4 == 0 );
}

// the pad: change the settings, start and stop sounds
void update( void )
{
    select_gamepad( 0 );

    if( gamepad_up() == 1 )    picked = ( picked + SOUND_COUNT - 1 ) % SOUND_COUNT;
    if( gamepad_down() == 1 )  picked = ( picked + 1 ) % SOUND_COUNT;
    if( repeat( gamepad_left() ) )   speed -= 0.1;
    if( repeat( gamepad_right() ) )  speed += 0.1;
    if( repeat( gamepad_button_l() ) ) volume -= 0.1;
    if( repeat( gamepad_button_r() ) ) volume += 0.1;
    if( speed < 0.1 )   speed = 0.1;
    if( speed > 4.0 )   speed = 4.0;
    if( volume < 0.0 )  volume = 0.0;
    if( volume > 4.0 )  volume = 4.0;

    if( gamepad_button_start() == 1 )
    {
        speed = 1.0;
        volume = 0.5;
    }

    if( gamepad_button_y() == 1 )
    {
        looping[ picked ] = !looping[ picked ];
        select_sound( picked );
        set_sound_loop( looping[ picked ] );
    }

    if( gamepad_button_b() == 1 )
        stop_all_channels();

    if( gamepad_button_x() == 1 )
    {
        if( all_paused )
            resume_all_channels();
        else
            pause_all_channels();
        all_paused = !all_paused;
    }

    if( gamepad_button_a() == 1 )
    {
        int c = free_channel();
        if( c >= 0 )
        {
            // volume and speed first (they belong to the channel), then assign and play
            select_channel( c );
            set_channel_volume( volume );
            set_channel_speed( speed );
            play_sound_in_channel( picked, c );
        }
    }
}

// the settings of the picked sound, and the channels
void draw( void )
{
    char number[ 16 ];

    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, "SOUND TEST" );
    print_at( 8, 28, "UP/DOWN sound  LEFT/RIGHT speed  L/R volume" );
    print_at( 8, 44, "A play  B stop all  X pause/resume  Y loop  START reset" );

    // the picked sound
    int length = get_sound_length( picked );
    print_at( 8, 76, "sound:" );
    print_at( 80, 76, sound_names[ picked ] );
    draw_int( 8, 96, "length:  ", length );
    draw_tenths( 8, 112, "seconds: ", length / 44100.0 );
    print_at( 8, 128, looping[ picked ] ? "loop:    on" : "loop:    off" );

    // what the next A will use
    draw_tenths( 320, 76, "speed:   ", speed );
    draw_tenths( 320, 96, "volume:  ", volume );
    draw_tenths( 320, 112, "global:  ", get_global_volume() );

    // the 16 channels, two columns of eight: number, state, assigned sound, position
    print_at( 8, 160, "ch st sound  position" );
    print_at( 328, 160, "ch st sound  position" );
    for( int c = 0; c < sound_channels; c++ )
    {
        int x = 8 + ( c / 8 ) * 320;
        int y = 184 + ( c % 8 ) * 20;
        int state = get_channel_state( c );
        itoa( c, number, 10 );
        print_at( x, y, number );
        print_at( x + 32, y, state_letter( state ) );
        if( state != channel_stopped )
        {
            itoa( get_channel_sound( c ), number, 10 );
            print_at( x + 64, y, number );
            itoa( get_channel_position( c ), number, 10 );
            print_at( x + 120, y, number );
        }
    }
}

int main( void )
{
    sfx_init();

    // the music loops from the end of its intro; the effects are one-shot (the SPU's default)
    select_sound( SND_MUSIC );
    set_sound_loop_start( MUSIC_INTRO_SAMPLES );
    set_sound_loop( true );
    looping[ SND_MUSIC ] = 1;

    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}

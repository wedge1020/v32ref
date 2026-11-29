// manager.c -- the sound manager of sfx.h at work: effects on their own channels, and music
// that fades in when a scene starts and fades out when it ends.
//
//   title scene:  START begins the play scene        (the music starts silent and fades in)
//   play scene:   A jump   B explosion   X blip      (each effect has its own channel)
//                 START goes back to the title       (the music fades out and stops)
#title "manager"

#include "video.h"
#include "time.h"
#include "input.h"
#include "../ch08-input/pad.h"
#include "audio.h"
#include "string.h"
#include "sfx.h"
#include "hud.h"

#define MUSIC_INTRO_SAMPLES 17640
#define MUSIC_LEVEL         0.6
#define FADE_IN_FRAMES      60
#define FADE_OUT_FRAMES     45

enum Scene { SCENE_TITLE, SCENE_PLAY };

enum Scene scene = SCENE_TITLE;

// leaving a scene and entering the next: the music is started and stopped here, and only here
void change_scene( enum Scene next )
{
    if( next == SCENE_PLAY )
    {
        music_start( SND_MUSIC, MUSIC_INTRO_SAMPLES );
        music_fade_to( MUSIC_LEVEL, FADE_IN_FRAMES );
    }
    else
    {
        music_fade_out( FADE_OUT_FRAMES );
    }
    scene = next;
}

void update( void )
{
    Pad pad;
    pad_read( &pad, 0 );

    if( pad_pressed( &pad, PAD_START ) )
        change_scene( scene == SCENE_TITLE ? SCENE_PLAY : SCENE_TITLE );

    if( scene == SCENE_PLAY )
    {
        if( pad_pressed( &pad, PAD_A ) )  sfx_play( FX_JUMP );
        if( pad_pressed( &pad, PAD_B ) )  sfx_play( FX_EXPLODE );
        if( pad_pressed( &pad, PAD_X ) )  sfx_play( FX_BLIP );
    }

    music_update();
}

void draw( void )
{
    char number[ 16 ];

    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, scene == SCENE_TITLE ? "TITLE: START to play" : "PLAY: A jump  B explosion  X blip  START title" );

    int volume_percent = ( int )( music_volume * 100.0 + 0.5 );
    draw_int( 8, 48, "music volume (percent): ", volume_percent );

    print_at( 8, 88, "ch  what       speed" );
    int shown[ 4 ] = { CH_UI, CH_PLAYER, CH_WORLD, CH_MUSIC };
    char* names[ 4 ] = { "blip", "jump", "explosion", "music" };
    for( int i = 0; i < 4; i++ )
    {
        int ch = shown[ i ];
        int y = 112 + i * 20;
        itoa( ch, number, 10 );
        print_at( 8, y, number );
        print_at( 48, y, state_letter( get_channel_state( ch ) ) );
        print_at( 72, y, names[ i ] );
        int speed_percent = ( int )( get_channel_speed( ch ) * 100.0 + 0.5 );
        itoa( speed_percent, number, 10 );
        print_at( 200, y, number );
    }
}

int main( void )
{
    sfx_init();
    while( 1 )
    {
        update();
        draw();
        end_frame();
    }
    return 0;
}

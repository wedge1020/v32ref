// synth.c -- one tune two ways: V32SYNTH notes, and the same tune recorded as a sound.
//
// #tone reads tune.tone: the song "theme" and the effects "coin" and "jump" become a table of
// notes in ROM, plus one short looped sound per waveform. synth_update(), once a frame, plays them
// on SPU channels 4 to 15. The recorded twin, obj/tune.wav, is the same song played into a WAV by
// MEDIAtoVIRCON (see the Makefile): a 13.7 s track that loops on channel 0.
//
//   A  switch between the synth and the recording
//   B  coin effect     X  jump effect (both from the synth: they play over either one)
#title "ch09 synth"
#tone tunes "tune.tone"
#sound SND_TUNE "obj/tune.wav"

#include "video.h"
#include "time.h"
#include "input.h"
#include "audio.h"
#include "../hud.h"

#define CH_RECORDED 0           // the synth keeps to channels 4-15; 0-3 are ours

bool recorded = false;

void start_recorded()
{
    select_sound( SND_TUNE );
    set_sound_loop( true );         // the WAV is exactly one pass of the loop: it joins cleanly
    set_sound_loop_start( 0 );
    select_channel( CH_RECORDED );  // full volume, normal speed: the channel keeps what it was given
    set_channel_volume( 1.0 );
    set_channel_speed( 1.0 );
    play_sound_in_channel( SND_TUNE, CH_RECORDED );
}

int main( void )
{
    synth_play( tunes_theme );

    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_button_a() == 1 )
        {
            recorded = !recorded;
            if( recorded ) { synth_stop_music(); start_recorded(); }
            else           { stop_channel( CH_RECORDED ); synth_play( tunes_theme ); }
        }
        if( gamepad_button_b() == 1 ) synth_sfx( tunes_coin );
        if( gamepad_button_x() == 1 ) synth_sfx( tunes_jump );

        synth_update();             // advance every voice by one frame

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        print_at( 8, 8, recorded ? "Playing: the recording (VSND, channel 0)"
                                 : "Playing: V32SYNTH notes (channels 4-15)" );
        print_at( 8, 28, "A: switch   B: coin   X: jump" );
        print_at( 8, 56, "In the cartridge:" );
        print_at( 8, 76, "  V32SYNTH song      about 3 KB of notes" );
        print_at( 8, 96, "  its 6 wave sounds  about 22 KB" );
        print_at( 8, 116, "  recorded song      2,419,632 bytes" );
        draw_channels( 8, 160 );
        end_frame();
    }
    return 0;
}

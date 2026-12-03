// sfx.h -- the sound of Starfall: a table of effects, sfx_play(), and one looping music track.
// Adapted from ../pong/sfx.h and ../ch09-sound/sfx.h (chapter 9), with three changes for this game: an effect
// takes ANY free effect channel (there is no fixed channel per effect, since explosions come in bunches and
// must not cut each other); music_start/music_stop/music_pause/music_resume replace the fades (the music starts
// at once and pauses with the game); and the volumes are the ones starfall.md fixes.
//
// Channels 0 to 14 are the effects' pool; channel 15, the last, is the music's alone, as in chapter 9.
// Call sfx_init() once; nothing else needs to know the SPU.
#ifndef SFX_H
#define SFX_H

#include "audio.h"
#include "sounds.h"

#define CH_MUSIC        15          // the music, always the last channel
#define EFFECT_CHANNELS 15          // channels 0 .. 14 take effects
#define MUSIC_VOLUME    0.7         // channel volume of the music (1.0 is the sound as recorded)

// the effects of the game: the index into the table below
enum { FX_SHOOT, FX_BOOM, FX_HURT, FX_CLEAR, FX_COUNT };

// one effect: what to play and how loud
typedef struct
{
    int   sound;           // SND_... from sounds.h
    float volume;          // channel volume
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_SHOOT ] = { SND_SHOOT, 0.35 },
    [ FX_BOOM  ] = { SND_BOOM,  0.60 },
    [ FX_HURT  ] = { SND_HURT,  0.80 },
    [ FX_CLEAR ] = { SND_CLEAR, 0.70 },
};

// at the start of the program
void sfx_init( void )
{
    stop_all_channels();
    set_global_volume( 1.0 );
}

// plays an effect on the first free effect channel and returns the channel, or -1 if all are busy: the
// effect is then dropped, which is what a game wants (a sound that cannot be heard is not worth a cut)
int sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    for( int c = 0; c < EFFECT_CHANNELS; c++ )
    {
        if( get_channel_state( c ) != channel_stopped )
            continue;

        // volume and speed belong to the channel and stay set from its last sound, so set both every time
        select_channel( c );
        set_channel_volume( e->volume );
        set_channel_speed( 1.0 );
        play_sound_in_channel( e->sound, c );
        return c;
    }
    return -1;
}

// starts a track on the music channel, from its beginning, looping; whatever the channel played is cut
void music_start( int sound, float volume )
{
    // looping belongs to the sound, and the channel copies it when it starts to play
    select_sound( sound );
    set_sound_loop( true );

    stop_channel( CH_MUSIC );                       // a channel's sound can only change while it is stopped
    select_channel( CH_MUSIC );
    set_channel_volume( volume );
    set_channel_speed( 1.0 );
    play_sound_in_channel( sound, CH_MUSIC );
}

// stops the music; the next music_start begins again from the start
void music_stop( void )
{
    stop_channel( CH_MUSIC );
}

// pauses the music where it is
void music_pause( void )
{
    pause_channel( CH_MUSIC );
}

// goes on from where music_pause stopped it (and does nothing if the music is not paused)
void music_resume( void )
{
    if( get_channel_state( CH_MUSIC ) == channel_paused )
        play_channel( CH_MUSIC );
}

#endif

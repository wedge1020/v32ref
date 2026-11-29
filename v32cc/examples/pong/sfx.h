// sfx.h -- the sound effects of Pong: an effect table and sfx_play().
// Adapted from ../ch09-sound/sfx.h (chapter 9): the music, the fades and the sound-length helper are
// left out because this game has none, and the table holds Pong's four effects.
#ifndef SFX_H
#define SFX_H

#include "audio.h"
#include "misc.h"
#include "sounds.h"

// every kind of sound has its own channel, so that one never cuts another
#define CH_HIT        0       // paddle hits
#define CH_WALL       1       // wall hits
#define CH_SCORE      2       // points and the end of the match

// the effects of the game: the index into the table below
enum { FX_HIT, FX_WALL, FX_POINT, FX_OVER, FX_COUNT };

// one effect: what to play and how
typedef struct
{
    int   sound;           // SND_... from sounds.h
    int   channel;         // CH_...: where it plays
    float volume;          // channel volume (the SPU's default is 0.5)
    float pitch_spread;    // the speed varies by up to this much either way (0.0 = always the same)
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_HIT   ] = { SND_HIT,   CH_HIT,   0.7, 0.06 },
    [ FX_WALL  ] = { SND_WALL,  CH_WALL,  0.6, 0.04 },
    [ FX_POINT ] = { SND_POINT, CH_SCORE, 0.8, 0.00 },
    [ FX_OVER  ] = { SND_OVER,  CH_SCORE, 0.8, 0.00 },
};

// the master volume of all effects, 0.0 to 1.0
float sfx_volume = 1.0;

// a random number from -1.0 to 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

// at the start of the program
void sfx_init( void )
{
    stop_all_channels();
    set_global_volume( 1.0 );
}

// plays an effect on its channel, restarting it if it is already playing
void sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    // stop first: a channel's sound can only be changed while the channel is stopped,
    // and two effects may share a channel
    stop_channel( e->channel );

    // volume and speed belong to the channel and stay set from the last time, so set both every time
    set_channel_volume( e->volume * sfx_volume );
    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );

    play_sound_in_channel( e->sound, e->channel );
}

#endif

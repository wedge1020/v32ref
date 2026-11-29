// sfx.h -- the sound effects of Snake: an effect table and sfx_play().
// Origin: copied from ../pong/sfx.h (itself from ../ch09-sound/sfx.h, chapter 9); only the table of effects changed.
#ifndef SFX_H
#define SFX_H

#include "audio.h"
#include "misc.h"
#include "sounds.h"

// every kind of sound has its own channel, so that one never cuts another
#define CH_EAT        0       // eating
#define CH_TURN       1       // turns and letters
#define CH_EVENT      2       // dying and high scores

// the effects of the game: the index into the table below
enum { FX_EAT, FX_TURN, FX_DIE, FX_HISCORE, FX_COUNT };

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
    [ FX_EAT     ] = { SND_EAT,     CH_EAT,   0.7, 0.05 },
    [ FX_TURN    ] = { SND_TURN,    CH_TURN,  0.5, 0.08 },
    [ FX_DIE     ] = { SND_DIE,     CH_EVENT, 0.8, 0.00 },
    [ FX_HISCORE ] = { SND_HISCORE, CH_EVENT, 0.8, 0.00 },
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

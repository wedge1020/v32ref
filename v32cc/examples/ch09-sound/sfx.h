// sfx.h -- a small sound manager, used by the examples of this chapter and by the games later on.
//
// It keeps three things in one place, so that the game never says "channel 2" or "volume 0.7":
//   - a table of effects: which sound, on which channel, how loud, how much the pitch may vary;
//   - sfx_play( effect ), which starts one with a little random pitch variation;
//   - music: one looping track on its own channel, with start, stop and fades.
//
// Call sfx_init() once, music_update() once per frame, and nothing else needs to know the SPU.
#ifndef SFX_H
#define SFX_H

#include "audio.h"
#include "misc.h"
#include "sounds.h"

// ---------------------------------------------------------------------------------------- channels

// every kind of sound has its own channel, so that one never cuts another
#define CH_UI         0       // menu blips
#define CH_PLAYER     1       // jumps, shots
#define CH_WORLD      2       // explosions
#define CH_MUSIC      15      // the music, always the last channel

// ---------------------------------------------------------------------------------------- effects

// the effects of the game: the index into the table below
enum { FX_BLIP, FX_JUMP, FX_EXPLODE, FX_COUNT };

// one effect: what to play and how
typedef struct
{
    int   sound;           // SND_... from sounds.h
    int   channel;         // CH_...: where it plays
    float volume;          // channel volume, 0.0 to 8.0 (the SPU's default is 0.5)
    float pitch_spread;    // the speed varies by up to this much either way (0.0 = always the same)
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_BLIP    ] = { SND_BEEP,      CH_UI,     0.6, 0.00 },
    [ FX_JUMP    ] = { SND_JUMP,      CH_PLAYER, 0.5, 0.10 },
    [ FX_EXPLODE ] = { SND_EXPLOSION, CH_WORLD,  1.0, 0.15 },
};

// the master volume of all effects, 0.0 to 1.0 (a game's options screen would set it)
float sfx_volume = 1.0;

// ---------------------------------------------------------------------------------------- helpers

// the length in samples of a sound (the SPU has a port for it, but audio.h has no function)
int get_sound_length( int sound_id )
{
    select_sound( sound_id );
    asm
    {
        "in R0, SPU_SoundLength"
    }
}

// the sound a channel is assigned to (-1 if none yet)
int get_channel_sound( int channel_id )
{
    select_channel( channel_id );
    asm
    {
        "in R0, SPU_ChannelAssignedSound"
    }
}

// a random number from -1.0 to 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

// ---------------------------------------------------------------------------------------- effects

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

// ---------------------------------------------------------------------------------------- music

float music_volume   = 0.0;     // the volume now
float music_target   = 0.0;     // the volume it is heading to
float music_step     = 0.0;     // the change per frame
bool  music_stop_at_zero = false;

// starts a track from the beginning, silent: fade it in with music_fade_to
// loop_start is the sample the loop jumps back to (0 loops the whole sound)
void music_start( int sound, int loop_start )
{
    // looping belongs to the sound: set it before playing, because Play copies it to the channel
    select_sound( sound );
    set_sound_loop( true );
    set_sound_loop_start( loop_start );

    stop_channel( CH_MUSIC );
    music_volume = 0.0;
    music_target = 0.0;
    music_stop_at_zero = false;
    select_channel( CH_MUSIC );
    set_channel_volume( 0.0 );
    set_channel_speed( 1.0 );
    play_sound_in_channel( sound, CH_MUSIC );
}

// changes the volume to target over the given number of frames
void music_fade_to( float target, int frames )
{
    music_target = target;
    music_step = ( target - music_volume ) / frames;
}

// fades out and stops the channel when the volume reaches zero
void music_fade_out( int frames )
{
    music_fade_to( 0.0, frames );
    music_stop_at_zero = true;
}

// stops the music at once
void music_stop( void )
{
    stop_channel( CH_MUSIC );
    music_volume = 0.0;
    music_target = 0.0;
}

// once per frame: moves a fade along
void music_update( void )
{
    if( music_volume == music_target )
        return;

    music_volume += music_step;

    // arrived (or passed it)
    if( ( music_step > 0.0 && music_volume >= music_target ) ||
        ( music_step < 0.0 && music_volume <= music_target ) )
    {
        music_volume = music_target;
        if( music_stop_at_zero && music_volume == 0.0 )
            music_stop();
    }

    select_channel( CH_MUSIC );
    set_channel_volume( music_volume );
}

#endif

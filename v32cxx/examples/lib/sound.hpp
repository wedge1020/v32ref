#pragma once
// sound.hpp: Sound (a sound effect), Music (a looping track on its own channel) and the
// channel helpers they use.
//
// The SPU has 16 channels; a sound is only data until a channel plays it.  The library splits
// them by role: channel 0 is for music, channels 1..15 are the pool the effects share:
// Sound::play() takes the first stopped one.  The SDK's channel functions mostly select the
// channel they are given; the ones that configure "the selected channel" (volume, speed) are
// called right after a select, so nothing here depends on, or cares about, what was selected
// before.

#include "audio.h"

enum SoundLayout {
    MusicChannel = 0,
    FirstEffectChannel = 1,
    LastEffectChannel = 15
};

// The first stopped channel in first..last, or -1 when all are busy.
int findFreeChannel(int first, int last) {
    for (int c = first; c <= last; c++) {
        if (get_channel_state(c) == channel_stopped) return c;
    }
    return -1;
}

// Starts sound "id" on channel c, from the start, with the given volume, speed and looping.
// (Looping is a property of the SOUND that the channel copies when it starts to play.)
void startOnChannel(int c, int id, float volume, float speed, bool loop) {
    stop_channel(c);                 // a channel's sound can only change while it is stopped
    assign_channel_sound(c, id);
    select_channel(c);
    set_channel_volume(volume);
    set_channel_speed(speed);
    select_sound(id);
    set_sound_loop(loop);
    play_channel(c);
}

// One sound effect: which sound, and how loud and how fast to play it.
class Sound {
public:
    int id;            // the number a "#sound" hint gave
    float volume;      // 0 to 8, 1.0 = as recorded
    float speed;       // 1.0 = normal pitch, 2.0 = an octave up (and twice as quick)

    Sound(int soundId = -1, float vol = 1.0) : id(soundId), volume(vol), speed(1.0) {}

    // Plays on the first free effect channel and returns it, or -1 when every channel is busy
    // (the sound is then dropped, which is what a game wants from an effect).
    int play() const { return playAtSpeed(speed); }

    // The same with another pitch for this one play (a small variation keeps repeats lively).
    int playAtSpeed(float s) const {
        int c = findFreeChannel(FirstEffectChannel, LastEffectChannel);
        if (c < 0) return -1;
        startOnChannel(c, id, volume, s, false);
        return c;
    }
};

// A music track: a sound that loops, on a channel of its own.
class Music {
public:
    int id;
    int channel;
    float volume;

    Music(int soundId = -1, float vol = 1.0) : id(soundId), channel(MusicChannel), volume(vol) {}

    // Loop between two sample positions (44100 samples = one second) instead of the whole sound.
    void setLoopPoints(int startSample, int endSample) {
        select_sound(id);
        set_sound_loop_start(startSample);
        set_sound_loop_end(endSample);
    }

    // Starts (or restarts) the track from the beginning, looping.
    void play() { startOnChannel(channel, id, volume, 1.0, true); }

    void pause()  { pause_channel(channel); }
    void resume() { if (get_channel_state(channel) == channel_paused) play_channel(channel); }
    void stop()   { stop_channel(channel); }
    bool playing() { return get_channel_state(channel) == channel_playing; }

    void setVolume(float v) {
        volume = v;
        select_channel(channel);
        set_channel_volume(v);
    }
};

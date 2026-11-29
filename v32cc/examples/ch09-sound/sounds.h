// sounds.h -- the cartridge hints for the sounds of chapter 9. Every program includes it, so that
// the sound numbers (SND_BEEP is 0, SND_EXPLOSION is 1, ...) are the same everywhere.
#ifndef SOUNDS_H
#define SOUNDS_H

#sound SND_BEEP      "assets/beep.wav"
#sound SND_EXPLOSION "assets/explosion.wav"
#sound SND_JUMP      "assets/jump.wav"
#sound SND_MUSIC     "assets/music.wav"

#define SOUND_COUNT 4

#endif

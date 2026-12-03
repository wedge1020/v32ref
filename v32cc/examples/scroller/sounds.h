// sounds.h -- the cartridge hints for the five sounds of Starfall. The sound numbers (SND_THEME is 0, ...)
// follow the order of these lines. Programs that make no sound (steps 1 to 7) leave this header out: every
// #sound goes into the cartridge, used or not (chapter 9).
#ifndef SOUNDS_H
#define SOUNDS_H

#sound SND_THEME "assets/theme.wav"         // the music: a 2.4 second loop in D minor
#sound SND_SHOOT "assets/shoot.wav"         // the ship fires
#sound SND_BOOM  "assets/boom.wav"          // something explodes
#sound SND_HURT  "assets/hurt.wav"          // the ship is hit
#sound SND_CLEAR "assets/clear.wav"         // the level is cleared

#endif

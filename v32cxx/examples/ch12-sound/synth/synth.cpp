// synth.cpp: one tune two ways, V32SYNTH notes and the same tune recorded as a sound.
//
// #tone reads tune.tone: the song "theme" and the effects "coin" and "jump" become a table of notes
// in ROM, plus one short looped sound per waveform. synth_update(), once a frame, plays them on SPU
// channels 4 to 15. The recorded twin, obj/tune.wav, is the same song played into a WAV by
// MEDIAtoVIRCON (see the Makefile): a 13.7 s track that the library's Music loops on channel 0.
//
//   A: switch between the synth and the recording
//   B: coin effect   X: jump effect (both from the synth: they play over either one)

#title "Ch 12: synth"
#version 1.0
#tone tunes "tune.tone"
#sound Tune "obj/tune.wav"

#include "../../lib/gamelib.hpp"

Music recording(Tune, 1.0);     // the whole sound loops: one pass of a looping song joins its start

class SynthScene : public Scene {
public:
    Text t;
    bool recorded;

    SynthScene() : t(), recorded(false) {}

    void enter() { synth_play(tunes_theme); }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) {
            recorded = !recorded;
            if (recorded) { synth_stop_music(); recording.play(); }
            else          { recording.stop(); synth_play(tunes_theme); }
        }
        if (pad.pressed(BtnB)) synth_sfx(tunes_coin);
        if (pad.pressed(BtnX)) synth_sfx(tunes_jump);
        synth_update();         // advance every voice by one frame
    }

    void draw() {
        t.draw(20, 20, recorded ? "PLAYING: THE RECORDING (CHANNEL 0)" : "PLAYING: V32SYNTH NOTES (CHANNELS 4-15)");
        t.draw(20, 44, "A: SWITCH   B: COIN   X: JUMP");
        t.draw(20, 90, "IN THE CARTRIDGE:");
        t.draw(20, 114, "V32SYNTH SONG     ABOUT 3 KB OF NOTES");
        t.draw(20, 138, "ITS 6 WAVE SOUNDS ABOUT 22 KB");
        t.draw(20, 162, "RECORDED SONG     2419632 BYTES");

        // one square per channel, green while it plays
        for (int c = 0; c < 16; c++)
            fillRect(20 + c * 28, 210, 22, 22, get_channel_state(c) == channel_playing ? color_green : color_darkgray);
        t.draw(20, 244, "CHANNELS 0..15");
    }
};

void main() {
    Game game;
    game.run(new SynthScene());
}

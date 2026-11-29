// sound.cpp: Sound effects on the shared channel pool.  A: blip, B: coin at a random pitch,
// X: a long sweep (it keeps its channel busy), Y: fifteen blips at once.  The sixteen channels
// are drawn as squares: grey stopped, green playing, yellow paused.

#title "Ch 12: sound effects"
#version 1.0
#sound Blip "assets/blip.wav"
#sound Coin "assets/coin.wav"
#sound Long "assets/long.wav"

#include "../lib/gamelib.hpp"

Sound blip(Blip, 1.0);
Sound coin(Coin, 0.8);
Sound sweep(Long, 0.7);

class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // what the last play() returned
    int dropped;           // plays that found every channel busy

    SoundScene() : t(), lastChannel(-2), dropped(0) {}

    void note(int channel) {
        lastChannel = channel;
        if (channel < 0) dropped++;
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) note(blip.play());
        if (pad.pressed(BtnB)) note(coin.playAtSpeed(0.7 + game->random.unit() * 0.8));
        if (pad.pressed(BtnX)) note(sweep.play());
        if (pad.pressed(BtnY)) {
            for (int i = 0; i < 15; i++) note(sweep.play());
        }
    }

    void draw() {
        t.draw(20, 20, "A: BLIP   B: COIN (RANDOM PITCH)");
        t.draw(20, 44, "X: LONG SWEEP   Y: 15 SWEEPS");
        t.draw(20, 90, "CHANNELS (0 = MUSIC, 1..15 = EFFECTS)");
        for (int c = 0; c < 16; c++) {
            int state = get_channel_state(c);
            int color = color_darkgray;
            if (state == channel_playing) color = color_green;
            if (state == channel_paused)  color = color_yellow;
            fillRect(20 + c * 36, 120, 30, 30, color);
            t.number(24 + c * 36, 160, c);
        }
        t.draw(20, 220, "LAST PLAY RETURNED");  t.number(300, 220, lastChannel);
        t.draw(20, 246, "DROPPED (ALL BUSY)");  t.number(300, 246, dropped);
    }
};

void main() {
    Game game;
    game.run(new SoundScene());
}

// music.cpp: looping music with loop points.  The track has a 0.5 s intro and a 2.5 s body: it
// plays the intro once, then loops the body.  The bar shows the channel's position; the marker
// is the loop start.  A: play from the start, B: pause / resume, X: stop,
// Up / Down: volume.  Y: loop the WHOLE sound instead (intro included).

#title "Ch 12: music"
#version 1.0
#sound Theme "assets/theme.wav"

#include "../lib/gamelib.hpp"

enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);

class MusicScene : public Scene {
public:
    Text t;
    float volume;

    MusicScene() : t(), volume(0.7) {}

    void enter() { theme.setLoopPoints(LoopStart, LoopEnd); }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) theme.play();
        if (pad.pressed(BtnB)) {
            if (theme.playing()) theme.pause(); else theme.resume();
        }
        if (pad.pressed(BtnX)) theme.stop();
        if (pad.pressed(BtnY)) {
            theme.setLoopPoints(0, ThemeLength - 1);
            theme.play();
        }
        if (pad.repeated(BtnUp, 15, 4) && volume < 1.5)   { volume += 0.1; theme.setVolume(volume); }
        if (pad.repeated(BtnDown, 15, 4) && volume > 0.1) { volume -= 0.1; theme.setVolume(volume); }
    }

    void draw() {
        t.draw(20, 20, "A: PLAY  B: PAUSE/RESUME  X: STOP");
        t.draw(20, 44, "UP/DOWN: VOLUME  Y: LOOP EVERYTHING");

        int state = get_channel_state(MusicChannel);
        t.draw(20, 100, "STATE");
        if (state == channel_playing) t.draw(100, 100, "PLAYING");
        else if (state == channel_paused) t.draw(100, 100, "PAUSED");
        else t.draw(100, 100, "STOPPED");

        int position = get_channel_position(MusicChannel);
        t.draw(20, 130, "POSITION");  t.number(130, 130, position);
        t.draw(20, 156, "VOLUME x100");  t.number(170, 156, volume * 100.0);

        // the bar: 600 pixels for the whole sound; a marker where the loop starts
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};

void main() {
    Game game;
    game.run(new MusicScene());
}

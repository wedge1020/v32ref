// demo.cpp: a tour of the game library: a Game running two Scenes that use Sprite,
// SpriteSheet, Animation, Gamepad, Text, fillRect, Sound and Music.
//
//   v32c++ --silence-unused-args -o obj/demo.c demo.cpp && ./Make.sh
//
// Title: Start begins.  Play: d-pad moves the ship, A plays a blip (random pitch),
// B starts/stops the music, Start goes back to the title.

#title "Game library demo"
#version 1.0
#texture Sheet "assets/sheet.png"
#sound   Blip   "assets/blip.wav"
#sound   Theme  "assets/theme.wav"

#include "../gamelib.hpp"

SpriteSheet sheet(Sheet);       // a file-scope object: built at the top of main()
Sound blip(Blip, 1.0);
Music theme(Theme, 0.8);

// Two scenes that switch to each other: each one's change() names the other class, so the
// first is declared, then both are defined, then their methods.
class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}
    void update();
    void draw();
};

class PlayScene : public Scene {
public:
    Sprite ship;
    Sprite orb;
    Animation spin;
    Text hud;

    PlayScene() : hud(color_white, 1), spin(1, 4, 8) {
        ship = Sprite(sheet, 0);
        ship.pos = Vec2(320.0, 260.0);
        orb = Sprite(sheet, 1);
        orb.pos = Vec2(320.0, 120.0);
        orb.setScale(2.0);
    }

    void enter() { theme.play(); }
    void leave() { theme.stop(); }
    void update();
    void draw();
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void TitleScene::draw() {
    big.drawCentered(120, "LIBRARY DEMO");
    small.drawCentered(220, "PRESS START");
}

void PlayScene::update() {
    Gamepad &pad = game->pad1;
    ship.pos += Vec2(pad.dx(), pad.dy()) * 3.0;
    ship.pos.x = ship.pos.x < 16.0 ? 16.0 : (ship.pos.x > 624.0 ? 624.0 : ship.pos.x);
    if (pad.held(BtnL)) ship.angle -= 0.05;
    if (pad.held(BtnR)) ship.angle += 0.05;
    if (pad.pressed(BtnA)) blip.playAtSpeed(0.8 + game->random.unit() * 0.8);
    if (pad.pressed(BtnB)) {
        if (theme.playing()) theme.stop(); else theme.play();
    }
    if (pad.pressed(BtnStart)) game->change(new TitleScene());

    spin.update();
    orb.region = spin.region();
}

void PlayScene::draw() {
    fillRect(0.0, 320.0, 640.0, 40.0, 0xFF402020);       // a floor
    frameBox(Rect(8.0, 8.0, 624.0, 344.0), 2.0, color_gray);
    orb.draw();
    ship.draw();
    // multi-tile check: every cell of the grid, each centered on its own point
    for (int i = 0; i < 5; i++) {
        Sprite cell(sheet, i);
        cell.pos = Vec2(40 + i * 48, 290);
        cell.draw();
    }
    hud.draw(16, 16, "FRAME");
    hud.number(76, 16, game->frame);
    hud.draw(16, 40, "CYCLES");
    hud.number(86, 40, game->cycles);
}

void main() {
    // Regions: 0 = ship, 1..4 = the four orb frames.  Must be defined before drawing.
    sheet.defineGrid(0, 0, 0, 32, 32, 5, 1);

    Game game;
    game.random.seed(1234);
    game.run(new TitleScene());
}

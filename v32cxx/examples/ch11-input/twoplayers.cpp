// twoplayers.cpp: two players, each with a Gamepad.  A Player owns a pointer to its pad and
// its own ship; the same class and the same code serve pad 1 and pad 2.

#title "Ch 11: two players"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

// One player: a pad, a ship, a score of how often A was pressed.
class Player {
public:
    Gamepad *pad;
    Sprite ship;
    int presses;
    int color;

    Player(Gamepad *p, float x, int c) : pad(p), presses(0), color(c) {
        ship = Sprite(sheet, 0);
        ship.pos = Vec2(x, 200.0);
        ship.tint = c;
        ship.setScale(2.0);
    }

    void update() {
        if (!pad->isConnected) return;
        ship.pos += Vec2(pad->dx(), pad->dy()) * 4.0;
        if (pad->held(BtnL)) ship.angle -= 0.06;
        if (pad->held(BtnR)) ship.angle += 0.06;
        if (pad->pressed(BtnA)) presses++;
    }

    void draw(int hudX) {
        Text t(color, 1);
        if (pad->isConnected) {
            ship.draw();
            t.draw(hudX, 10, "PRESSES");
            t.number(hudX + 80, 10, presses);
        } else {
            t.draw(hudX, 10, "NOT CONNECTED");
        }
    }
};

class TwoScene : public Scene {
public:
    Player *p1;
    Player *p2;

    TwoScene() : p1(0), p2(0) {}
    ~TwoScene() { delete p1; delete p2; }

    void enter() {
        p1 = new Player(&game->pad1, 160.0, color_cyan);
        p2 = new Player(&game->pad2, 480.0, color_orange);
    }
    void update() { p1->update(); p2->update(); }
    void draw() { p1->draw(20); p2->draw(380); }
};

void main() {
    sheet.defineCentered(0, 0, 0, 32, 32);
    Game game;
    game.run(new TwoScene());
}

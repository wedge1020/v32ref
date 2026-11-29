// gamepad.cpp: the Gamepad class.  A table of every control (raw count, held, pressed,
// released) and a menu cursor moved with auto-repeat.

#title "Ch 11: the Gamepad class"
#version 1.0

#include "../lib/gamelib.hpp"

class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // how many times A was pressed
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // auto-repeat: first move at once, then after 20 frames, then every 5 frames
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};

void main() {
    Game game;
    game.run(new PadScene());
}

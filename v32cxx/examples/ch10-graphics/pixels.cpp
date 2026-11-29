// pixels.cpp: running out of GPU pixels, not CPU cycles.  Up / Down change how many big
// (5x zoomed, 160 x 160) translucent blocks are drawn each frame.  The GPU's budget is
// 2,073,600 pixels; the HUD is drawn last, so it is the first thing to disappear.

#title "Ch 10: running out of pixels"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

class PixelScene : public Scene {
public:
    Text t;
    Sprite block;
    int count;

    PixelScene() : t(), count(0) {
        block = Sprite(sheet, 2);
        block.setScale(5.0);
        block.tint = 0x30FFFFFF;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 15, 6))   count += 5;
        if (game->pad1.repeated(BtnDown, 15, 6) && count > 0) count -= 5;
    }

    void draw() {
        for (int i = 0; i < count; i++) {
            block.pos = Vec2(80 + (i % 6) * 96, 80 + ((i / 6) % 3) * 100);
            block.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);
        t.draw(8, 2, "BLOCKS");
        t.number(80, 2, count);
        t.draw(140, 2, "PIXELS");
        t.number(220, 2, count * 29440 + 115200);
    }
};

void main() {
    sheet.defineCentered(2, 64, 0, 32, 32);
    Game game;
    game.run(new PixelScene());
}

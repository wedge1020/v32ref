// budget.cpp: the GPU's pixel budget.  Up / Down change how many 32 x 32 sprites are drawn
// each frame (100 at a time).  The budget is 2,073,600 pixels a frame; run it with
// v32sim --frame-stats to see the real spending.

#title "Ch 10: the pixel budget"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

class BudgetScene : public Scene {
public:
    Text t;
    Sprite gem;
    int count;

    BudgetScene() : t(), count(0) { gem = Sprite(sheet, 3); }

    void update() {
        if (game->pad1.repeated(BtnUp, 15, 3))   count += 100;
        if (game->pad1.repeated(BtnDown, 15, 3) && count > 0) count -= 100;
    }

    void draw() {
        // sprites in rows of 20, 32 pixels apart, eleven rows; past 220 sprites they overdraw
        for (int i = 0; i < count; i++) {
            gem.pos = Vec2(16 + (i % 20) * 32, 344 - ((i / 20) % 11) * 32);
            gem.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);       // the HUD is drawn LAST, so it is the first to go
        t.draw(8, 2, "SPRITES");
        t.number(100, 2, count);
        t.draw(160, 2, "PIXELS");
        t.number(240, 2, count * 1024);
    }
};

void main() {
    sheet.defineCentered(3, 96, 0, 32, 32);
    Game game;
    game.run(new BudgetScene());
}

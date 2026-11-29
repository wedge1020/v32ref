// sprites.cpp: the draw modes of Sprite: plain, zoomed, stretched, rotated, rotozoomed,
// tinted, and additive blending.

#title "Ch 10: drawing"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

enum Regions { Ship, Glow, Block, Gem };

class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // plain
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // zoomed
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // stretched
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // a quarter turn: points right
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // rotozoomed
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // half transparent
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // alpha blending: a soft spot
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};

void main() {
    sheet.defineCentered(Ship, 0, 0, 32, 32);
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    Game game;
    game.run(new DrawScene());
}

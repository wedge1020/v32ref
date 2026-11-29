// regions.cpp: defining regions with SpriteSheet, and what the hotspot does.
// Left: the ship drawn at a crosshair with its hotspot at the CENTER, then at the TOP-LEFT.
// Right: the 4 orb frames and 8 tiles that defineGrid() cut out of the sheet.

#title "Ch 10: regions"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

enum Regions { Ship, Glow, Block, Gem, OrbFirst, ShipCorner = 20, TileFirst = 30 };

class RegionScene : public Scene {
public:
    Text t;
    RegionScene() : t() {}
    void update() {}

    void draw() {
        // a crosshair at (120, 120) and (120, 260): the drawing point
        fillRect(100, 120, 40, 1, color_red);  fillRect(120, 100, 1, 40, color_red);
        fillRect(100, 260, 40, 1, color_red);  fillRect(120, 240, 1, 40, color_red);

        Sprite centered(sheet, Ship);
        centered.pos = Vec2(120, 120);
        centered.draw();
        Sprite corner(sheet, ShipCorner);
        corner.pos = Vec2(120, 260);
        corner.draw();
        t.draw(20, 20, "HOTSPOT: CENTER");
        t.draw(20, 300, "HOTSPOT: TOP-LEFT");

        // every region of the grid in a row (the orb), then the tiles
        for (int i = 0; i < 4; i++) {
            Sprite orb(sheet, OrbFirst + i);
            orb.pos = Vec2(300 + i * 48, 120);
            orb.draw();
        }
        for (int i = 0; i < 8; i++) {
            Sprite tile(sheet, TileFirst + i);
            tile.pos = Vec2(300 + i * 24, 260);
            tile.draw();
        }
        t.draw(300, 20, "defineGrid: 4 ORBS");
        t.draw(300, 300, "defineGrid: 8 TILES");
    }
};

void main() {
    // A region is defined once, before anything is drawn from it.
    sheet.defineCentered(Ship, 0, 0, 32, 32);            // hotspot at the middle
    sheet.define(ShipCorner, 0, 0, 32, 32, 0, 0);        // the same pixels, hotspot top-left
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    sheet.defineCentered(Gem, 96, 0, 32, 32);
    sheet.defineGrid(OrbFirst, 128, 0, 32, 32, 4, 1);    // regions 4, 5, 6, 7
    sheet.defineGrid(TileFirst, 0, 32, 16, 16, 8, 1);    // regions 30 .. 37

    Game game;
    game.run(new RegionScene());
}

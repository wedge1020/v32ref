// step1.cpp: the sprite sheet, Cell and Grid.  A snake and an apple placed by hand.

#title "Snake step 1"
#texture Sheet "../assets/snake.png"

#include "../../lib/gamelib.hpp"
#include "../grid.hpp"

enum Region { RegBody, RegFood, RegHead, RegHeadDown, RegHeadLeft, RegHeadUp, RegDead };

// Seven 20 x 20 tiles in a row, one region each, hotspot at the middle of the tile.  The SDK's
// define_region() takes the hotspot in TEXTURE coordinates, so it is x + 10, not 10.
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

SpriteSheet sheet(Sheet);

class ShowScene : public Scene {
public:
    Grid   grid;
    Sprite brush;
    Cell   body[4];

    ShowScene() {
        brush = Sprite(sheet, RegBody);
        for (int i = 0; i < 4; i++) body[i] = Cell(10 + i, 8);
    }

    void update() {}

    void draw() {
        for (int i = 0; i < 3; i++) {
            brush.region = RegBody;
            brush.pos = grid.center(body[i]);
            brush.draw();
        }
        brush.region = RegHead + DirRight;
        brush.pos = grid.center(body[3]);
        brush.draw();

        brush.region = RegFood;
        brush.pos = grid.center(Cell(20, 8));
        brush.draw();
    }
};

void main() {
    defineRegions();
    Game game;
    game.run(new ShowScene());
}

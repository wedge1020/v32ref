// text.cpp: the Text class: colors, scales, new lines, alignment and padded numbers.

#title "Ch 10: text"
#version 1.0

#include "../lib/gamelib.hpp"

class TextScene : public Scene {
public:
    Text plain;
    Text yellow;
    Text big;
    Text score;

    TextScene() : plain(), yellow(color_yellow, 2), big(color_cyan, 4), score(color_green, 2) {}
    void update() {}

    void draw() {
        plain.draw(20, 20, "SCALE 1, WHITE.\nA SECOND LINE.");
        yellow.draw(20, 80, "SCALE 2, YELLOW");
        big.drawCentered(130, "SCALE 4");
        plain.drawCentered(230, "CENTERED");
        plain.drawRight(620, 20, "RIGHT-ALIGNED");
        score.draw(20, 280, "SCORE");
        score.numberPadded(140, 280, 420, 6);
        plain.draw(20, 330, "lower case works too: the BIOS font has it");
    }
};

void main() {
    Game game;
    game.run(new TextScene());
}

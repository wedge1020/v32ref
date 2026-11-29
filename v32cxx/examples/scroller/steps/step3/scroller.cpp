// scroller.cpp: "Starfall", a side-scrolling shooter in C++ for Vircon32.
//
//   v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
//
// D-pad flies the ship, A fires, Start pauses.  Layout: camera.hpp, layers.hpp, tilemap.hpp
// (the backdrop and the ground), entity.hpp, actors.hpp and actors.cpp (the things that move),
// levels.hpp (the levels as data), world.hpp (a level being played).  This file has the cartridge
// hints, the shared resources and the scenes.

#title "Starfall"
#version 1.0
#texture Sheet "../../assets/sheet.png"
#texture Backdrop "../../assets/backdrop.png"

#include "../../../lib/gamelib.hpp"

// Resources every class may use.  File-scope objects are built at the top of main().
SpriteSheet sheet(Sheet);
SpriteSheet backdropSheet(Backdrop);

#include "../../assets/layout.hpp"
#include "camera.hpp"
#include "layers.hpp"
#include "../../assets/terrain1.hpp"
#include "tilemap.hpp"
#include "levels.hpp"
#include "entity.hpp"
#include "actors.hpp"
#include "world.hpp"
#include "actors.cpp"

// A level being played.  It owns a World, so starting it again means making a new PlayScene.
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
    }

    void update();
    void draw() { world.draw(); }
};

void PlayScene::update() {
    world.update();
}

void main() {
    defineSheetRegions(sheet);
    defineBackdropRegions(backdropSheet);
    Game game;
    game.run(new PlayScene());
}

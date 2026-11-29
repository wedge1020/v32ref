//@file 1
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
#texture Sheet "@ASSETS@/sheet.png"
#texture Backdrop "@ASSETS@/backdrop.png"
//@ 5
#sound Theme   "@ASSETS@/theme.wav"
#sound ShootFx "@ASSETS@/shoot.wav"
#sound BoomFx  "@ASSETS@/boom.wav"
#sound HurtFx  "@ASSETS@/hurt.wav"
#sound ClearFx "@ASSETS@/clear.wav"
//@ end

#include "@LIB@/gamelib.hpp"

// Resources every class may use.  File-scope objects are built at the top of main().
SpriteSheet sheet(Sheet);
SpriteSheet backdropSheet(Backdrop);
//@ 5
Music theme(Theme, 0.7);
Sound shootFx(ShootFx, 0.35);
Sound boomFx(BoomFx, 0.6);
Sound hurtFx(HurtFx, 0.8);
Sound clearFx(ClearFx, 0.7);
//@ end

#include "@ASSETS@/layout.hpp"
#include "camera.hpp"
#include "layers.hpp"
//@ 2
#include "@ASSETS@/terrain1.hpp"
//@ 5
#include "@ASSETS@/terrain2.hpp"
//@ end
#include "tilemap.hpp"
#include "levels.hpp"
//@ 3
#include "entity.hpp"
#include "actors.hpp"
//@ end
//@ end
#include "world.hpp"
//@ 3
#include "actors.cpp"
//@ end

//@ 5
class PlayScene;

// The title screen: a slow parallax backdrop and a prompt.
class TitleScene : public Scene {
public:
    Camera camera;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    Text big;
    Text small;

    TitleScene()
        : camera(1.0), stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35), big(color_yellow, 4),
          small(color_white, 1) {}

    void update();
    void draw();
};

// The end: shown after the last level or after the last life.
class EndScene : public Scene {
public:
    bool won;
    int score;
    Text big;
    Text small;

    EndScene(bool victory, int points) : won(victory), score(points), big(color_yellow, 3), small(color_white, 1) {}
    void update();
    void draw();
};
//@ end

// A level being played.  It owns a World, so starting it again means making a new PlayScene.
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;
//@ 5
    bool paused;
//@ end

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
//@ 5
        , paused(false)
//@ end
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
//@ 5
        theme.play();
//@ end
    }
//@ 5
    void leave() { theme.stop(); }
//@ end

    void update();
    void draw() { world.draw(); }
};

void PlayScene::update() {
//@ 5
    if (game->pad1.pressed(BtnStart)) {
        paused = !paused;
        if (paused) theme.pause(); else theme.resume();
    }
    if (paused) return;
//@ end
    world.update();
//@ 5
    if (world.cleared()) {
        if (levelNumber + 1 < 2) game->change(new PlayScene(levelNumber + 1, world.score, world.lives));
        else game->change(new EndScene(true, world.score));
    } else if (world.lost()) {
        game->change(new EndScene(false, world.score));
    }
//@ end
}
//@ 5

void TitleScene::update() {
    camera.update();
    if (game->pad1.pressed(BtnStart) || game->pad1.pressed(BtnA)) game->change(new PlayScene());
}

void TitleScene::draw() {
    stars.draw(camera);
    mountains.draw(camera);
    big.drawCentered(110, "STARFALL");
    small.drawCentered(200, "D-PAD: FLY    A: FIRE    START: PAUSE");
    if ((game->frame / 30) % 2 == 0) small.drawCentered(260, "PRESS START");
}

void EndScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void EndScene::draw() {
    big.drawCentered(110, won ? "YOU WIN" : "GAME OVER");
    small.drawCentered(190, "SCORE");
    small.numberPadded((screen_width - 6 * small.charWidth()) / 2, 215, score, 6);
    small.drawCentered(280, "PRESS START");
}
//@ end

void main() {
    defineSheetRegions(sheet);
    defineBackdropRegions(backdropSheet);
    Game game;
//@ 1-4
    game.run(new PlayScene());
//@ end
//@ 5
    game.run(new TitleScene());
//@ end
}

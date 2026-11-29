// scenes.cpp: the library's Game and Scene classes: a title, a play scene and a game-over scene
// that switch to one another.  Play: a ball bounces for five seconds; A on the title starts.

#title "Ch 9: scenes"
#version 1.0

#include "../lib/gamelib.hpp"

class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void main() {
    Game game;
    game.run(new TitleScene());
}

// handmade.cpp: a Scene base class and a Game loop written from scratch, no library.
// Two scenes: a counter that counts frames, and a bouncing box; Start switches between them.

#title "Ch 9: scenes by hand"
#version 1.0

#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

// One screen of the game.  A pure virtual class: it only says what a scene can be asked to do.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};

class Game;

// Owns the current scene and runs the loop.
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // switch BETWEEN frames, never in the middle of one
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};

Game game;                                   // a file-scope object: built when main() starts

class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // the BIOS texture's one white pixel
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}

void main() {
    game.run(new CountScene());
}

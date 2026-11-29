#pragma once
// scene.hpp: Scene (one screen of the game) and Game (the loop that runs scenes).
//
// A game is a few screens (title, play, game over) and one loop that gives every frame to the
// current one.  Scene is the abstract base class of the screens; Game owns what all of them
// share (the two gamepads, the random numbers, the frame counter) and the frame loop.

#include "time.h"
#include "vec2.hpp"
#include "random.hpp"
#include "timer.hpp"
#include "gamepad.hpp"

class Game;

// One screen of the game.  Derive from it and override update() and draw().
class Scene {
public:
    Game *game;               // set by Game when the scene becomes the current one

    Scene() : game(0) {}
    virtual ~Scene() {}

    virtual void enter() {}   // the scene has just become current
    virtual void leave() {}   // another scene is about to take over
    virtual void update() = 0;   // one step of the game logic (inputs are already read)
    virtual void draw() = 0;     // paint the frame (the screen is already cleared)
};

// The frame loop and the objects scenes share.
class Game {
public:
    Gamepad pad1;
    Gamepad pad2;
    Random random;
    int frame;                // frames since run() started
    int cycles;               // CPU cycles the previous frame used, before its end_frame()
    int background;           // the color the screen is cleared to every frame

    Game() : pad1(0), pad2(1), frame(0), cycles(0), background(color_black),
             current(0), pending(0), pendingOwned(false), currentOwned(false), quitting(false) {}

    ~Game() {
        if (current != 0) {
            current->leave();
            if (currentOwned) delete current;
        }
    }

    // Asks for another scene from the start of the next frame.  If "owned" is true (the
    // default) Game deletes the scene it replaces, so pass one made with "new"; pass false for
    // a scene that lives elsewhere (a global, or a local of main()).
    void change(Scene *next, bool owned = true) {
        pending = next;
        pendingOwned = owned;
    }

    void quit() { quitting = true; }

    // Runs "first" and then whichever scenes it asks for, one frame at a time, until quit().
    void run(Scene *first, bool owned = true) {
        change(first, owned);
        while (!quitting) {
            switchIfRequested();
            pad1.update();
            pad2.update();
            current->update();
            clear_screen(background);
            current->draw();
            cycles = get_cycle_counter();     // how much of the 250,000 this frame used
            end_frame();
            frame++;
        }
    }

private:
    Scene *current;
    Scene *pending;
    bool pendingOwned;
    bool currentOwned;
    bool quitting;

    void switchIfRequested() {
        if (pending == 0) return;
        if (current != 0) {
            current->leave();
            if (currentOwned) delete current;
        }
        current = pending;
        currentOwned = pendingOwned;
        pending = 0;
        current->game = this;
        current->enter();
    }
};

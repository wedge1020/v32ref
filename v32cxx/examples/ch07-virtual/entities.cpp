// entities.cpp: an entity hierarchy: one base class, virtual update() and draw()
#title "entities"
#include "time.h"
#include "video.h"
#include "input.h"
#include "math.h"
#include "string.h"
#include "../ch06-classes/draw.hpp"
#include "../ch06-classes/vec2.hpp"

enum Limits { MaxEntities = 12, Size = 14 };

int sparks_freed = 0;                    // how many Sparks were destroyed (through the base class)

// ---- the base class: what every thing in the world can do --------------------------
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // pure virtual: every entity must say
    virtual bool alive() const { return true; }         // virtual with a default

    virtual void draw() const {                         // virtual with a default: a square
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- the player: reads the d-pad ----------------------------------------------------
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }

    void update() override {
        int dx, dy;
        select_gamepad(0);
        gamepad_direction(&dx, &dy);
        pos += Vec2((float)dx, (float)dy) * 3.0f;
    }
};

// ---- a walker: patrols left and right --------------------------------------------------
class Walker : public Entity {
public:
    Walker(float x, float y) : Entity(x, y, color_green), dir(1.0f) { }

    void update() override {
        pos.x += dir * 1.5f;
        if (pos.x < 20.0f || pos.x > 600.0f) dir = -dir;
    }

private:
    float dir;
};

// ---- a chaser: homes in on a target entity, using the Vec2 operators ---------------------
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};

// ---- a spinner: overrides draw() to look different, and is not meant to be extended -----------
class Spinner final : public Entity {
public:
    Spinner(float x, float y) : Entity(x, y, color_cyan), angle(0.0f) { }

    void update() override {
        angle += 0.08f;
    }

    void draw() const override {
        for (int i = 0; i < 4; i++) {
            float a = angle + i * 1.5708f;
            fill_rect((int)(pos.x + 22.0f * cos(a)), (int)(pos.y + 22.0f * sin(a)), 6, 6, color);
        }
    }

private:
    float angle;
};

// ---- a spark: lives for a while and then reports itself dead --------------------------------
class Spark : public Entity {
public:
    Spark(float x, float y) : Entity(x, y, color_yellow), life(90) { }
    ~Spark() { sparks_freed++; }

    void update() override {
        pos.y -= 1.0f;
        life--;
    }

    bool alive() const override { return life > 0; }

private:
    int life;
};

// ---- the world: a list of base-class pointers, and nothing else to know ---------------------
class World {
public:
    World() : count(0) { }

    ~World() {
        for (int i = 0; i < count; i++) delete items[i];    // virtual destructors run
    }

    void add(Entity *e) {
        if (count < MaxEntities) items[count++] = e;
    }

    void update() {
        for (int i = 0; i < count; i++) items[i]->update();
        for (int i = 0; i < count; i++) {                   // replace the dead ones
            if (!items[i]->alive()) {
                float x = items[i]->pos.x;
                delete items[i];                            // through an Entity pointer
                items[i] = new Spark(x, 340.0f);
            }
        }
    }

    void draw() const {
        for (int i = 0; i < count; i++) items[i]->draw();
    }

    int size() const { return count; }

private:
    Entity *items[MaxEntities];
    int count;
};

World world;

int main() {
    Player *player = new Player(300.0f, 200.0f);
    world.add(player);
    world.add(new Walker(60.0f, 60.0f));
    world.add(new Walker(500.0f, 110.0f));
    world.add(new Chaser(40.0f, 300.0f, player));
    world.add(new Chaser(580.0f, 320.0f, player));
    world.add(new Spinner(320.0f, 90.0f));
    world.add(new Spinner(120.0f, 160.0f));
    for (int i = 0; i < 5; i++) world.add(new Spark(100.0f + 100.0f * i, 340.0f - 15.0f * i));

    while (true) {
        world.update();
        clear_screen(make_color_rgb(20, 24, 40));
        world.draw();

        char text[40];
        char number[16];
        strcpy(text, "entities: ");
        itoa(world.size(), number, 10);
        strcat(text, number);
        strcat(text, "   sparks freed: ");
        itoa(sparks_freed, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        end_frame();
    }
    return 0;
}

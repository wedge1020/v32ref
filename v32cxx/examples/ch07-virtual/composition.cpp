// composition.cpp: the same variety without virtual functions: one class, optional behaviours
#title "composition"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/vec2.hpp"

// behaviours are small value types with an update(); an entity has the ones it wants
class Patrol {
public:
    float left, right, speed;
    Patrol() : left(0.0f), right(0.0f), speed(0.0f) { }
    void update(Vec2 &pos) {
        pos.x += speed;
        if (pos.x < left || pos.x > right) speed = -speed;
    }
};

class Homing {
public:
    float rate;
    Homing() : rate(0.0f) { }
    void update(Vec2 &pos, const Vec2 &target) {
        pos += (target - pos) * rate;
    }
};

class Entity {
public:
    Vec2 pos;
    int has_patrol;
    int has_homing;
    Patrol patrol;
    Homing homing;

    Entity() : has_patrol(0), has_homing(0) { }

    void update(const Vec2 &target) {
        if (has_patrol) patrol.update(pos);
        if (has_homing) homing.update(pos, target);
    }
};

int main() {
    Entity walker;
    walker.pos = Vec2(100.0f, 60.0f);
    walker.has_patrol = 1;
    walker.patrol.left = 20.0f;
    walker.patrol.right = 600.0f;
    walker.patrol.speed = 1.5f;

    Entity chaser;
    chaser.pos = Vec2(40.0f, 300.0f);
    chaser.has_homing = 1;
    chaser.homing.rate = 0.02f;

    Entity both;                         // a walker that also homes: no new class needed
    both.pos = Vec2(100.0f, 100.0f);
    both.has_patrol = 1;
    both.patrol.left = 20.0f;
    both.patrol.right = 600.0f;
    both.patrol.speed = 1.0f;
    both.has_homing = 1;
    both.homing.rate = 0.01f;

    Vec2 player(300.0f, 200.0f);
    for (int i = 0; i < 100; i++) {
        walker.update(player);
        chaser.update(player);
        both.update(player);
    }
    show::add("walker.x after 100 updates: ", walker.pos.x);
    show::add("chaser.x after 100 updates: ", chaser.pos.x);
    show::add("chaser.y after 100 updates: ", chaser.pos.y);
    show::add("both.x after 100 updates:   ", both.pos.x);
    show::forever();
    return 0;
}

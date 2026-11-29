//@file 3
#pragma once
// entity.hpp: Entity, the base of everything that moves, and Pool, a fixed set of entities.

class World;                           // defined later; entities only keep a pointer to it

// Anything in the game world.  The frame loop only knows this interface: it calls update()
// and draw() through a pointer to Entity and each class does its own thing (a virtual call).
class Entity {
public:
    World *world;
    bool alive;                        // a pool slot is free when this is false
    Vec2 pos;                          // world coordinates of the center
    Vec2 vel;                          // world pixels per frame
    float halfW;                       // half the hit box, for collisions and culling
    float halfH;
    Sprite sprite;

    Entity() : world(0), alive(false), pos(), vel(), halfW(8.0), halfH(8.0), sprite() {}
    virtual ~Entity() {}

    // Brings a pool slot to life at a position.  Each class resets its own state here.
    virtual void spawn(float x, float y) { place(x, y); }
    virtual void update() = 0;
    virtual void draw(const Camera &cam) {
        if (!cam.sees(pos.x, halfW + 4.0)) return;        // never ask the GPU for what is not seen
        sprite.pos.x = pos.x - cam.x;
        sprite.pos.y = pos.y;
        sprite.draw();
    }
    virtual void onHit(int damage) {}                    // something shot or touched it

    // The part of spawning every class shares.  (A derived spawn() calls this one: v32c++ does
    // not accept the qualified call Entity::spawn(x, y) to a base class's method.)
    void place(float x, float y) {
        pos = Vec2(x, y);
        vel = Vec2(0.0, 0.0);
        alive = true;
    }

    void kill() { alive = false; }

    // Do the hit boxes of two entities overlap?  Four comparisons, no temporary objects.
    bool touches(const Entity &o) const {
        float dx = pos.x - o.pos.x;
        float dy = pos.y - o.pos.y;
        if (dx < 0.0) dx = -dx;
        if (dy < 0.0) dy = -dy;
        return dx < halfW + o.halfW && dy < halfH + o.halfH;
    }
};

enum PoolLimit { MaxPool = 32 };

// A fixed set of entities that are built once and reused.  Nothing is allocated while the game
// runs: acquire() hands out a slot that is not alive, kill() gives it back.
class Pool {
public:
    Entity *items[MaxPool];
    int count;

    Pool() : count(0) {}

    void add(Entity *e) { items[count] = e; count++; }

    // The first free slot, or 0 when the pool is full (the caller just does without).
    Entity *acquire() {
        for (int i = 0; i < count; i++) {
            if (!items[i]->alive) return items[i];
        }
        return 0;
    }

    void update() {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->update();
        }
    }

    void draw(const Camera &cam) {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->draw(cam);
        }
    }

    void clear() {
        for (int i = 0; i < count; i++) items[i]->alive = false;
    }

    int aliveCount() const {
        int n = 0;
        for (int i = 0; i < count; i++) if (items[i]->alive) n++;
        return n;
    }
};

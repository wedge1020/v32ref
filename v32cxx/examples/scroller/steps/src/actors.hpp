//@file 3
#pragma once
// actors.hpp: the classes that derive from Entity.  Only the declarations are here; the methods
// that need the World are defined in actors.cpp, after World.
//
//   Entity
//   |-- Ship
//   |-- Shot                  the player's bullets
//   |-- Enemy                 (abstract) hit points, score value, hit flash
//   |   |-- Drone             flies a sine wave
//   |   `-- Tank              rides the ground and shoots at the ship
//   |-- EnemyShot
//   `-- Explosion

// The player's ship.  It moves with the d-pad and fires with A.
class Ship : public Entity {
public:
    Animation flame;                   // the engine flame: three frames
    int cooldown;                      // frames until it may fire again
    int invulnerable;                  // frames of protection left after being hit

    Ship();
    void spawn(float x, float y);
    void update();
};

// One of the player's bullets: flies right, dies off screen or in the ground.
class Shot : public Entity {
public:
    Shot();
    void spawn(float x, float y);
    void update();
};

//@ 4
// What drones and tanks have in common.  Still abstract: update() is left to each kind.
class Enemy : public Entity {
public:
    int hp;
    int points;                        // the score it is worth
    int flash;                         // frames of "just hit" tint left

    Enemy() : hp(1), points(0), flash(0) {}
    void onHit(int damage);
    void tick();                       // the per-frame work every enemy shares
};

// A saucer that flies a sine wave toward the left.
class Drone : public Enemy {
public:
    Animation anim;
    float baseY;
    float phase;

    Drone();
    void spawn(float x, float y);
    void update();
};

// A tank that rides the ground and shoots at the ship.
class Tank : public Enemy {
public:
    Animation anim;
    int reload;

    Tank();
    void spawn(float x, float y);
    void update();
};

// A bullet fired by a tank, with a velocity in world pixels per frame.
class EnemyShot : public Entity {
public:
    EnemyShot();
    void spawn(float x, float y);
    void update();
    void onHit(int damage) { kill(); }     // it hit the ship: it is spent
};

// A one-shot animation: plays its five frames and frees its slot.
class Explosion : public Entity {
public:
    Animation anim;
    int life;

    Explosion();
    void spawn(float x, float y);
    void update();
};
//@ end

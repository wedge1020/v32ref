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


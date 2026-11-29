#pragma once
// world.hpp: the World owns everything that exists while a level is played: the camera, the
// background layers, the terrain and every entity, in pools whose storage is part of the object.
// Building a World allocates nothing at run time except the World itself; deleting one frees
// the lot.  "Start the level again" is "make a new World".

// How many of each thing can exist at once.  They are enum constants because v32c++ wants an
// array size to be a literal, a #define or an enum constant (a "const int" is not enough).
enum PoolSizes {
    ShotCount = 24
    , DroneCount = 12
    , TankCount = 6
    , EnemyShotCount = 12
    , BlastCount = 12
};

class World {
public:
    Game *game = 0;
    const Gamepad *pad = 0;
    Camera camera;
    TileMap terrain;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    TileLayer ground;
    Layer *layers[3];
    int layerCount = 0;
    Ship ship;
    Shot shots[ShotCount];
    Pool shotPool;
    Drone drones[DroneCount];
    Tank tanks[TankCount];
    EnemyShot enemyShots[EnemyShotCount];
    Explosion blasts[BlastCount];
    Pool dronePool;
    Pool tankPool;
    Pool enemyShotPool;
    Pool blastPool;
    Pool *pools[5];                    // everything that is updated and drawn the same way
    int poolCount = 0;
    const LevelDef *level = 0;
    int nextWave = 0;

    World()
        : camera(1.5),
          stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
        , ground(Sheet)
    {
        layers[layerCount++] = &stars;
        layers[layerCount++] = &mountains;
        layers[layerCount++] = &ground;
        ground.map = &terrain;
        ship.world = this;
        for (int i = 0; i < ShotCount; i++) { shots[i].world = this; shotPool.add(&shots[i]); }
        for (int i = 0; i < DroneCount; i++) { drones[i].world = this; dronePool.add(&drones[i]); }
        for (int i = 0; i < TankCount; i++) { tanks[i].world = this; tankPool.add(&tanks[i]); }
        for (int i = 0; i < EnemyShotCount; i++) { enemyShots[i].world = this; enemyShotPool.add(&enemyShots[i]); }
        for (int i = 0; i < BlastCount; i++) { blasts[i].world = this; blastPool.add(&blasts[i]); }
        pools[poolCount++] = &tankPool;          // the order is the drawing order, back to front
        pools[poolCount++] = &dronePool;
        pools[poolCount++] = &shotPool;
        pools[poolCount++] = &enemyShotPool;
        pools[poolCount++] = &blastPool;
    }

    // Begins a level.  The scene calls this when it becomes current, because only then does it
    // know the Game (and so the gamepad).
    void start(Game *g, int levelNumber, int startScore, int startLives) {
        game = g;
        pad = &g->pad1;
        const LevelDef &def = levels[levelNumber];
        terrain.set(def.terrain, def.cols, TerrainRows);
        camera.x = 0.0;
        camera.speed = def.scroll;
        level = &def;
        nextWave = 0;
        ship.spawn(camera.x + 100.0, 180.0);
    }

    // Launches the player's bullet from (x, y), if a slot is free.
    void fire(float x, float y) {
        Entity *e = shotPool.acquire();
        if (e != 0) e->spawn(x, y);
    }
    void enemyFire(float x, float y, const Vec2 &direction) {
        Entity *e = enemyShotPool.acquire();
        if (e == 0) return;
        e->spawn(x, y);
        e->vel = direction * 2.5;
    }

    void explode(float x, float y) {
        Entity *e = blastPool.acquire();
        if (e != 0) e->spawn(x, y);
    }

    void addScore(int points) {
    }

    // The wave table says where in the world things appear; this turns a Wave into entities.
    void launch(const Wave &w) {
        Pool *pool = (w.kind == KindTank) ? &tankPool : &dronePool;
        for (int i = 0; i < w.count; i++) {
            Entity *e = pool->acquire();
            if (e == 0) break;                     // no slot left: skip the rest of the wave
            e->spawn(w.x + i * w.gap, w.y);
        }
    }

    void spawnWaves() {
        while (level->waves[nextWave].x >= 0 &&
               camera.x + screen_width + 60.0 >= level->waves[nextWave].x) {
            launch(level->waves[nextWave]);
            nextWave++;
        }
    }

    // Every bullet of "bullets" against every enemy of "targets".
    void bulletsVersus(Pool &bullets, Pool &targets) {
        for (int i = 0; i < bullets.count; i++) {
            Entity *b = bullets.items[i];
            if (!b->alive) continue;
            for (int j = 0; j < targets.count; j++) {
                Entity *t = targets.items[j];
                if (!t->alive) continue;
                if (b->touches(*t)) {
                    t->onHit(1);
                    b->kill();
                    break;
                }
            }
        }
    }

    // The ship against everything in a pool: both are hurt.
    void shipVersus(Pool &others) {
        for (int i = 0; i < others.count; i++) {
            Entity *o = others.items[i];
            if (o->alive && ship.touches(*o)) {
                o->onHit(5);
                shipHit();
                return;
            }
        }
    }

    bool shipInTerrain() const {
        float x = ship.pos.x;
        float y = ship.pos.y;
        return terrain.solidAt(x + 18.0, y) || terrain.solidAt(x - 18.0, y - 8.0) ||
               terrain.solidAt(x - 18.0, y + 8.0) || terrain.solidAt(x, y + 11.0) ||
               terrain.solidAt(x, y - 11.0);
    }

    void shipHit() {
        if (!ship.alive || ship.invulnerable > 0) return;
        explode(ship.pos.x, ship.pos.y);
        ship.spawn(camera.x + 100.0, 180.0);       // back to the start position, protected for a while
    }

    void collide() {
        if (ship.alive && shipInTerrain()) shipHit();
        bulletsVersus(shotPool, dronePool);
        bulletsVersus(shotPool, tankPool);
        if (ship.alive) {
            shipVersus(dronePool);
            shipVersus(tankPool);
            shipVersus(enemyShotPool);
        }
    }

    void update() {
        float endX = 1000000.0;                    // no end until there is a map
        endX = terrain.width() - screen_width;
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
        }
        spawnWaves();
        if (ship.alive) ship.update();
        for (int i = 0; i < poolCount; i++) pools[i]->update();
        collide();
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
        for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
        if (ship.alive) ship.draw(camera);
    }

};

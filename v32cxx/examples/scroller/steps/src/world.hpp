//@file 1
#pragma once
// world.hpp: the World owns everything that exists while a level is played: the camera, the
// background layers, the terrain and every entity, in pools whose storage is part of the object.
// Building a World allocates nothing at run time except the World itself; deleting one frees
// the lot.  "Start the level again" is "make a new World".

//@ 3
// How many of each thing can exist at once.  They are enum constants because v32c++ wants an
// array size to be a literal, a #define or an enum constant (a "const int" is not enough).
enum PoolSizes {
    ShotCount = 24
//@ 4
    , DroneCount = 12
    , TankCount = 6
    , EnemyShotCount = 12
    , BlastCount = 12
//@ end
};
//@ end

//@ 5
enum Phase { PhasePlaying, PhaseCleared, PhaseLost };
//@ end

class World {
public:
    Game *game = 0;
    const Gamepad *pad = 0;
    Camera camera;
//@ 2
    TileMap terrain;
//@ end
    ParallaxLayer stars;
    ParallaxLayer mountains;
//@ 2
    TileLayer ground;
//@ end
    Layer *layers[3];
    int layerCount = 0;
//@ 3
    Ship ship;
    Shot shots[ShotCount];
    Pool shotPool;
//@ 4
    Drone drones[DroneCount];
    Tank tanks[TankCount];
    EnemyShot enemyShots[EnemyShotCount];
    Explosion blasts[BlastCount];
    Pool dronePool;
    Pool tankPool;
    Pool enemyShotPool;
    Pool blastPool;
//@ end
    Pool *pools[5];                    // everything that is updated and drawn the same way
    int poolCount = 0;
//@ end
//@ 4
    const LevelDef *level = 0;
    int nextWave = 0;
//@ end
//@ 5
    int levelIndex = 0;
    int score = 0;
    int lives = 3;
    Phase phase = PhasePlaying;
    Countdown timer;
    Text hud;
//@ end

    World()
        : camera(1.5),
          stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
//@ 2
        , ground(Sheet)
//@ 5
        , hud(color_white, 1)
//@ end
//@ end
    {
        layers[layerCount++] = &stars;
        layers[layerCount++] = &mountains;
//@ 2
        layers[layerCount++] = &ground;
        ground.map = &terrain;
//@ end
//@ 3
        ship.world = this;
        for (int i = 0; i < ShotCount; i++) { shots[i].world = this; shotPool.add(&shots[i]); }
//@ 4
        for (int i = 0; i < DroneCount; i++) { drones[i].world = this; dronePool.add(&drones[i]); }
        for (int i = 0; i < TankCount; i++) { tanks[i].world = this; tankPool.add(&tanks[i]); }
        for (int i = 0; i < EnemyShotCount; i++) { enemyShots[i].world = this; enemyShotPool.add(&enemyShots[i]); }
        for (int i = 0; i < BlastCount; i++) { blasts[i].world = this; blastPool.add(&blasts[i]); }
        pools[poolCount++] = &tankPool;          // the order is the drawing order, back to front
        pools[poolCount++] = &dronePool;
//@ end
        pools[poolCount++] = &shotPool;
//@ 4
        pools[poolCount++] = &enemyShotPool;
        pools[poolCount++] = &blastPool;
//@ end
//@ end
    }

    // Begins a level.  The scene calls this when it becomes current, because only then does it
    // know the Game (and so the gamepad).
    void start(Game *g, int levelNumber, int startScore, int startLives) {
        game = g;
        pad = &g->pad1;
//@ 2
        const LevelDef &def = levels[levelNumber];
        terrain.set(def.terrain, def.cols, TerrainRows);
        camera.x = 0.0;
        camera.speed = def.scroll;
//@ 4
        level = &def;
        nextWave = 0;
//@ end
//@ end
//@ 3
        ship.spawn(camera.x + 100.0, 180.0);
//@ end
//@ 5
        levelIndex = levelNumber;
        score = startScore;
        lives = startLives;
        phase = PhasePlaying;
//@ end
    }

//@ 3
    // Launches the player's bullet from (x, y), if a slot is free.
    void fire(float x, float y) {
        Entity *e = shotPool.acquire();
        if (e != 0) e->spawn(x, y);
    }
//@ end
//@ 4
    void enemyFire(float x, float y, const Vec2 &direction) {
        Entity *e = enemyShotPool.acquire();
        if (e == 0) return;
        e->spawn(x, y);
        e->vel = direction * 2.5;
    }

    void explode(float x, float y) {
        Entity *e = blastPool.acquire();
        if (e != 0) e->spawn(x, y);
//@ 5
        boomFx.play();
//@ end
    }

    void addScore(int points) {
//@ 5
        score += points;
//@ end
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
//@ 5
#ifdef GODMODE
        return;                                    // for testing: build with -DGODMODE
#endif
//@ end
        explode(ship.pos.x, ship.pos.y);
//@ 5
        hurtFx.play();
        lives--;
        if (lives <= 0) {
            ship.alive = false;
            phase = PhaseLost;
            timer.start(150);
            return;
        }
//@ end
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
//@ end

    void update() {
//@ 5
        if (phase == PhaseCleared || phase == PhaseLost) timer.tick();
//@ end
        float endX = 1000000.0;                    // no end until there is a map
//@ 2
        endX = terrain.width() - screen_width;
//@ end
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
//@ 5
            if (phase == PhasePlaying) {
                phase = PhaseCleared;
                timer.start(180);
                clearFx.play();
            }
//@ end
        }
//@ 4
        spawnWaves();
//@ end
//@ 3
        if (ship.alive) ship.update();
        for (int i = 0; i < poolCount; i++) pools[i]->update();
//@ 4
        collide();
//@ end
//@ end
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
//@ 3
        for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
        if (ship.alive) ship.draw(camera);
//@ end
//@ 5
        drawHud();
//@ end
    }

//@ 5
    void drawHud() {
        hud.draw(10, 6, "SCORE");
        hud.numberPadded(70, 6, score, 6);
        for (int i = 0; i < lives; i++) {
            Sprite icon(sheet, RegLife);
            icon.pos = Vec2(300.0 + i * 26.0, 16.0);
            icon.draw();
        }
        hud.drawRight(screen_width - 10, 6, levels[levelIndex].name);
#ifdef SHOW_STATS
        hud.draw(10, 30, "CYCLES");
        hud.number(80, 30, game->cycles);
#endif
    }

    bool cleared() const { return phase == PhaseCleared && timer.done(); }
    bool lost() const    { return phase == PhaseLost && timer.done(); }
//@ end
};

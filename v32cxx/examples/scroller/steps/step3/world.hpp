#pragma once
// world.hpp: the World owns everything that exists while a level is played: the camera, the
// background layers, the terrain and every entity, in pools whose storage is part of the object.
// Building a World allocates nothing at run time except the World itself; deleting one frees
// the lot.  "Start the level again" is "make a new World".

// How many of each thing can exist at once.  They are enum constants because v32c++ wants an
// array size to be a literal, a #define or an enum constant (a "const int" is not enough).
enum PoolSizes {
    ShotCount = 24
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
    Pool *pools[5];                    // everything that is updated and drawn the same way
    int poolCount = 0;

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
        pools[poolCount++] = &shotPool;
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
        ship.spawn(camera.x + 100.0, 180.0);
    }

    // Launches the player's bullet from (x, y), if a slot is free.
    void fire(float x, float y) {
        Entity *e = shotPool.acquire();
        if (e != 0) e->spawn(x, y);
    }

    void update() {
        float endX = 1000000.0;                    // no end until there is a map
        endX = terrain.width() - screen_width;
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
        }
        if (ship.alive) ship.update();
        for (int i = 0; i < poolCount; i++) pools[i]->update();
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
        for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
        if (ship.alive) ship.draw(camera);
    }

};

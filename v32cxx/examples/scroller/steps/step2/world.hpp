#pragma once
// world.hpp: the World owns everything that exists while a level is played: the camera, the
// background layers, the terrain and every entity, in pools whose storage is part of the object.
// Building a World allocates nothing at run time except the World itself; deleting one frees
// the lot.  "Start the level again" is "make a new World".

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
    }

    void update() {
        float endX = 1000000.0;                    // no end until there is a map
        endX = terrain.width() - screen_width;
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
        }
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
    }

};

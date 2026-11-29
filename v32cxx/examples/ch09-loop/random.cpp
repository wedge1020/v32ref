// random.cpp: the console's random number generator: its first values after reset, after a
// seed, and how evenly Random::range() spreads 20,000 draws over ten buckets.

#title "Ch 9: random numbers"
#version 1.0

#include "../lib/gamelib.hpp"

class RandomScene : public Scene {
public:
    int first[5];                 // the first five raw values
    int seeded[3];                // and after seed(12345)
    int buckets[10];
    Text t;

    RandomScene() : t() {
        for (int i = 0; i < 10; i++) buckets[i] = 0;
    }

    void enter() {
        // The generator was already used by the BIOS before this cartridge started, so the
        // values are not the power-on ones.  Seeding makes them known.
        game->random.seed(1);
        for (int i = 0; i < 5; i++) first[i] = game->random.next();
        game->random.seed(12345);
        for (int i = 0; i < 3; i++) seeded[i] = game->random.next();

        game->random.seed(2024);
        for (int i = 0; i < 20000; i++) buckets[game->random.range(0, 9)]++;
    }

    void update() {}

    void draw() {
        t.draw(20, 10, "AFTER SEED 1:");
        for (int i = 0; i < 5; i++) t.number(20 + i * 120, 34, first[i]);
        t.draw(20, 70, "AFTER SEED 12345:");
        for (int i = 0; i < 3; i++) t.number(20 + i * 120, 94, seeded[i]);

        t.draw(20, 130, "range(0, 9) x 20000 (BARS: COUNT / 14):");
        for (int i = 0; i < 10; i++) {
            int h = buckets[i] / 14;                       // about 2000 draws each: 143 pixels
            fillRect(40 + i * 56, 340 - h, 40, h, color_cyan);
            t.number(40 + i * 56, 340 - h - 24, buckets[i]);
        }
    }
};

void main() {
    Game game;
    game.run(new RandomScene());
}

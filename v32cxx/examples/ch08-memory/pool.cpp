// pool.cpp: an object pool for bullets: fixed storage, no allocation while playing
#title "pool"
#include "time.h"
#include "video.h"
#include "input.h"
#include "string.h"
#include "math.h"
#include "../ch06-classes/draw.hpp"
#include "heap.hpp"

enum Sizes { PoolSize = 32 };

class Bullet {
public:
    float x, y, dx, dy;
    int active;

    Bullet() : x(0.0f), y(0.0f), dx(0.0f), dy(0.0f), active(0) { }

    void update() {
        x += dx;
        y += dy;
        if (x < 0.0f || x > screen_width || y < 0.0f || y > screen_height) active = 0;
    }

    void draw() const { fill_rect((int)x, (int)y, 6, 6, color_yellow); }
};

class BulletPool {
public:
    BulletPool() : live(0) { }

    // returns a bullet to fill in, or 0 when all are in use
    Bullet *spawn(float x, float y, float dx, float dy) {
        for (int i = 0; i < PoolSize; i++) {
            if (!items[i].active) {
                Bullet *b = &items[i];
                b->x = x; b->y = y; b->dx = dx; b->dy = dy;
                b->active = 1;
                return b;
            }
        }
        return 0;
    }

    void update() {
        live = 0;
        for (int i = 0; i < PoolSize; i++) {
            if (items[i].active) { items[i].update(); live++; }
        }
    }

    void draw() const {
        for (int i = 0; i < PoolSize; i++) if (items[i].active) items[i].draw();
    }

    int count() const { return live; }

private:
    Bullet items[PoolSize];
    int live;
};

BulletPool bullets;

int main() {
    int frame = 0;
    float angle = 0.0f;
    int heap_at_start = heap_used();
    while (true) {
        angle += 0.11f;
        if (frame % 4 == 0)
            bullets.spawn(320.0f, 180.0f, 3.0f * cos(angle), 3.0f * sin(angle));
        bullets.update();

        clear_screen(make_color_rgb(20, 24, 40));
        bullets.draw();
        fill_rect(314, 174, 12, 12, color_white);

        char text[48], number[16];
        strcpy(text, "active: ");
        itoa(bullets.count(), number, 10);
        strcat(text, number);
        strcat(text, "   heap words in use: ");
        itoa(heap_used() - heap_at_start, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        frame++;
        end_frame();
    }
    return 0;
}

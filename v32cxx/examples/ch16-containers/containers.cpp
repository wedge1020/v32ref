// containers.cpp: std::array and std::vector on Vircon32 (chapter 16)
#title "Containers"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

// A shot. A vector keeps its elements as raw memory, so a class whose
// constructor only fills in fields (no destructor) is a good element.
struct Bullet {
    int x;
    int y;
    int dy;
    Bullet(int x, int y, int dy) : x(x), y(y), dy(dy) {}
};

// An enemy with a constructor: std::array constructs each element.
class Enemy {
public:
    int hp;
    int x;
    Enemy() : hp(3), x(0) {}
    bool dead() { return hp <= 0; }
};

std::array<Enemy, 4> enemies;          // file scope: built at the top of main
std::vector<Bullet> bullets;

int row = 0;
void say(const std::string &s) {
    print_at(10, 10 + row * 20, s.c_str());
    row++;
}

void main() {
    // Capacity doubles: 4, 8, 16.
    std::string caps = "capacity:";
    int last = -1;
    for (int i = 0; i < 9; i++) {
        bullets.push_back(Bullet(i * 10, 100, -2));
        if (bullets.capacity() != last) {
            last = bullets.capacity();
            caps += " " + std::to_string(last) + "@" + std::to_string(bullets.size());
        }
    }

    // Erase while walking: advance only when nothing was erased.
    for (int i = 0; i < bullets.size(); ) {
        if (bullets[i].x % 20 == 0) bullets.erase(bullets.begin() + i);
        else i++;
    }

    // Range-based for: a reference changes the element in place.
    for (Bullet &b : bullets) b.y += b.dy;
    int sum = 0;
    for (const Bullet &b : bullets) sum += b.y;

    // std::array of objects: the constructor ran for every element.
    enemies[1].hp = 0;
    int alive = 0;
    for (Enemy &e : enemies) if (!e.dead()) alive++;

    while (true) {
        row = 0;
        clear_screen(color_black);
        say(caps);
        say("after erase: size " + std::to_string(bullets.size()));
        say("sum of y: " + std::to_string(sum));
        say("enemies alive: " + std::to_string(alive) + " of " + std::to_string(enemies.size()));
        say("sizeof(Bullet): " + std::to_string((int)sizeof(Bullet)));
        say("sizeof(enemies): " + std::to_string((int)sizeof(enemies)));
        end_frame();
    }
}

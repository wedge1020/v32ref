// strings.cpp: std::string, std::array and std::vector, the fixed forms v32cxx provides
#title "strings"
#include "show.hpp"
#include <string>
#include <array>
#include <vector>

struct Enemy {
    int x;
    int hp;
};

std::string label(int score) {
    std::string text = "SCORE ";
    text += std::to_string(score);
    return text;
}

int main() {
    std::string name = "snake";
    name += " & ";
    name += "pong";
    show::add(name.c_str());
    show::add("size = ", name.size());
    show::add(label(1500).c_str());
    show::add("find(\"&\") = ", name.find("&"));
    show::add(name.substr(0, 5).c_str());
    int same = (name == "snake & pong");
    show::add("name == \"snake & pong\": ", same);

    // the capacity is fixed (63 characters): longer text is cut, silently
    std::string long_text = "0123456789012345678901234567890123456789012345678901234567890123456789";
    show::add("70 characters in, size = ", long_text.size());
    show::add("capacity = ", long_text.capacity());

    // std::array: a fixed length, known at compile time
    std::array<int, 5> lives = { 3, 1, 4, 1, 5 };
    int sum = 0;
    for (int v : lives) sum += v;
    show::add("sum of the array = ", sum);
    show::add("lives.size() = ", lives.size());
    lives.fill(9);
    int third = lives[2];
    show::add("after fill(9): lives[2] = ", third);

    // std::vector: grows on the heap (malloc), copies of whole vectors are not allowed
    std::vector<Enemy> enemies;
    for (int i = 0; i < 6; i++) {
        Enemy e = { i * 10, 3 };
        enemies.push_back(e);
    }
    show::add("enemies.size() = ", enemies.size());
    enemies.erase(enemies.begin() + 1);
    show::add("after erase(1): size = ", enemies.size());
    show::add("enemies[1].x = ", enemies[1].x);
    for (Enemy &e : enemies) e.hp += 1;
    show::add("enemies[0].hp = ", enemies[0].hp);
    show::forever();
    return 0;
}

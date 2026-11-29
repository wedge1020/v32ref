// bench.cpp: what containers and strings cost, in CPU cycles (chapter 16)
// Each test runs inside one frame and is timed with get_cycle_counter();
// the results are shown on screen and kept in results[] for v32sim --dump.
#title "Container costs"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

#define N 200

struct Shot {
    int x;
    int y;
};

int cArray[N];
std::array<int, N> stdArray;
std::vector<int> vec;
Shot pool[64];                // a fixed pool: the alternative to a vector
int results[10];

std::string byValue(std::string s) { return s; }
const std::string &byRef(const std::string &s) { return s; }

void main() {
    int t, sum;
    for (int i = 0; i < N; i++) { cArray[i] = i; stdArray[i] = i; vec.push_back(i); }

    // 0: summing N ints from a C array
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < N; i++) sum += cArray[i];
    results[0] = get_cycle_counter() - t;

    // 1: the same from a std::array, indexed
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < stdArray.size(); i++) sum += stdArray[i];
    results[1] = get_cycle_counter() - t;

    // 2: the same from a std::vector, indexed
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < vec.size(); i++) sum += vec[i];
    results[2] = get_cycle_counter() - t;

    // 3: the same from a std::vector, range-based for
    t = get_cycle_counter(); sum = 0;
    for (int v : vec) sum += v;
    results[3] = get_cycle_counter() - t;

    // 4: 60 push_back calls on an empty vector (grows 4, 8, 16, 32, 64)
    std::vector<Shot> grown;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; grown.push_back(s); }
    results[4] = get_cycle_counter() - t;

    // 5: the same after reserve(60)
    std::vector<Shot> reserved;
    reserved.reserve(60);
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; reserved.push_back(s); }
    results[5] = get_cycle_counter() - t;

    // 6: the same 60 shots into a fixed pool
    int used = 0;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { pool[used].x = i; pool[used].y = i; used++; }
    results[6] = get_cycle_counter() - t;

    // 7: build "SCORE 001500" (the scoreLabel of strings.cpp)
    t = get_cycle_counter();
    std::string text = "SCORE ";
    text += std::to_string(1500);
    results[7] = get_cycle_counter() - t;

    // 8: pass a string by value (copies its whole 65-word body twice)
    t = get_cycle_counter();
    std::string copy = byValue(text);
    results[8] = get_cycle_counter() - t;

    // 9: pass it by const reference
    t = get_cycle_counter();
    const std::string &same = byRef(text);
    sum += same.size();
    results[9] = get_cycle_counter() - t;

    static const char *names[10] = {
        "C array sum", "std::array sum", "std::vector [i] sum", "vector range-for sum",
        "60 push_back", "60 push_back + reserve", "60 into fixed pool",
        "build SCORE text", "string by value", "string by const &" };
    while (true) {
        clear_screen(color_black);
        for (int i = 0; i < 10; i++) {
            std::string line = names[i];
            line += ": " + std::to_string(results[i]);
            print_at(10, 10 + i * 20, line.c_str());
        }
        end_frame();
    }
}

// main.cpp: C++ that calls the C library (chapter 18)
#title "Library"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"
#include "src/lerp.hpp"

class Meter {
public:
    int low;
    int high;
    Meter(int low, int high) : low(low), high(high) {}
    int at(int t) { return lerpi(low, high, t); }
};

void main() {
    Meter m(100, 200);
    int a = m.at(128);          // 150
    int b = lerpi(0, 10, 999);  // t clamped to 256: 10
    char number[16];
    char line[32];
    while (true) {
        clear_screen(color_black);
        itoa(a, number, 10); strcpy(line, "at(128) = "); strcat(line, number);
        print_at(10, 10, line);
        itoa(b, number, 10); strcpy(line, "lerp clamped = "); strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}

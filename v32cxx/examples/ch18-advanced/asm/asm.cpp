// asm.cpp: inline assembly from C++ (chapter 18)
#title "Inline asm"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

// {name} in the text is the C variable's value; the result is left in R0.
int addAsm(int a, int b) {
    asm {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}

// Read an I/O port directly: the frame counter.
int frameCounter() {
    asm {
        "in R0, TIM_FrameCounter"
    }
}

// GCC spellings are accepted too and come out in the same brace form.
void pause() {
    asm volatile("mov R1, R1");     // Vircon32 has no nop: a do-nothing move
}

// A method may use asm; put what the asm needs into a local first,
// because {this->x} is not valid.
class Accumulator {
public:
    int total;
    Accumulator() : total(0) {}
    void add(int v) {
        int t = total;
        asm {
            "mov R0, {t}"
            "mov R1, {v}"
            "iadd R0, R1"
            "mov {t}, R0"
        }
        total = t;
    }
};

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    Accumulator acc;
    acc.add(5);
    acc.add(7);
    int sum = addAsm(20, 22);
    pause();
    while (true) {
        clear_screen(color_black);
        show(10, "addAsm(20, 22) = ", sum);
        show(30, "acc.total = ", acc.total);
        show(50, "frame counter = ", frameCounter());
        end_frame();
    }
}

/* counter.c: a plain C program, valid v32c++ input (chapter 18) */
#include "video.h"
#include "time.h"
#include "string.h"

struct Counter {
    int value;
    int step;
};

void counter_tick(struct Counter *c) {
    c->value += c->step;
}

struct Counter counter = { 0, 3 };

void main(void) {
    char number[16];
    char label[32];
    while (1) {
        counter_tick(&counter);
        itoa(counter.value, number, 10);
        strcpy(label, "ticks: ");
        strcat(label, number);
        clear_screen(color_black);
        print_at(10, 10, label);
        end_frame();
    }
}

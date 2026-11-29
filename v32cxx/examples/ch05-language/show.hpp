// show.hpp: a tiny "text console" for the examples of chapters 5 to 8.
//
// Programs call show::add() to build up to 20 lines of text (a label and, optionally, an
// int or a float; show::add_hex() writes a number in hexadecimal), then show::forever()
// draws them every frame. The lines are plain words in the global show::text, so they can
// also be read back out of a finished run with `v32sim --dump=1200@show__text`.
#pragma once
#include "video.h"
#include "time.h"
#include "string.h"

namespace show {
    enum Limits { MaxLines = 20, Width = 60 };

    char text[MaxLines * Width];
    int lines = 0;

    // the next free line, emptied
    char *slot() {
        char *p = &text[lines * Width];
        p[0] = 0;
        return p;
    }

    void add(const char *label) {
        strcpy(slot(), label);
        lines++;
    }

    void add(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 10);
        strcat(p, number);
        lines++;
    }

    void add(const char *label, float value) {
        char *p = slot();
        char number[24];
        strcpy(p, label);
        ftoa(value, number);
        strcat(p, number);
        lines++;
    }

    void add_hex(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 16);
        strcat(p, number);
        lines++;
    }

    // label and text
    void add(const char *label, const char *word) {
        char *p = slot();
        strcpy(p, label);
        strcat(p, (char *)word);
        lines++;
    }

    // draw the lines once and end the frame
    void draw_once() {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < lines; i++)
            print_at(16, 12 + 16 * i, &text[i * Width]);
        end_frame();
    }

    // draw for a number of frames
    void frames(int count) {
        for (int i = 0; i < count; i++) draw_once();
    }

    // draw the lines, frame after frame (never returns)
    void forever() {
        while (true) draw_once();
    }
}

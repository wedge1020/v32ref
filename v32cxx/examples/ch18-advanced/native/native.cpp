// native.cpp: C header types seen from C++ (chapter 18)
#title "Native types"
#version 1.0

#include "video.h"
#include "time.h"
#include "memcard.h"
#include "string.h"

native game_signature;            // layout unknown here: pointers only

// A game_signature is a block of 20 words; the C++ side owns the storage.
int mySignature[20] = "NATIVE";

bool cardMatches(int *sig) {
    return card_signature_matches((game_signature *)sig);
}

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    date_info d;                  // plain int fields: the header's struct is read
    time_info t;
    int now = get_date();
    translate_date(now, &d);
    translate_time(get_time(), &t);
    while (true) {
        clear_screen(color_black);
        show(10, "year:  ", d.year);
        show(30, "month: ", d.month);
        show(50, "day:   ", d.day);
        show(70, "hour:  ", t.hours);
        show(90, "card:  ", card_is_connected());
        if (card_is_connected()) show(110, "match: ", cardMatches(mySignature));
        end_frame();
    }
}

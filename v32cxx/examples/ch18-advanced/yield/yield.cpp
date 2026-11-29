// yield.cpp: --yield-points splits a long computation across frames (chapter 18)
#title "Yield points"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

void yield();                     // declared first: the inserted checks call it

int frames = 0;
int progress = 0;

// Called by the inserted checks once a frame has used its share of cycles.
// It is the program's own function: here it just shows a frame and waits.
__attribute__((no_yield)) void yield() {
    char number[16];
    char line[48];
    frames++;
    itoa(progress, number, 10);
    strcpy(line, "counted to ");
    strcat(line, number);
    clear_screen(color_black);
    print_at(10, 10, line);
    end_frame();
}

// A long job with no end_frame() in it: several million cycles.
int countPrimes(int limit) {
    int count = 0;
    for (int n = 2; n < limit; n++) {
        bool prime = true;
        for (int d = 2; d * d <= n; d++) {
            if (n % d == 0) { prime = false; break; }
        }
        if (prime) count++;
        progress = n;
    }
    return count;
}

void main() {
    int primes = countPrimes(20000);
    char number[16];
    char line[48];
    while (true) {
        itoa(primes, number, 10);
        strcpy(line, "primes below 20000: ");
        strcat(line, number);
        clear_screen(color_black);
        print_at(10, 10, line);
        itoa(frames, number, 10);
        strcpy(line, "yields: ");
        strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}

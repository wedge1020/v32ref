/* libmain.c: a C program that links the C library (chapter 18) */
#include "video.h"
#include "time.h"
#include "string.h"
#include "lib/vecmath.h"

void main(void) {
    char number[16];
    char line[32];
    int a = lerpi(100, 200, 128);       /* 150 */
    itoa(a, number, 10);
    strcpy(line, "lerp = ");
    strcat(line, number);
    while (1) {
        clear_screen(color_black);
        print_at(10, 10, line);
        end_frame();
    }
}

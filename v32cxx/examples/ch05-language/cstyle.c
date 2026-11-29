/* cstyle.c: plain C as v32cxx reads it (build with: v32c cstyle.c, or v32c++ cstyle.c) */
#title "cstyle"
#include "video.h"
#include "time.h"
#include "string.h"
#include "misc.h"

#define MAX_NODES 4

struct Node {
    int value;
    struct Node *next;
};

typedef int (*BinaryOp)(int, int);

int add(int a, int b) { return a + b; }
int mul(int a, int b) { return a * b; }

BinaryOp operations[2] = { add, mul };      /* standard function-pointer syntax */
char *names[2] = { "add(6, 7) = ", "mul(6, 7) = " };

struct Node *push(struct Node *head, int value) {
    struct Node *n = malloc(sizeof(struct Node));
    n->value = value;
    n->next = head;
    return n;
}

int line = 0;

void show_int(char *label, int value) {
    char text[40];
    char number[16];
    strcpy(text, label);
    itoa(value, number, 10);
    strcat(text, number);
    print_at(16, 12 + 16 * line, text);
    line++;
}

int main(void) {
    struct Node *list = NULL;
    struct Node *n;
    int i, sum = 0;

    for (i = 1; i <= MAX_NODES; i++)
        list = push(list, i * 10);
    for (n = list; n != NULL; n = n->next)
        sum += n->value;

    while (1) {
        clear_screen(make_color_rgb(20, 24, 40));
        line = 0;
        show_int("sum of the list: ", sum);
        for (i = 0; i < 2; i++)
            show_int(names[i], operations[i](6, 7));
        end_frame();
    }
    return 0;
}

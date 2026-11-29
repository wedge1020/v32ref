// quirks.cpp: the word machine, as a C++ program sees it
#title "quirks"
#include "show.hpp"

struct Pair {
    int a;
    int b;
};

// a two-word struct by value, in and out: the transpiler turns it into hidden pointers
Pair swapped(Pair p) {
    Pair r = { p.b, p.a };
    return r;
}

int main() {
    // sizes are counted in words, not bytes
    show::add("sizeof(char)   = ", (int)sizeof(char));
    show::add("sizeof(int)    = ", (int)sizeof(int));
    show::add("sizeof(float)  = ", (int)sizeof(float));
    show::add("sizeof(double) = ", (int)sizeof(double));
    show::add("sizeof(Pair)   = ", (int)sizeof(Pair));

    // a char is a whole word: it does not wrap at 255
    char c = 250;
    c += 100;
    show::add("char 250 + 100 = ", (int)c);

    // the integer is 32 bits and wraps
    int big = 2147483647;
    big++;
    show::add("2147483647 + 1 = ", big);

    // C semantics for division and remainder
    int m = -7;
    show::add("-7 / 2 = ", m / 2);
    show::add("-7 % 2 = ", m % 2);

    // the right shift of a negative number is arithmetic, as in C
    int neg = -8;
    show::add("-8 >> 1 = ", neg >> 1);

    // the ternary and the comma operators work (the transpiler rewrites them)
    int k = (neg < 0) ? 100 : 200;
    int j = (k = k + 1, k * 2);
    show::add("ternary: ", k);
    show::add("comma: ", j);

    // a struct by value, in and out
    Pair p = { 1, 2 };
    Pair q = swapped(p);
    show::add("swapped({1, 2}).a = ", q.a);

    // a null pointer is -1 on this console
    int *nothing = 0;
    show::add("(int)nullptr = ", (int)nothing);

    // a local array with a short initializer list is zero-filled by the transpiler
    int zeros[6] = { 0 };
    int total = 0;
    for (int i = 0; i < 6; i++) total += zeros[i];
    show::add("sum of int zeros[6] = {0}: ", total);

    // float is the only floating type
    float third = 1.0f / 3.0f;
    show::add("1.0f / 3.0f = ", third);
    show::forever();
    return 0;
}

// fixed_demo.cpp: Fixed in use, and its conversion operators
#title "fixed_demo"
#include "../ch05-language/show.hpp"
#include "fixed.hpp"

// takes an int: a Fixed converts to it through operator int()
int to_pixels(int v) { return v; }

int main() {
    Fixed x = 100;                       // converting constructor from int
    Fixed speed(0.75f);                  // ... and from float
    for (int frame = 0; frame < 10; frame++)
        x += speed;                      // ten frames of movement

    show::add("x after 10 frames (as int):   ", (int)x);
    show::add("x after 10 frames (as float): ", (float)x);
    show::add("x.raw: ", x.raw);

    int pixel = x;                       // operator int() in an initialization
    show::add("int pixel = x:                ", pixel);
    show::add("to_pixels(x):                 ", to_pixels(x));

    float half = x * Fixed(0.5f);        // Fixed * Fixed, then operator float()
    show::add("x * 0.5 as float:             ", half);

    Fixed limit = 107;
    int beyond = (x > limit);
    show::add("x > 107:                      ", beyond);
    int beyond2 = (x > Fixed(107.0f));
    show::add("x > 107.0f:                   ", beyond2);

    Fixed third = Fixed(1) / Fixed(3);
    show::add("1/3 raw (of 256):             ", third.raw);
    show::forever();
    return 0;
}

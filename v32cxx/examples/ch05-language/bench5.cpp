// bench5.cpp: what the language features of chapter 5 cost, in CPU cycles per operation
//
// Each line runs an operation 100 times between two reads of the console's cycle counter
// and reports (cycles / 100) minus the cost of an empty loop iteration. The counter restarts
// at 0 every frame and a frame has 250,000 cycles, so each measurement begins with
// end_frame() and must stay far below that.
#title "bench5"
#include "show.hpp"
#include <array>
#include <vector>
#include <string>

enum Count { N = 100 };

int sink;                               // results land here so nothing is "unused"
int base_cycles;                        // one empty loop iteration

#define BENCH(label, work)                                          \
    {                                                               \
        end_frame();                                                \
        int t0 = get_cycle_counter();                               \
        for (int i = 0; i < N; i++) { work; }                       \
        int t1 = get_cycle_counter();                               \
        int per = (t1 - t0) / N - base_cycles;                      \
        show::add(label, per);                                      \
    }

struct Pair { int a; int b; };

int   add_ints(int a, int b)           { return a + b; }
void  bump_ref(int &v)                 { v++; }
void  bump_ptr(int *v)                 { (*v)++; }
int   sum_value(Pair p)                { return p.a + p.b; }
int   sum_ref(const Pair &p)           { return p.a + p.b; }
int   twice(int v)                     { return v * 2; }
float twice(float v)                   { return v * 2.0f; }
namespace util { int add(int a, int b) { return a + b; } }

int shift_s(int v)                     { return v >> 1; }

int main() {
    int counter = 0;
    int shift_me = -1000;
    float f = 1.5f;
    Pair pair = { 3, 4 };
    int c_array[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::array<int, 8> arr = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::vector<int> vec;
    vec.reserve(8);
    for (int k = 0; k < 8; k++) vec.push_back(k);
    std::string a = "player one";
    std::string b = "x";

    end_frame();
    {
        int t0 = get_cycle_counter();
        for (int i = 0; i < N; i++) { }
        int t1 = get_cycle_counter();
        base_cycles = (t1 - t0) / N;
    }
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("a + b inline:            ", sink = i + 7)
    BENCH("add_ints(i, 7):          ", sink = add_ints(i, 7))
    BENCH("util::add(i, 7):         ", sink = util::add(i, 7))
    BENCH("twice(int):              ", sink = twice(i))
    BENCH("twice(float):            ", f = twice(f) * 0.25f)
    BENCH("bump_ref(counter):       ", bump_ref(counter))
    BENCH("bump_ptr(&counter):      ", bump_ptr(&counter))
    BENCH("sum_value(pair):         ", sink = sum_value(pair))
    BENCH("sum_ref(pair):           ", sink = sum_ref(pair))
    BENCH("x >> 1 (signed, local):  ", sink = shift_me >> 1)
    BENCH("x >> 1 (constant mask):  ", sink = (shift_me >> 1) & 255)
    BENCH("shift_s(x) call:         ", sink = shift_s(shift_me))
    BENCH("x / 2:                   ", sink = shift_me / 2)
    BENCH("c_array[i & 7]:          ", sink = c_array[i & 7])
    BENCH("arr[i & 7] (std::array): ", sink = arr[i & 7])
    BENCH("vec[i & 7] (std::vector):", sink = vec[i & 7])
    BENCH("std::string b = a:       ", b = a)
    BENCH("std::string s(\"text\"):   ", { std::string s("text"); sink = s.size(); })
    BENCH("s.size():                ", sink = a.size())
    show::forever();
    return 0;
}

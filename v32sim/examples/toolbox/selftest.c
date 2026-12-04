/* selftest.c: a self-checking test cartridge (v32sim chapter 17).
   The convention v32sim-selfcheck.sh reads: test_errors starts at -1, the program sets it to the number of
   failed checks when it is done, and halts. A crash, a hang, or a cartridge that never reaches the end
   leaves -1, so it fails too. last_failed holds the number of the last check that failed (0: none).
   Built with -DWRONG_EXPECTATION, check 2 expects the wrong answer, to see a failure. */
#include "video.h"
#include "time.h"
#include "string.h"

int test_errors = -1;
int last_failed;
int checks_run;
int[16] result;

void check(int number, int ok)
{
    checks_run++;
    if (!ok)
    {
        test_errors++;
        last_failed = number;
    }
}

int sum_to(int n)
{
    int i, s;
    s = 0;
    for (i = 1; i <= n; i++) s += i;
    return s;
}

void main(void)
{
    int a, b;
    float f;
    test_errors = 0;

    check(1, sum_to(100) == 5050);
    a = -7; b = 2;
#ifdef WRONG_EXPECTATION
    check(2, a / b == -4);              /* a wrong belief: that division rounds down */
#else
    check(2, a / b == -3);              /* integer division rounds toward zero */
#endif
    check(3, a % b == -1);
    f = 2.75;
    check(4, (int)f == 2);              /* float to int truncates */
    f = -2.75;
    check(5, (int)f == -2);
    strcpy(result, "word machine");
    check(6, strlen(result) == 12);
    check(7, (1 << 4) == 16);

    clear_screen(color_black);
    select_texture(-1);
    print_at(10, 10, result);
    end_frame();
}

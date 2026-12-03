// curses.c -- hosted: curses on the terminal, one string on the screen.
#include <curses.h>

int main( void )
{
    initscr();
    mvaddstr( 2, 2, "Hello, 42" );
    refresh();
    endwin();
    return 0;
}

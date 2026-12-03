// bounce.c -- chapter 15: curses on the console. A '*' that you steer with the D-pad inside a box.
//
// <curses.h> draws on the 80 x 24 text terminal. Keys come from v32term_getkey(), which by default pops up
// the on-screen keyboard; a program that has a gamepad in mind installs its own key source, as here: every
// call waits for one frame and returns a key for the D-pad (the vi keys, which curses programs know) or
// ERR when nothing is pressed.
//
//   D-pad: move    A: leave a trail on or off    START: quit
//
// Build: v32cc --hosted bounce.c -o obj/bounce.asm --rom-xml obj/bounce.xml && ./Make.sh
#title "ch15 bounce"

#include <curses.h>
#include <v32term.h>

// a key source for a game pad: one frame per call; left, down, up, right as h, j, k, l; START as q; A as space
int pad_key( void )
{
    v32pad_poll();
    if( v32pad_hit( V32PAD_LEFT ) )
        return 'h';
    if( v32pad_hit( V32PAD_DOWN ) )
        return 'j';
    if( v32pad_hit( V32PAD_UP ) )
        return 'k';
    if( v32pad_hit( V32PAD_RIGHT ) )
        return 'l';
    if( v32pad_hit( V32PAD_A ) )
        return ' ';
    if( v32pad_hit( V32PAD_START ) )
        return 'q';
    return ERR;                                     // no key this frame
}

int main( void )
{
    int y = 10, x = 40;
    int trail = 0;
    int key = 0;

    v32term_key_source = pad_key;                   // curses reads its keys through this hook
    initscr();
    cbreak();
    noecho();
    curs_set( 0 );

    clear();
    box( stdscr, 0, 0 );                            // a border of | and - around the whole screen
    mvprintw( 0, 2, " bounce: D-pad moves, A toggles the trail, START quits " );

    while( key != 'q' )
    {
        mvprintw( LINES - 1, 2, " y = %2d  x = %2d  trail %-3s ", y, x, trail ? "on" : "off" );
        mvaddch( y, x, '*' );
        key = getch();                              // refreshes the screen, then waits for a key
        mvaddch( y, x, trail ? '.' : ' ' );         // what the '*' leaves behind

        if( key == 'h' && x > 1 )
            x--;
        if( key == 'l' && x < COLS - 2 )
            x++;
        if( key == 'k' && y > 1 )
            y--;
        if( key == 'j' && y < LINES - 2 )
            y++;
        if( key == ' ' )
            trail = !trail;
    }
    endwin();
    return 0;
}

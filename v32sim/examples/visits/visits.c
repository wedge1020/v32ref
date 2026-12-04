// visits: a cartridge that talks to the computer it runs on (v32sim chapter 15).
//
//   channel 0  a serial device: the program says hello, then sends back
//              every word it receives, in capitals
//   channel 1  a storage device: word 0 of the host's file counts the visits
//
// Built with v32cc and the v32dev library of the v32io project (serial.h,
// storage.h): see the Makefile.
#include "video.h"
#include "string.h"
#include "serial.h"
#include "storage.h"

int  visits  = -1;          // -1: no storage device
int  lines   = 0;           // lines sent back
bool serial_ok = false;     // the serial device answered
bool hung_up = false;       // ... and has hung up since

void print_number (int x, int y, int value)
{
    int  text[12];

    itoa (value, text, 10);
    print_at (x, y, text);
}

void draw (void)
{
    clear_screen (color_black);
    print_at (10, 10, "VISITS");
    if (visits >= 0)
    {
        print_at (10, 40, "visit number");
        print_number (150, 40, visits);
    }
    else
    {
        print_at (10, 40, "no storage device on channel 1");
    }
    if (!serial_ok)
    {
        print_at (10, 70, "no serial device on channel 0");
        return;
    }
    print_at (10, 70, "lines echoed");
    print_number (150, 70, lines);
    if (hung_up)
    {
        print_at (10, 100, "the host hung up");
    }
}

void main (void)
{
    serial  *term  = serial_init (0);
    storage *disk  = storage_init (1);
    int      count[1];
    int      text[12];
    int      c     = 0;

    // the storage device: read the count, add one, write it back
    if (storage_wait_ready (&disk, 60))
    {
        count[0] = 0;
        storage_read_words  (&disk, 0, count, 1);
        count[0] = count[0] + 1;
        storage_write_words (&disk, 0, count, 1);
        storage_flush       (&disk);
        visits   = count[0];
    }

    // the serial device: say hello
    serial_ok = serial_wait_ready (&term, 60);
    if (serial_ok)
    {
        itoa (visits, text, 10);
        serial_puts (&term, "hello from vircon32, visit ");
        serial_puts (&term, text);
        serial_puts (&term, "\n");
    }

    // then one frame at a time: let the host answer, take what it sent
    while (true)
    {
        draw ();
        end_frame ();
        serial_probe  (&term);
        storage_probe (&disk);
        if (!serial_ok || hung_up)
        {
            continue;
        }

        c = serial_getc (&term);
        while (c >= 0)
        {
            if (c >= 'a' && c <= 'z')
            {
                c = c - 'a' + 'A';
            }
            serial_putc (&term, c);
            if (c == '\n')
            {
                lines = lines + 1;
            }
            c = serial_getc (&term);
        }

        // the host hung up, and everything it sent has been read
        hung_up = serial_hup (&term);
    }
}

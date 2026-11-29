// v32ref: expect-fail
// nohdr.c: uses a hint macro without including the header that holds the hints.
#include "video.h"

void main( void )
{
    select_texture( TEX_SHIP );
}

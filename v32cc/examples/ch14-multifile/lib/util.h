// util.h: tiny helpers that every file of the project may use.
// They are `static inline` and live in the header on purpose: each file that includes this gets its
// own copy, so there is nothing to link and nothing to clash, and a one-line function stays one line.
#ifndef UTIL_H
#define UTIL_H

// the value, held between low and high (inclusive)
static inline int clamp( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

// -1, 0 or 1 by the sign of the value
static inline int sign( int value )
{
    return ( value > 0 ) - ( value < 0 );
}

#endif

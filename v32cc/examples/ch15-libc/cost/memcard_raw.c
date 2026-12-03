// memcard_raw.c -- NOT hosted: the stock memcard.h, one word written to the card.
#include "memcard.h"

game_signature signature = "COST";

int main( void )
{
    int value = 42;

    if( card_is_connected() && ( card_is_empty() || card_signature_matches( &signature ) ) )
    {
        card_write_data( &value, 20, 1 );
        card_write_signature( &signature );
    }
    return 0;
}

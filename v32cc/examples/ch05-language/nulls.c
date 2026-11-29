// nulls.c -- NULL is -1; a pointer is true when it is not NULL; a stored 0 is a real address.
#title "nulls"
#include "show.h"

int* never_set;        // a global: zeroed at start-up, which is NOT null here

int main( void )
{
    int* from_constant = 0;      // the constant 0 becomes NULL
    int* from_null     = NULL;
    int  zero          = 0;
    int* from_variable = (int*)zero;   // a run-time 0 is just the address 0

    show_int( "(int)NULL                 = ", (int)NULL );
    show_int( "(int)from_constant        = ", (int)from_constant );
    show_int( "(int)from_variable        = ", (int)from_variable );
    show_int( "(int)never_set            = ", (int)never_set );

    show_int( "from_constant is true     = ", from_constant ? 1 : 0 );
    show_int( "from_null == NULL         = ", from_null == NULL );
    show_int( "!from_null                = ", !from_null );
    show_int( "from_variable is true     = ", from_variable ? 1 : 0 );
    show_int( "never_set is true         = ", never_set ? 1 : 0 );

    // address 0 is ordinary RAM: reading it is allowed
    show_int( "*from_variable (RAM[ 0 ]) = ", *from_variable );

    show_forever();
    return 0;
}

// libhint.c: a library source that carries a #texture hint (the mistake): it archives (since v32cc 20261203-dev), but every cartridge that links it then holds the picture.
#include "cartridge.h"

int libhint_sheet( void )
{
    return TEX_SHEET;
}

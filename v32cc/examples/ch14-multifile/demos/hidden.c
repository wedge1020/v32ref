// hidden.c: asks for hidden, which util.c declares static.
extern int hidden;

int main( void )
{
    return hidden;
}

// sprite.c: sprite sheets. See sprite.h.
#include "video.h"
#include "sprite.h"

void sheet_init( Sheet* sheet, int texture, int cell_w, int cell_h, int columns, int cells )
{
    sheet->texture = texture;
    sheet->cell_w = cell_w;
    sheet->cell_h = cell_h;
    sheet->columns = columns;
    sheet->cells = cells;
}

void sheet_define( const Sheet* sheet )
{
    select_texture( sheet->texture );

    for( int i = 0; i < sheet->cells; i++ )
    {
        int x = ( i % sheet->columns ) * sheet->cell_w;
        int y = ( i / sheet->columns ) * sheet->cell_h;

        select_region( i );
        define_region( x, y, x + sheet->cell_w - 1, y + sheet->cell_h - 1,
                       x + sheet->cell_w / 2, y + sheet->cell_h / 2 );
    }
}

void sprite_draw( const Sheet* sheet, int cell, int x, int y )
{
    select_texture( sheet->texture );
    select_region( cell );
    draw_region_at( x, y );
}

void sprite_draw_tinted( const Sheet* sheet, int cell, int x, int y, int color )
{
    set_multiply_color( color );
    sprite_draw( sheet, cell, x, y );
    set_multiply_color( color_white );
}

void sprite_rect( const Sheet* sheet, int solid_cell, int x, int y, int w, int h, int color )
{
    select_texture( sheet->texture );
    select_region( solid_cell );
    set_region_hotspot( 0, 0 );         // the corner, so that (x, y) is the rectangle's corner
    set_multiply_color( color );
    set_drawing_scale( (float)w / sheet->cell_w, (float)h / sheet->cell_h );
    draw_region_zoomed_at( x, y );

    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}

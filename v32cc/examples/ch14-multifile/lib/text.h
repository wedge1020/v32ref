// text.h: text in the BIOS font, with a size and an alignment (the helpers of chapter 7 and chapter 10).
// The BIOS font is texture -1, so none of this needs a texture of the game's own.
#ifndef LIBGAME_TEXT_H
#define LIBGAME_TEXT_H

// the width in pixels of a text drawn at this scale
int text_width( const char* text, int scale );

// draws the text with its top-left corner at (x, y), each glyph enlarged 'scale' times
void text_at( int x, int y, const char* text, int scale );

// draws the text centred on the screen at height y
void text_centered( int y, const char* text, int scale );

// draws a whole number at (x, y); a negative one gets its minus sign
void text_number( int x, int y, int value, int scale );

#endif

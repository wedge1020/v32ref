#pragma once
// text.hpp: Text, drawing strings and numbers with the BIOS font.
//
// The BIOS texture (number -1) is always present and holds one 10 x 20 pixel glyph per
// character code: the region number IS the character.  Text draws a string by selecting each
// glyph and drawing it, which also lets it tint and enlarge the text (the SDK's print_at can do
// neither).  Strings are zero-terminated words, one character per word.

#include "video.h"
#include "string.h"

class Text {
public:
    int color;        // multiply color of the glyphs (the font is white)
    int scale;        // whole-number enlargement: 1 = 10 x 20 pixels per character

    Text(int textColor = color_white, int textScale = 1) : color(textColor), scale(textScale) {}

    int charWidth() const  { return bios_character_width * scale; }
    int charHeight() const { return bios_character_height * scale; }
    int width(const char *s) const { return strlen(s) * bios_character_width * scale; }

    // Draws s with its top-left corner at (x, y).  A '\n' starts a new line below.
    void draw(int x, int y, const char *s) const {
        int previousTexture = get_selected_texture();
        select_texture(-1);
        set_multiply_color(color);
        if (scale != 1) set_drawing_scale(scale, scale);
        int cx = x;
        int cy = y;
        for (int i = 0; s[i] != 0; i++) {
            if (s[i] == '\n') {
                cx = x;
                cy += charHeight();
            } else {
                select_region(s[i]);
                if (scale == 1) draw_region_at(cx, cy);
                else            draw_region_zoomed_at(cx, cy);
                cx += charWidth();
            }
        }
        if (color != color_white) set_multiply_color(color_white);
        select_texture(previousTexture);
    }

    // The same, centered on the screen's middle column.
    void drawCentered(int y, const char *s) const {
        draw((screen_width - width(s)) / 2, y, s);
    }

    // The same, ending at x (right-aligned).
    void drawRight(int x, int y, const char *s) const {
        draw(x - width(s), y, s);
    }

    // A whole number in decimal.
    void number(int x, int y, int value) const {
        char digits[16];
        itoa(value, digits, 10);
        draw(x, y, digits);
    }

    // A number padded with leading zeros to "places" digits (scores: 00420).
    void numberPadded(int x, int y, int value, int places) const {
        char digits[16];
        itoa(value, digits, 10);
        char padded[16];
        int len = strlen(digits);
        int pad = places - len;
        int n = 0;
        while (pad > 0 && n < 15) { padded[n] = '0'; n++; pad--; }
        for (int i = 0; i < len && n < 15; i++) { padded[n] = digits[i]; n++; }
        padded[n] = 0;
        draw(x, y, padded);
    }
};

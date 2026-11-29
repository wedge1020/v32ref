// typing.cpp: a keyboard on Gamepad 2 with the v32io driver (chapter 18)
#title "Typing"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>
#include <v32/keyboard.hpp>

v32::Keyboard keyboard(v32::SecondGamepadPort);   // a v32io keyboard on "Gamepad 2"

void main() {
    std::string text;
    int pressed = 0;
    while (true) {
        keyboard.probe();                         // once on EVERY frame
        for (int key = keyboard.read(); key > 0; key = keyboard.read()) {
            pressed++;
            if (key == v32::KeyEnter) text.clear();
            else if (key == v32::KeyBackspace) { if (!text.empty()) text.pop_back(); }
            else if (keyboard.glyph(key) > 0) text += (char)keyboard.glyph(key);
        }
        clear_screen(color_black);
        print_at(10, 10, "type something (Enter clears)");
        print_at(10, 40, text.c_str());
        std::string info = "keys read: " + std::to_string(pressed);
        print_at(10, 330, info.c_str());
        end_frame();
    }
}

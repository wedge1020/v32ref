// strings.cpp: std::string on Vircon32 (chapter 16)
#title "Strings"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

// A score label built with std::string: "SCORE 001500".
std::string scoreLabel(int score) {
    std::string digits = std::to_string(score);
    std::string text = "SCORE ";
    for (int i = digits.size(); i < 6; i++) text += '0';
    text += digits;
    return text;
}

void line(int y, const std::string &s) {
    print_at(10, y, s.c_str());
}

void main() {
    std::string name = "ann";
    std::string label = scoreLabel(1500);
    std::string joined = name + ":" + std::to_string(42);
    std::string tail = label.substr(6);

    // 63 characters is the default capacity: a longer string is cut.
    std::string big(70, 'x');

    while (true) {
        clear_screen(color_black);
        line(10, label);
        line(30, joined);
        line(50, tail);
        line(70, "find \"ann\": " + std::to_string(joined.find("ann")));
        line(90, "find \"zz\": " + std::to_string(joined.find("zz")));
        line(110, "size of big: " + std::to_string(big.size()));
        line(130, "capacity: " + std::to_string(big.capacity()));
        line(150, "sizeof(string): " + std::to_string((int)sizeof(std::string)));
        end_frame();
    }
}

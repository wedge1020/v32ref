// v32ref: expect-fail -- loopcond.cpp: a literal converted to a string in a loop condition (meant to fail)
#include <string>
int count(const std::string &s) { return s.size(); }
void main() {
    int n = 0;
    while (count("x") < 3) n++;
}

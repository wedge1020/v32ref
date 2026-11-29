// inplace.cpp: read the C that std::array and std::vector become (chapter 16)
// v32c++ -vv --no-inline-containers -o obj/inplace.c inplace.cpp   shows the calls instead
#include <array>
#include <vector>

std::array<int, 4> a;
std::vector<int> v;

int f(int i) { return a[i] + v[i]; }

void main() {
    v.push_back(1);
    f(0);
}

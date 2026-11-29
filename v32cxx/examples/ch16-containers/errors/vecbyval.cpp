// v32ref: expect-fail -- vecbyval.cpp: a std::vector copied by value (meant to fail)
#include <vector>
void take(std::vector<int> v) {}
void main() {
    std::vector<int> a;
    std::vector<int> b = a;
    take(a);
}

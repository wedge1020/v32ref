// map.cpp: there is no std::map (meant to fail)
#include <map>
void main() {
    std::map<int, int> m;
}

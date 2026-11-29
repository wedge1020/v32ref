// vecdtor.cpp: a std::vector of a class with a destructor (a warning)
#include <vector>
class Res {
public:
    int h;
    Res() : h(1) {}
    ~Res() { h = 0; }
};
std::vector<Res> v;
void main() {
    v.push_back(Res());
}

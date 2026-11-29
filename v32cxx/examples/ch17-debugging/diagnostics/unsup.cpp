// v32ref: expect-fail -- unsup.cpp: two features v32c++ does not have (meant to fail)
class Counter {
public:
    static int count;
    int n;
};
void main() {
    auto f = [](int x) { return x + 1; };
}

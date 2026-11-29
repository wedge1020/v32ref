// v32ref: expect-fail -- not-supported/nested.cpp: no nested classes or class-scope enums
class Outer {
public:
    enum Mode { Slow, Fast };
    class Inner { public: int v; };
    Inner in;
};

int main() {
    Outer o;
    return o.in.v;
}

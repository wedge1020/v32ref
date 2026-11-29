// v32ref: expect-fail -- not-supported/statics.cpp: static class members (chapter 6 shows what to write instead)
class Counter {
public:
    static int count;
    Counter() { count++; }
};

int Counter::count = 0;

int main() {
    Counter c;
    return Counter::count;
}

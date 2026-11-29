// v32ref: expect-fail -- not-supported/multiple.cpp: single inheritance only
class A { public: int a; };
class B { public: int b; };
class C : public A, public B { public: int c; };

int main() {
    C c;
    return c.a;
}

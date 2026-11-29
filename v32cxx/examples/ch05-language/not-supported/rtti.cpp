// not-supported/rtti.cpp: no RTTI (typeid), dynamic_cast only with a warning
class Base { public: virtual void f() { } };
class Derived : public Base { public: int d; };

int main() {
    Base *b = new Derived();
    Derived *d = dynamic_cast<Derived *>(b);
    return d->d;
}

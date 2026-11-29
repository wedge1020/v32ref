// encapsulation.cpp: private data, a class invariant, const methods, friend
#title "encapsulation"
#include "../ch05-language/show.hpp"

// Health keeps 0 <= current <= maximum true, whatever the callers do
class Health {
public:
    Health(int max) : maximum(max), current(max) { }

    void damage(int amount) {
        current -= amount;
        if (current < 0) current = 0;
    }

    void heal(int amount) {
        current += amount;
        if (current > maximum) current = maximum;
    }

    int  value() const   { return current; }       // const: promises not to change *this
    bool dead() const    { return current == 0; }
    int  percent() const { return current * 100 / maximum; }

private:
    int maximum;
    int current;

    friend void debug_set(Health &h, int value);   // a friend may touch the private part
};

void debug_set(Health &h, int value) {
    h.current = value;
}

int main() {
    Health hp(50);
    hp.damage(80);                       // clamped at 0
    show::add("after 80 damage: ", hp.value());
    int d = hp.dead();
    show::add("dead? ", d);
    hp.heal(20);
    show::add("after healing 20: ", hp.value());
    show::add("percent: ", hp.percent());
    debug_set(hp, 49);
    show::add("debug_set(hp, 49): ", hp.value());
    show::forever();
    return 0;
}

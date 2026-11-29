// fixed.hpp: Fixed, a 24.8 fixed-point number, as a value type with operators and conversions
//
//   Fixed speed(2);                 // from an int (a converting constructor)
//   Fixed x = 100;                  // same, in an initialization
//   x += speed * Fixed(0.5f);       // Fixed * Fixed, from a float
//   int pixel = x;                  // conversion operator: truncates to an int
//   float f = x;                    // conversion operator: to a float
//
// The value is `raw`, the number multiplied by 256. Integers add and subtract exactly and
// behave identically on every machine, which is the one reason to prefer this over float
// (the console's float is a hardware instruction and is faster: see bench6.cpp).
#pragma once

class Fixed {
public:
    int raw;

    Fixed() : raw(0) { }
    Fixed(int whole) : raw(whole * 256) { }
    Fixed(float value) : raw((int)(value * 256.0f)) { }

    operator int() const   { return raw / 256; }
    operator float() const { return raw / 256.0f; }

    Fixed operator+(const Fixed &o) const { Fixed r; r.raw = raw + o.raw; return r; }
    Fixed operator-(const Fixed &o) const { Fixed r; r.raw = raw - o.raw; return r; }
    Fixed operator*(const Fixed &o) const { Fixed r; r.raw = (raw * o.raw) / 256; return r; }
    Fixed operator/(const Fixed &o) const { Fixed r; r.raw = (raw * 256) / o.raw; return r; }

    Fixed &operator+=(const Fixed &o) { raw += o.raw; return *this; }
    Fixed &operator-=(const Fixed &o) { raw -= o.raw; return *this; }

    bool operator<(const Fixed &o) const  { return raw < o.raw; }
    bool operator>(const Fixed &o) const  { return raw > o.raw; }
    bool operator==(const Fixed &o) const { return raw == o.raw; }
};

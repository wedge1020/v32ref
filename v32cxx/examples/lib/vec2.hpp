#pragma once
// vec2.hpp: Vec2 and Rect, the two small value types the game library is built on.
//
// Both hold plain floats and have no destructor, so they can live anywhere (members, locals,
// arrays) at no cost beyond their words, and be copied with "=".  v32c++ lets you pass and
// return them by value (it rewrites that into hidden pointers for the Vircon32 C compiler);
// pass them as "const Vec2 &" in code that runs often.

#include "math.h"

// A point or a vector in the plane: x grows to the right, y grows DOWN (screen coordinates).
class Vec2 {
public:
    float x;
    float y;

    // One constructor with default arguments (not two overloads): v32c++ converts an int
    // argument to float for a function with a single signature, but not when the name is
    // overloaded, so Vec2(3, 4) and Vec2() both work.
    Vec2(float px = 0.0, float py = 0.0) : x(px), y(py) {}

    Vec2 operator+(const Vec2 &o) const { return Vec2(x + o.x, y + o.y); }
    Vec2 operator-(const Vec2 &o) const { return Vec2(x - o.x, y - o.y); }
    Vec2 operator*(float k) const       { return Vec2(x * k, y * k); }
    Vec2 operator/(float k) const       { return Vec2(x / k, y / k); }
    Vec2 operator-() const              { return Vec2(-x, -y); }

    void operator+=(const Vec2 &o) { x += o.x; y += o.y; }
    void operator-=(const Vec2 &o) { x -= o.x; y -= o.y; }
    void operator*=(float k)       { x *= k; y *= k; }

    bool operator==(const Vec2 &o) const { return x == o.x && y == o.y; }
    bool operator!=(const Vec2 &o) const { return x != o.x || y != o.y; }

    float dot(const Vec2 &o) const    { return x * o.x + y * o.y; }
    float lengthSquared() const       { return x * x + y * y; }   // no sqrt: cheap
    float length() const              { return sqrt(x * x + y * y); }

    // The same direction with length 1 (the zero vector stays zero).
    Vec2 normalized() const {
        float len = length();
        if (len == 0.0) return Vec2(0.0, 0.0);
        return Vec2(x / len, y / len);
    }
};

// An axis-aligned rectangle: top-left corner (x, y), size w by h.  Collision tests live here.
class Rect {
public:
    float x;
    float y;
    float w;
    float h;

    Rect(float px = 0.0, float py = 0.0, float pw = 0.0, float ph = 0.0)
        : x(px), y(py), w(pw), h(ph) {}

    float right() const  { return x + w; }
    float bottom() const { return y + h; }
    Vec2 center() const  { return Vec2(x + w / 2.0, y + h / 2.0); }

    bool contains(const Vec2 &p) const {
        return p.x >= x && p.x < x + w && p.y >= y && p.y < y + h;
    }

    // True when the two rectangles share at least one point of area.
    bool overlaps(const Rect &o) const {
        return x < o.x + o.w && o.x < x + w && y < o.y + o.h && o.y < y + h;
    }
};

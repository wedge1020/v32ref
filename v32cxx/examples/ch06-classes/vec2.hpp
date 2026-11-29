// vec2.hpp: a 2D vector as a value type: copied freely, no heap, operators for the maths
//
//   Vec2 a(1.0f, 2.0f);
//   Vec2 b = a + Vec2(3.0f, 4.0f) * 0.5f;
//   a += b;
//
// Cost: two words per object. An operator is an ordinary function call (see chapter 6),
// and one that returns a Vec2 returns it through a hidden pointer.
#pragma once

class Vec2 {
public:
    float x;
    float y;

    Vec2() : x(0.0f), y(0.0f) { }
    Vec2(float px, float py) : x(px), y(py) { }

    Vec2 operator+(const Vec2 &o) const { return Vec2(x + o.x, y + o.y); }
    Vec2 operator-(const Vec2 &o) const { return Vec2(x - o.x, y - o.y); }
    Vec2 operator*(float k) const       { return Vec2(x * k, y * k); }
    Vec2 operator-() const              { return Vec2(-x, -y); }

    Vec2 &operator+=(const Vec2 &o) {
        x += o.x;
        y += o.y;
        return *this;
    }

    Vec2 &operator*=(float k) {
        x *= k;
        y *= k;
        return *this;
    }

    bool operator==(const Vec2 &o) const { return x == o.x && y == o.y; }

    float dot(const Vec2 &o) const { return x * o.x + y * o.y; }
    float length_squared() const   { return x * x + y * y; }
};

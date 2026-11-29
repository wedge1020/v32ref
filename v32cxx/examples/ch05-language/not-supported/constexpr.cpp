// v32ref: expect-fail -- not-supported/constexpr.cpp: no constexpr (use an enum constant or a #define for sizes)
constexpr int Size = 8;
int table[Size];

int main() {
    return table[0];
}

// lowering.cpp: two places where v32c++ rewrites code for Vircon32 (chapter 17)
int pick(int a, int b) {
    int m = a > b ? a : b;      // a ternary in a declaration
    return m >> 1;              // a signed shift
}
void main() { int r = pick(3, 4); }

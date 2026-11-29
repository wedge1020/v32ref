// warn.cpp: a warning, not an error
void helper(int a) { }
void main() {
    int unused_total = 0;
    unsigned u = 3;
    helper(u);
}

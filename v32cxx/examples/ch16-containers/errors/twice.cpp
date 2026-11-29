// v32ref: expect-fail -- twice.cpp: there are no templates (meant to fail)
template <typename T>
T twice(T x) { return x + x; }
void main() { int a = twice(3); }

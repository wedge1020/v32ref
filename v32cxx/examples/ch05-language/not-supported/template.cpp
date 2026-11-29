// v32ref: expect-fail -- not-supported/template.cpp: templates are out of scope (the containers are built in instead)
template <typename T>
T biggest(T a, T b) {
    if (a > b) return a;
    return b;
}

int main() {
    return biggest(1, 2);
}

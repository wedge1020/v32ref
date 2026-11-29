// v32ref: expect-fail -- not-supported/exceptions.cpp: no exceptions
int main() {
    try {
        throw 1;
    } catch (int e) {
        return e;
    }
    return 0;
}

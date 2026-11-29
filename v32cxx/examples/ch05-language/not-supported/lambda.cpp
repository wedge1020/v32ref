// v32ref: expect-fail -- not-supported/lambda.cpp: no lambdas
int main() {
    int k = 3;
    auto twice = [k](int v) { return v * k; };
    return twice(2);
}

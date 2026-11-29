// v32ref: expect-fail -- nat2.cpp: by-value use of a native type (meant to fail)
#include "memcard.h"
native game_signature;
game_signature sig;                 // by value: not allowed
int size() { return sizeof(game_signature); }
void use(game_signature *p) { card_read_signature(p); }
void main() {}

# chapter 10: type, then wait for the program before typing again
run 10
kbd type "one\n"
until "LAST: one$"
until "_$"
kbd type "two\n"
until "LAST: two$"
console

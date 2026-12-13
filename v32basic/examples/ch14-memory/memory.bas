' memory.bas -- chapter 14: memory and assembly. Addresses are word addresses; PEEK and POKE move a
' whole 32-bit word; ASM puts instructions in the middle of the program.
'$TITLE: 'Memory and assembly'
DEFINT A-Z

TYPE PointT
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM p AS PointT, table(3)

' VARPTR: where a variable, an element or a field lives
n = 1234
PRINT "n lives at &H"; HEX$(VARPTR(n)); " and holds"; PEEK(VARPTR(n))
POKE VARPTR(n), 99                  ' writing the word is writing the variable
PRINT "after POKE, n ="; n
p.x = 7: p.y = 8
PRINT "p.y is one word after p.x:"; VARPTR(p.y) - VARPTR(p.x); " PEEK gives"; PEEK(VARPTR(p.x) + 1)
FOR i = 0 TO 3: POKE VARPTR(table(0)) + i, i * i: NEXT  ' the elements of an array are next to each other
PRINT "table:"; table(0); table(1); table(2); table(3)

' SADD: a string's characters, one per word
s$ = "BASIC"
a = SADD(s$)
PRINT "the characters of s$:"; PEEK(a); PEEK(a + 1); PEEK(a + 2); "... "; CHR$(PEEK(a + 4))
POKE a, ASC("b")
PRINT "after POKE: "; s$

' a SINGLE is a float word: its bits, as an INTEGER sees them
f! = 1
PRINT "1.0 as bits: &H"; HEX$(PEEK(VARPTR(f!)))

' ASM: one instruction per string; {name} is a numeric variable, {&name} its address
x = 37
ASM "mov R0, {x}", "iadd R0, 5", "mov {y}, R0"
PRINT "37 + 5 in assembly ="; y
ASM "mov R0, {x}", "imul R0, R0", "mov {sq}, R0"
PRINT "37 squared ="; sq
ASM "in R0, TIM_FrameCounter", "mov {fc}, R0"          ' an I/O port, read by name
PRINT "frame counter port:"; fc; " FRAMES:"; FRAMES
PRINT "Twice(21) ="; Twice(21)

' a FUNCTION in assembly: {Twice} is its result
FUNCTION Twice (BYVAL v)
    ASM "mov R0, {v}", "shl R0, 1", "mov {Twice}, R0"
END FUNCTION

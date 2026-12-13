' tour.bas -- chapter 5: a tour of the BASIC that V32BASIC takes, printed on the text screen.
'$TITLE: 'Language tour'
DEFINT I-N                          ' names that start with I to N are whole numbers

TYPE PointT                         ' a record: numbers and other records, no strings
    x AS SINGLE
    y AS SINGLE
END TYPE

CONST PI! = 3.1415927, SIDES = 5
DIM SHARED corners(SIDES - 1) AS PointT
DIM names$(2), grid(1 TO 3, 1 TO 3)

' numbers: INTEGER is 32 bits on this console, SINGLE and DOUBLE are both 32-bit floats
big& = 2147483647
PRINT "integer"; 32767 + 1; "  long"; big&; "  7 / 2 ="; 7 / 2; "  7 \ 2 ="; 7 \ 2; "  7 MOD 2 ="; 7 MOD 2
PRINT "rounding: CINT(2.5) ="; CINT(2.5); " CINT(3.5) ="; CINT(3.5); " FIX(-2.7) ="; FIX(-2.7); " INT(-2.7) ="; INT(-2.7)
PRINT "true is"; (1 < 2); " false is"; (1 > 2); " NOT 0 ="; NOT 0

' strings: any length, no garbage collector
s$ = "Vircon32"
PRINT LEFT$(s$, 3); "|"; MID$(s$, 4, 3); "|"; RIGHT$(s$, 2); "|"; UCASE$("basic"); "|"; LEN(s$); ASC(s$, 2); INSTR(s$, "32")
MID$(s$, 1, 1) = "v"
PRINT s$; " "; STR$(42); " "; VAL("3.5") * 2; " "; HEX$(255); " "; STRING$(5, "*")

' arrays, DATA and READ
FOR i = 0 TO 2: READ names$(i): NEXT
DATA "zero", "one", "two"
FOR i = 1 TO 3: FOR j = 1 TO 3: grid(i, j) = i * j: NEXT j, i
PRINT names$(1); " "; names$(2); " grid(2,3) ="; grid(2, 3); " bounds"; LBOUND(grid, 2); UBOUND(grid, 2)

' records, a SUB and a FUNCTION
MakePolygon 100
PRINT USING "corner 1 at (###.#, ###.#), perimeter ####.##"; corners(1).x; corners(1).y; Perimeter
PRINT "factorial(10) ="; Factorial&(10); "  reversed: "; Reverse$("stressed")

' decisions and loops
FOR n = 1 TO 15
    SELECT CASE n
    CASE IS > 12
        PRINT "big";
    CASE 3, 6, 9, 12
        PRINT "fizz";
    CASE ELSE
        PRINT n;
    END SELECT
    IF n < 15 THEN PRINT ",";
NEXT
PRINT
count = 0
DO WHILE count < 5
    count = count + 1
    IF count = 3 THEN GOSUB Three
LOOP
PRINT "count"; count
END

Three:
    PRINT "GOSUB at 3"
    RETURN

' the corners of a regular polygon around (160, 120)
SUB MakePolygon (radius)
    FOR i = 0 TO SIDES - 1
        a! = 2 * PI! * i / SIDES
        corners(i).x = 160 + radius * COS(a!)
        corners(i).y = 120 + radius * SIN(a!)
    NEXT
END SUB

FUNCTION Perimeter!
    FOR i = 0 TO SIDES - 1
        j = (i + 1) MOD SIDES
        dx! = corners(j).x - corners(i).x
        dy! = corners(j).y - corners(i).y
        total! = total! + SQR(dx! * dx! + dy! * dy!)
    NEXT
    Perimeter! = total!
END FUNCTION

FUNCTION Factorial& (n)             ' recursion: each call has its own n
    IF n <= 1 THEN Factorial& = 1 ELSE Factorial& = n * Factorial&(n - 1)
END FUNCTION

FUNCTION Reverse$ (t$)
    FOR i = LEN(t$) TO 1 STEP -1
        r$ = r$ + MID$(t$, i, 1)
    NEXT
    Reverse$ = r$
END FUNCTION

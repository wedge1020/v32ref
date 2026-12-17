' bug.bas -- one element too far (chapter 14, Debugging: build with -g, then break bas_error, bt)
DEFINT A-Z
DIM SHARED heights(9)
FOR i = 0 TO 9: heights(i) = i * 3: NEXT
total = SumTo(10)
PRINT "total"; total

FUNCTION SumTo (n)
    s = 0
    FOR i = 0 TO n
        s = s + heights(i)
    NEXT
    SumTo = s
END FUNCTION

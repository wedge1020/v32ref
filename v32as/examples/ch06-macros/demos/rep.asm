; rep.asm: %rep, %@, %assign, %exitrep (a demo for -E -P)

; 1. repeat instructions: clear four consecutive variables with no loop
_main:
    mov   R0, 0
%rep 4
    mov   [%@], R0              ; %@ is the iteration number: 1, 2, 3, 4
%endrep

; 2. repeat data: a table of squares, computed while assembling
_squares:
%assign i 0
%rep 8
    integer %eval(i * i)
%assign i i + 1
%endrep

; 3. leave early
%assign n 1
%rep 100
%if n * n > 50
    %exitrep
%endif
%assign n n + 1
%endrep
    mov   R0, n                 ; the first n whose square is above 50

; 4. a private label (%%name) is new on every iteration of a %rep
%rep 2
    mov   R1, 3
%%spin:
    isub  R1, 1
    jt    R1, %%spin
%endrep

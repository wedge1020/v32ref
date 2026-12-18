; score.inc: SHOW writes a number at a column of the top text line (chapter 17)
%macro SHOW 2
    mov   R0, %2
    mov   R2, %1
    call  _show
%endmacro

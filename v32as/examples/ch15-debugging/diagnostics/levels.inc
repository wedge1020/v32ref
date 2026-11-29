; levels.inc: checks its own settings at preprocessing time
%ifndef LEVEL
  %error "levels.inc needs -DLEVEL=n (1 to 3)"
%endif
%rep 4
  %if %@ >= LEVEL
    %warning "this iteration is past the level"
  %endif
%endrep

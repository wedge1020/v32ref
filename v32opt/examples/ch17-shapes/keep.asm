; keep.asm: chapter 17. Which functions dce keeps: one reached through a register, one exported
; with "global", and one that nothing names.
;
; expect: 7
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  mov R1, __function_by_register
  call R1
  mov [0x1000], R0
  ret

__function_by_register:
  mov R0, 7
  ret

__function_unused:
  ret

global __function_exported
__function_exported:
  ret

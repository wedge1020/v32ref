#!/bin/sh
# variants.sh: write the variants of chapter 17 into var/. Each is one of the programs of this
# folder with one thing changed, so that the difference between two files is that thing.
cd "$(dirname "$0")" || exit 2
mkdir -p var || exit 2
nl='
'
# variant NAME FROM SED-SCRIPT...
variant() {
    out=var/$1.asm; from=$2; shift 2
    sed "$@" "$from" > "$out" || exit 2
    ! cmp -s "$from" "$out" || { echo "variants.sh: $out is the same as $from" >&2; exit 2; }
}
# a function with a leaf to call, appended at the end
nothing() { printf '\n;@fn __function_nothing noinline%s\n__function_nothing:\n  ret\n' "$1" >> var/"$2".asm; }

variant names  shapes.asm -e 's/\.sum_start/_sum_loop/g' -e 's/\.sum_end/_sum_done/g'
variant nofn   shapes.asm -e 's/__function_total/_total/g'

# a CALL in the loop, without and with a list of what the callee changes
variant call   shapes.asm -e '/^\.sum_start:/,/^\.sum_end:/s/^  mov \[BP-2\], R0$/&\n  call __function_nothing/'
nothing "" call
variant clob   var/call.asm -e '1s/^/;@hints 1 abi=caller-save\n/' -e 's/^;@fn __function_nothing noinline$/& clobbers=none/'
variant clob-plain var/clob.asm -e 's/\.sum_start/_sum_loop/g' -e 's/\.sum_end/_sum_done/g'
variant clob-mixed var/clob.asm -e 's/\.sum_start/_sum_loop/g'

# the sum read back through an address after the loop
variant lea        shapes.asm -e '/^\.sum_end:/{n;s/.*/  lea R0, [BP-2]\n  mov R0, [R0]/}'
variant lea-listed var/lea.asm -e 's/^__function_total:/;@fn __function_total escapes=-2\n&/'
variant lea-r1     var/lea-listed.asm -e 's/  lea R0, \[BP-2\]/  lea R1, [BP-2]/' -e 's/  mov R0, \[R0\]/  mov R0, [R1]/'

# the register loop with the counter's step not last, and with the bound in a register
variant regs-step  regs.asm -e '/^  iadd R1, 1$/{N;s/\(.*\)\n\(  iadd R3, 1\)/\2\n\1/}'
variant regs-bound regs.asm -e 's/^  mov R3, 0 .*/&\n  mov R4, 64/' -e 's/^  ilt R2, 64$/  ilt R2, R4/'

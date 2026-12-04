#!/bin/sh
# stockbuild.sh: build a one-file C program with the stock Vircon32 tools, plain and optimized.
#
#   usage: sh stockbuild.sh NAME [V32OPT OPTIONS]         e.g. sh stockbuild.sh work -O3
#
# compile NAME.c -> obj/NAME.asm -> assemble -> packrom -> bin/NAME.v32, and, when v32opt is
# installed, obj/NAME.asm -> v32opt -> obj/NAMEOpt.asm -> ... -> bin/NAMEOpt.v32, the twin of the
# generated scripts (chapter 4) for a build that has no generated script. The options default to
# -O3; NO_OPT=1 skips the twin. The program has no textures or sounds; add them to the XML for yours.
[ $# -ge 1 ] || { echo "usage: $0 NAME [V32OPT OPTIONS]" >&2; exit 2; }
name=$1; shift
[ $# -gt 0 ] || set -- -O3
mkdir -p obj bin || exit 1
xml()   # XML-FILE TITLE VBIN
{
    cat > "$1" <<END
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="$2" version="1.0" />
    <binary path="$3" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
END
}
compile "$name.c" -o "obj/$name.asm" || exit 1
assemble "obj/$name.asm" -o "obj/$name.vbin" || exit 1
xml "obj/$name.xml" "$name" "$name.vbin"
packrom "obj/$name.xml" -o "bin/$name.v32" || exit 1
rm -f "bin/${name}Opt.v32"
if [ -z "$NO_OPT" ] && command -v v32opt >/dev/null 2>&1; then
    v32opt "obj/$name.asm" "$@" -o "obj/${name}Opt.asm" &&
    assemble "obj/${name}Opt.asm" -o "obj/${name}Opt.vbin" &&
    xml "obj/${name}Opt.xml" "$name [optimized]" "${name}Opt.vbin" &&
    packrom "obj/${name}Opt.xml" -o "bin/${name}Opt.v32" ||
    echo "warning: the optimized (Opt) build failed; bin/$name.v32 was built"
fi

#!/bin/sh
# build.sh: compile loops.c with v32cc -O1 (the hints of chapter 8), optimize it, and pack a cartridge.
#
#   usage: sh build.sh [V32OPT OPTIONS...]        e.g.  sh build.sh -O3 -fno-inline
#
# Writes obj/loops.asm (v32cc's output), obj/loops-TAG.asm (v32opt's) and bin/loops-TAG.v32, where TAG
# is the options without spaces (bin/loops-O3-fno-inline.v32). Without options there is no v32opt and
# TAG is "-plain". Set TAG (starting with a dash) to choose another name.
# Assembles with v32as.
mkdir -p obj bin || exit 1
v32cc -S -O1 loops.c -o obj/loops.asm || exit 1
if [ $# -gt 0 ]; then
    tag=${TAG:-$(echo "$*" | tr -d ' ')}        # -O3-fno-inline: the name is loops-O3-fno-inline
    v32opt obj/loops.asm "$@" -o "obj/loops$tag.asm" || exit 1
else
    tag=${TAG:--plain}
    cp obj/loops.asm "obj/loops$tag.asm" || exit 1
fi
v32as "obj/loops$tag.asm" -o "obj/loops$tag.vbin" || exit 1
cat > "obj/loops$tag.xml" <<END
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="loops" version="1.0" />
    <binary path="loops$tag.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
END
packrom "obj/loops$tag.xml" -o "bin/loops$tag.v32" >/dev/null || exit 1
echo "bin/loops$tag.v32"

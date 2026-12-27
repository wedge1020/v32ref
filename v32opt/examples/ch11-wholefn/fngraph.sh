#!/bin/sh
# fngraph.sh: draw the control flow graph of one function, as v32opt sees it.
#
#   usage: sh fngraph.sh FILE.asm FUNCTION [V32OPT OPTIONS...]
#   e.g.   sh fngraph.sh work.asm calculation            (the input:  -O0)
#          sh fngraph.sh work.asm calculation -O2        (after -O2)
#
# Runs v32opt with --dot, keeps the blocks from the one labelled __function_FUNCTION up to the
# next function, and writes FUNCTION.dot; with Graphviz installed, also FUNCTION.svg
# (dot -Tsvg). The graph is of v32opt's OUTPUT: with -O0 that is the input unchanged.
file=${1:?usage: sh fngraph.sh FILE.asm FUNCTION [OPTIONS...]}
fn=${2:?usage: sh fngraph.sh FILE.asm FUNCTION [OPTIONS...]}
shift 2
[ $# -gt 0 ] || set -- -O0
all=${TMPDIR:-/tmp}/fngraph.$$.dot
v32opt "$file" "$@" --dot "$all" -o /dev/null || exit 1
awk -v fn="__function_$fn" '
    /^ *block_[0-9]+ \[label=/ {
        if( index( $0, "(" fn ")" ) || index( $0, "(" fn "," ) ) inside = 1
        else if( inside && index( $0, "(__function_" ) ) inside = 0
        split( $1, b, " " ); if( inside ) keep[b[1]] = 1
        if( inside ) nodes = nodes $0 "\n"
        next
    }
    /->/ { edges[++n] = $0 }
    END {
        print "digraph " "\"" fn "\" {"
        print "    node [shape=box, fontname=\"Courier\"];"
        printf "%s", nodes
        for( i = 1; i <= n; i++ ) {
            split( edges[i], e, /[ ;]+/ )        # "", from, "->", to
            if( (e[2] in keep) && (e[4] in keep) ) print edges[i]
        }
        print "}"
    }' "$all" > "$fn.dot"
rm -f "$all"
grep -q 'block_' "$fn.dot" || { echo "$0: no function __function_$fn in the output" >&2; exit 1; }
echo "wrote $fn.dot"
if command -v dot >/dev/null 2>&1; then
    dot -Tsvg "$fn.dot" -o "$fn.svg" && echo "wrote $fn.svg"
fi

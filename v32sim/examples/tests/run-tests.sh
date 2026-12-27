#!/bin/sh
# run-tests.sh: the tests of chapter 12 for the v32as series' Pong, Snake and Starfall.
#
#   ./run-tests.sh            run every test; the exit status is the number of failures
#   ./run-tests.sh --golden   write the reference screenshots in golden/ again
#
# The games are built in their own folders first (./Make.sh there). Set GAMES to test
# other builds of them (the same RAM layout is assumed), OPT=Opt to test the optimized twins
# (pongOpt.v32 ...), and V32SIM to use another v32sim.

cd -- "$(dirname -- "$0")" || exit 1
GAMES=${GAMES:-../../../v32as/examples}
V32SIM=${V32SIM:-v32sim}
PONG=$GAMES/pong/bin/pong$OPT.v32
SNAKE=$GAMES/snake/bin/snake$OPT.v32
STARFALL=$GAMES/scroller/bin/scroller$OPT.v32
OUT=out
rm -rf "$OUT" && mkdir -p "$OUT/pong" "$OUT/snake" "$OUT/starfall"
failed=0
passed=0

pass() { passed=$((passed + 1)); echo "PASS  $1"; }
fail() { failed=$((failed + 1)); echo "FAIL  $1: $2"; sed 's/^/      /' "$OUT/$1.log" | tail -n 5; }

# check NAME STATUS COMMAND...: run COMMAND, its output in out/NAME.log; it passes when
# the exit status is STATUS.
check()
{
    name=$1 want=$2
    shift 2
    "$@" > "$OUT/$name.log" 2>&1 < /dev/null
    got=$?
    if [ "$got" -eq "$want" ]; then
        pass "$name"
    else
        fail "$name" "exit status $got, expected $want"
    fi
}

# session NAME CART [OPTIONS...]: run the commands of NAME.cmd in batch mode.
session()
{
    name=$1 cart=$2
    shift 2
    check "$name" 0 "$V32SIM" -q --fast "$@" -C "$name.cmd" "$cart"
}

# shot NAME CART FRAME [OPTIONS...]: the screen at cartridge frame FRAME must be the
# same, byte for byte, as golden/NAME.png. With --golden, write golden/NAME.png instead.
shot()
{
    img=$1 cart=$2 frame=$3
    shift 3
    name=shot-$img file=$OUT/$img.png
    [ -n "$GOLDEN" ] && file=golden/$img.png
    "$V32SIM" -r -q -x --fast --max-frames=$((frame + 10)) --noextra --screenshot-at="$frame" \
        --screenshot-file="$file" "$@" "$cart" > "$OUT/$name.log" 2>&1 < /dev/null
    got=$?
    if [ -n "$GOLDEN" ]; then
        echo "wrote $file"
    elif [ "$got" -ne 0 ]; then
        fail "$name" "exit status $got, expected 0"
    elif ! cmp -s "$file" "golden/$img.png"; then
        fail "$name" "$file differs from golden/$img.png"
    else
        pass "$name"
    fi
}

GOLDEN=
[ "$1" = "--golden" ] && GOLDEN=1

if [ -z "$GOLDEN" ]; then
    # Pong
    session pong/title "$PONG"
    session pong/two   "$PONG" --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'
    session pong/lose  "$PONG" --input='START@30,UP@40-80'
    check   pong/point 0 "$V32SIM" -r -q -x --fast --max-frames=600 --expect-reach _award_point \
                           --input='START@30,UP@40-80' "$PONG"

    # Snake, with a new memory card for each run of the suite
    python3 "$GAMES/ch14-data/make_card.py" "$OUT/card.bin" > /dev/null
    check   snake/wall 0 "$V32SIM" -r -q -x --fast --max-frames=600 --expect-reach _game_over \
                           --input='START@10' "$SNAKE"
    session snake/eat  "$SNAKE" -M "$OUT/card.bin" --input='START@10,UP@22-24'
    session snake/best "$SNAKE" -M "$OUT/card.bin"

    # Starfall
    session starfall/fire "$STARFALL" --input='START@30,A@60-600'
    session starfall/idle "$STARFALL" --input='START@30'
fi

# The screens
shot pong-title    "$PONG"     10
shot pong-play     "$PONG"     120 --input='START@30,UP@40-80'
shot snake-eat     "$SNAKE"    110 --input='START@10,UP@22-24'
shot starfall-play "$STARFALL" 200 --input='START@30,A@60-600'

[ -n "$GOLDEN" ] && exit 0
echo "$passed passed, $failed failed"
exit $failed

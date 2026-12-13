#!/bin/sh
# smoke.sh: run every cartridge found under the folders given (default: the examples of the
# v32as and v32cc series and of this one) for FRAMES frames (default 300), with no input.
# A cartridge passes if it halts (exit status 0) or is still running at the end (2), or if
# it gives the status that smoke-expect.txt lists for it (the examples that crash on
# purpose). Anything else fails. The exit status is the number of failures.

FRAMES=${FRAMES:-300}
V32SIM=${V32SIM:-v32sim}
HERE=$(dirname -- "$0")
[ $# -eq 0 ] && set -- "$HERE/../../../v32as/examples" "$HERE/../../../v32cc/examples" "$HERE/.."
failed=0
total=0
for cart in $(find "$@" -path '*/bin/*.v32' | sort); do
    total=$((total + 1))
    "$V32SIM" -r -q -x --fast --max-frames="$FRAMES" "$cart" < /dev/null > /dev/null 2>&1
    status=$?
    want="0 or 2"
    while read -r pattern expect; do
        case $pattern in ''|'#'*) continue ;; esac
        case $cart in $pattern) want=$expect; break ;; esac
    done < "$HERE/smoke-expect.txt"
    case " $want " in
        *" $status "*) ;;
        *) failed=$((failed + 1)); echo "FAIL  $cart (exit status $status, expected $want)" ;;
    esac
done
echo "$total cartridges, $failed failed"
exit $failed

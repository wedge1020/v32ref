# draws.awk: read `v32sim --trace-dump=FILE.gtr` and count, for each frame, the clears and the
# draws (GPU_Command 16 is ClearScreen, 17..20 draw the selected region: plain, zoomed,
# rotated, rotated and zoomed). A frame's writes come before its F record. Prints the frames
# whose counts differ from the frame before.
function num(s) { gsub(/[()]/, "", s); return s }
$1 == "W" && $3 == "GPU_Command" {
    v = num($NF)
    if (v == 16) clears++
    else if (v >= 17 && v <= 20) draws++
}
$1 == "F" {
    line = (clears + 0) " clears, " (draws + 0) " draws"
    if (line != last) printf "frame %s: %s\n", $2, line
    last = line; clears = 0; draws = 0
}

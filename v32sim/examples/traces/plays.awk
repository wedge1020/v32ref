# plays.awk: read `v32sim --trace-dump=FILE.str` and print one line for each sound started:
# the frame, the channel and the sound. A frame's writes come before its F record, so the
# plays are kept until the F that ends their frame. SPU_Command 48 is PlaySelectedChannel.
function num(s) { gsub(/[()]/, "", s); return s }
$1 == "W" && $3 == "SPU_SelectedChannel"      { channel = num($NF) }
$1 == "W" && $3 == "SPU_ChannelAssignedSound" { sound[channel] = num($NF) }
$1 == "W" && $3 == "SPU_Command" && num($NF) == 48 {
    plays = plays sprintf("channel %s plays sound %s; ", channel, sound[channel])
}
$1 == "F" && plays != "" { printf "frame %s: %s\n", $2, plays; plays = "" }

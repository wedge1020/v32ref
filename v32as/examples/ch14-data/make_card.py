#!/usr/bin/env python3
"""Make a memory card file for v32sim (and the official emulator): python3 make_card.py FILE

A card file is the 8 bytes "V32-MEMC" followed by the card's 256k words (1 MiB), all zero
for a blank card: 1,048,584 bytes in all. v32sim loads it with  -M FILE  (--memcfile=FILE)
and writes the changes back to the file at the end of every frame.

    python3 make_card.py card.bin              a blank card
    python3 make_card.py card.bin --foreign    a card that holds another game's save
                                               (a signature that is not ours)
Python 3 standard library only.
"""
import struct
import sys

WORDS = 256 * 1024


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        sys.exit(__doc__)
    words = [0] * WORDS
    if "--foreign" in sys.argv:
        for i, ch in enumerate("OTHER GAME 1.0"):
            words[i] = ord(ch)
        words[20] = 12345
    with open(args[0], "wb") as f:
        f.write(b"V32-MEMC" + struct.pack("<%di" % WORDS, *words))
    print("wrote", args[0], 8 + 4 * WORDS, "bytes")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""A memory card file, from the outside (chapter 11): look inside one, or make the awkward cards the game has to cope with.

   python3 cardtool.py dump FILE      the signature and the save of Snake, word by word
   python3 cardtool.py foreign FILE   writes a card that belongs to another game (a different signature)
   python3 cardtool.py damage FILE    changes one score on a Snake card without fixing its checksum
   python3 cardtool.py newer FILE     changes the version of the save on a Snake card to 2

A card file is the 8 bytes "V32-MEMC" followed by 262,144 little-endian 32-bit words."""
import struct
import sys

SIGNATURE_WORDS = 20            # the same numbers as scores.h
SAVE_WORDS = 22                 # sizeof( SaveData ): a version, five lines of four words, a checksum


def load(path):
    data = open(path, "rb").read()
    assert data[:8] == b"V32-MEMC", "not a memory card file"
    return list(struct.unpack("<%di" % ((len(data) - 8) // 4), data[8:]))


def store(path, words):
    with open(path, "wb") as f:
        f.write(b"V32-MEMC" + struct.pack("<%di" % len(words), *words))


def text(words):
    return "".join(chr(c) if 32 <= c < 127 else "." for c in words)


def dump(path):
    w = load(path)
    print("signature :", text(w[:SIGNATURE_WORDS]).rstrip("."))
    s = w[SIGNATURE_WORDS:]
    print("version   :", s[0])
    for i in range(5):
        e = s[1 + i * 4: 5 + i * 4]
        print("line %d    : score %4d  initials %s" % (i + 1, e[0], text(e[1:])))
    print("checksum  : 0x%08X" % (s[21] & 0xFFFFFFFF))
    print("the rest  :", "all zero" if not any(s[SAVE_WORDS:]) else "not zero")


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("dump", "foreign", "damage", "newer"):
        sys.exit(__doc__)
    command, path = sys.argv[1:]
    if command == "dump":
        dump(path)
    elif command == "foreign":
        w = [0] * 262144
        for i, c in enumerate("SOMEONE ELSES GAME"):
            w[i] = ord(c)
        w[20:24] = [1, 4200, 77, 88]                      # some save of that game
        store(path, w)
    else:
        w = load(path)
        if command == "damage":
            w[SIGNATURE_WORDS + 1] += 1                   # the first score is one higher: the checksum no longer agrees
        else:
            w[SIGNATURE_WORDS] = 2
        store(path, w)


main()

#!/usr/bin/env python3
"""Looks inside a memory card file written by slots.c (save.h), and makes the awkward cards the game must cope with.

   cardtool.py dump FILE            what is on the card: the signature, the header, and each slot, with its checksum checked
   cardtool.py new FILE             a new, empty card (all zero)
   cardtool.py v1 FILE SLOT         writes slot SLOT (0 to 2) as the first release of the game did: a version 1 save
   cardtool.py damage FILE SLOT     changes one word of the slot's payload and leaves the checksum alone
   cardtool.py newer FILE SLOT      sets the slot's version to 3, as a future release would
   cardtool.py foreign FILE         writes another game's signature and some data
   cardtool.py layout FILE          this game's signature, but a header that says a different slot size

A card file is the 8 bytes V32-MEMC and then 262,144 little-endian 32-bit words (1,048,584 bytes). Everything
the game counts in words is multiplied by 4 here: this is the one place where bytes appear.
Stdlib only. The layout is the one in the header comment of save.h."""
import struct
import sys

MAGIC = b"V32-MEMC"
CARD_WORDS = 262144
SIGNATURE = "V32CC SAVES CH13"
SIGNATURE_WORDS = 20
CARD_LAYOUT, SLOT_COUNT, SLOT_WORDS = 1, 3, 64
SLOTS_START, SLOT_HEADER = 32, 3
PAYLOAD_WORDS = {1: 5, 2: 15}                     # SaveV1, SaveV2 in words


def read_card(path):
    try:
        data = open(path, "rb").read()
    except OSError as error:
        sys.exit("cannot read %s: %s" % (path, error.strerror))
    if data[:8] != MAGIC or len(data) != 8 + 4 * CARD_WORDS:
        sys.exit("%s is not a memory card file" % path)
    return list(struct.unpack("<%di" % CARD_WORDS, data[8:]))


def write_card(path, words):
    with open(path, "wb") as f:
        f.write(MAGIC + struct.pack("<%di" % CARD_WORDS, *words))


def checksum(slot):
    """The checksum of save.h: 0x5A17, then sum * 31 + word over the version, the length and the payload (32-bit wrap)."""
    total = 0x5A17
    for w in [slot[0], slot[1]] + slot[SLOT_HEADER:SLOT_HEADER + slot[1]]:
        total = (total * 31 + w) & 0xFFFFFFFF
    return total - (1 << 32) if total & 0x80000000 else total


def seal(words, n):
    """Recomputes the checksum of slot n."""
    base = SLOTS_START + n * SLOT_WORDS
    slot = words[base:base + SLOT_WORDS]
    words[base + 2] = checksum(slot)


def put_signature(words, text):
    for i in range(SIGNATURE_WORDS):
        words[i] = ord(text[i]) if i < len(text) else 0


def put_header(words, layout=CARD_LAYOUT, slots=SLOT_COUNT, size=SLOT_WORDS):
    words[20], words[21], words[22] = layout, slots, size


def text_of(values):
    return "".join(chr(v) if 32 <= v < 127 else "?" for v in values)


def dump(words):
    sig = words[:SIGNATURE_WORDS]
    print("signature : %s" % (text_of([w for w in sig if w]) or "(empty)"))
    print("header    : layout %d, %d slots of %d words" % (words[20], words[21], words[22]))
    for n in range(SLOT_COUNT):
        base = SLOTS_START + n * SLOT_WORDS
        slot = words[base:base + SLOT_WORDS]
        if not any(slot):
            print("slot %d    : empty" % (n + 1))
            continue
        version, length = slot[0], slot[1]
        if version > 2:
            print("slot %d    : version %d: newer than this game knows (it is left alone)" % (n + 1, version))
            continue
        if version < 1 or length != PAYLOAD_WORDS.get(version, -1):
            print("slot %d    : version %d, length %d: not understood" % (n + 1, version, length))
            continue
        good = "checksum ok" if slot[2] == checksum(slot) else "CHECKSUM WRONG (stored 0x%08X, computed 0x%08X)" % (
            slot[2] & 0xFFFFFFFF, checksum(slot) & 0xFFFFFFFF)
        p = slot[SLOT_HEADER:SLOT_HEADER + length]
        line = "name %s level %d coins %d" % (text_of(p[0:3]), p[3], p[4])
        if version >= 2:
            line += " stars %s seconds %d volume %d" % (p[5:13], p[13], p[14])
        print("slot %d    : version %d, %s: %s" % (n + 1, version, good, line))
    used = max([i for i, w in enumerate(words) if w] + [0]) + 1
    print("last word that is not zero: %d (of %d)" % (used - 1, CARD_WORDS))


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    cmd, path = argv[1], argv[2]
    slot = int(argv[3]) if len(argv) > 3 else 0
    if cmd == "new":
        write_card(path, [0] * CARD_WORDS)
        return
    words = read_card(path)
    base = SLOTS_START + slot * SLOT_WORDS
    if cmd == "dump":
        dump(words)
        return
    if cmd == "v1":
        if not words[0]:
            put_signature(words, SIGNATURE)
            put_header(words)
        words[base:base + SLOT_WORDS] = [0] * SLOT_WORDS
        words[base:base + 3 + 5] = [1, 5, 0, ord("O"), ord("L"), ord("D"), 3, 40]
        seal(words, slot)
    elif cmd == "damage":
        words[base + SLOT_HEADER + 4] += 1000
    elif cmd == "newer":
        words[base] = 3
    elif cmd == "foreign":
        put_signature(words, "SOME OTHER GAME")
        words[20:24] = [7, 8, 9, 10]
    elif cmd == "layout":
        put_signature(words, SIGNATURE)
        put_header(words, size=128)
    else:
        sys.exit(__doc__)
    write_card(path, words)


if __name__ == "__main__":
    main(sys.argv)

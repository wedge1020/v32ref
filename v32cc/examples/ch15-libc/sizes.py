#!/usr/bin/env python3
"""Compiles every program of cost/ with v32cc and prints what each one costs, as the compiler and the generated
assembly say it. Needs no assembler and does not run anything.

   python3 sizes.py [path/to/v32cc]

For each program it prints
   rom    an ESTIMATE of the cartridge program in words: every instruction is one word, plus one more when it has
          an immediate, a label or an address; every data directive is one word per value, a string one per
          character and a 0 (the rules of the assembly reference, "Instruction size and operand forms")
   ram    the highest word of RAM the globals reach (from v32cc --print-kept): the library's and the program's
          variables, not the stack and not the heap
   funcs  how many functions the link kept
The estimate is not what v32as writes (it was within about 1% on a game of 7,300 words) but it is the same
counting for every row, which is what a comparison needs. Programs that need the library are built with --hosted."""
import glob
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REG = re.compile(r"^(R\d+|SP|BP|IR|CR|SR|DR)$", re.I)


def is_immediate(operand):
    operand = operand.strip()
    if REG.match(operand):
        return False
    inner = re.match(r"^\[(.*)\]$", operand)
    return not (inner and REG.match(inner.group(1).strip()))


def estimate(asm):
    words = 0
    for raw in open(asm):
        line = raw.split(";")[0].strip()
        if not line or line.endswith(":") or line.startswith("%"):
            continue
        mnemonic, _, args = line.partition(" ")
        mnemonic = mnemonic.lower()
        if mnemonic in ("integer", "float", "pointer"):
            words += len([a for a in args.split(",") if a.strip()])
        elif mnemonic == "string":
            text = re.sub(r"\\(x[0-9a-fA-F]{2}|.)", "X", args.strip()[1:-1])
            words += len(text) + 1
        elif mnemonic == "datafile":
            words += (os.path.getsize(os.path.join(os.path.dirname(asm), args.strip().strip('"'))) + 3) // 4
        else:
            operands = [a for a in re.split(r",(?![^\[]*\])", args) if a.strip()]
            words += 1 + (1 if any(is_immediate(o) for o in operands) else 0)
    return words


def main():
    v32cc = sys.argv[1] if len(sys.argv) > 1 else "v32cc"
    print("%-14s %8s %8s %6s" % ("program", "rom", "ram", "funcs"))
    with tempfile.TemporaryDirectory() as tmp:
        for source in sorted(glob.glob(os.path.join(HERE, "cost", "*.c"))):
            name = os.path.basename(source)[:-2]
            asm = os.path.join(tmp, name + ".asm")
            hosted = [] if name in ("stock", "arena", "memcard_raw") else ["--hosted"]
            kept = subprocess.run([v32cc] + hosted + [source, "-o", asm, "--print-kept"],
                                  capture_output=True, text=True)
            if kept.returncode != 0:
                print("%-14s failed: %s" % (name, kept.stderr.strip().splitlines()[-1]))
                continue
            lines = (kept.stdout + kept.stderr).splitlines()
            ram = max([int(l.split(",")[2]) + int(l.split(",")[3]) for l in lines if l.startswith("V,")] + [0])
            funcs = len([l for l in lines if l.startswith("F,")])
            print("%-14s %8d %8d %6d" % (name, estimate(asm), ram, funcs))


if __name__ == "__main__":
    main()

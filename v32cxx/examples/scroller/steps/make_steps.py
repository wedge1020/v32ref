#!/usr/bin/env python3
"""Writes the program as it stands after each step of chapter 15.  Python 3 standard library only.

    python3 make_steps.py

The annotated sources in steps/src/ are the master.  A line `//@ N` opens a block that exists from
step N on (`//@ N-M`: only in steps N to M); `//@ end` closes it; blocks nest.  A file whose
first line is `//@file N` exists from step N on.  The output is steps/step1 ... steps/step4 and
the finished game, step 5, which is the folder above (scroller/): no marker is left in it.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
FINAL = 5

def render(text, step):
    out, stack = [], []                       # stack of "is this block included"
    for line in text.split("\n"):
        m = re.match(r"\s*//@\s*(\d+)(?:-(\d+))?\s*$", line)
        if m:
            lo = int(m.group(1)); hi = int(m.group(2) or 99)
            stack.append(lo <= step <= hi)
            continue
        if re.match(r"\s*//@\s*end\s*$", line):
            stack.pop()
            continue
        if all(stack):
            out.append(line)
    return "\n".join(out)

def main():
    for name in sorted(os.listdir(SRC)):
        text = open(os.path.join(SRC, name)).read()
        m = re.match(r"//@file (\d+)\n", text)
        first = int(m.group(1))
        text = text[m.end():]
        for step in range(first, FINAL + 1):
            if step == FINAL:
                folder, assets, lib = os.path.join(HERE, ".."), "assets", "../lib"
            else:
                folder, assets, lib = os.path.join(HERE, "step%d" % step), "../../assets", "../../../lib"
            os.makedirs(folder, exist_ok=True)
            body = render(text, step).replace("@ASSETS@", assets).replace("@LIB@", lib)
            body = re.sub(r"\n{3,}", "\n\n", body)
            with open(os.path.join(folder, name), "w") as f:
                f.write(body)

main()

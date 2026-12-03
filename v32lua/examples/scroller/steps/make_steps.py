#!/usr/bin/env python3
"""Writes the program as it stands after each step of chapter 12.  Python 3 standard library only.

    python3 make_steps.py

steps/src/scroller.lua is the annotated master.  Two kinds of marker, both ordinary Lua comments:

    --@ N            a line holding only this opens a block that exists from step N on
    --@ N-M          ... only in steps N to M
    --@ end          closes the innermost block (blocks nest)
    code   --@N      a marker at the end of a line: this one line exists from step N on
    code   --@N-M    ... only in steps N to M

Unmarked lines are in every step.  The text @ASSETS@ becomes the path of the assets folder and
@STEP@ the step number.  The cartridge hints are written `---#title` in the master, so that the
Makefile of the repository (which builds every .lua file with a line starting `--#title`) does not
take the master for a program; the generator turns `---#` into `--#`.  The output is steps/step1/scroller.lua ... steps/step8/scroller.lua and
the finished game, step 9, which is ../scroller.lua: no marker is left in any of them.
"""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src", "scroller.lua")
FINAL = 9

BLOCK = re.compile(r"\s*--@\s*(\d+)(?:-(\d+))?\s*$")
END = re.compile(r"\s*--@\s*end\s*$")
TRAIL = re.compile(r"^(.*\S)\s+--@\s*(\d+)(?:-(\d+))?\s*$")

def render(text, step):
    out, stack = [], []                       # stack of "is this block included"
    for line in text.split("\n"):
        m = BLOCK.match(line)
        if m:
            lo = int(m.group(1)); hi = int(m.group(2) or 99)
            stack.append(lo <= step <= hi)
            continue
        if END.match(line):
            stack.pop()
            continue
        if not all(stack):
            continue
        m = TRAIL.match(line)
        if m:
            lo = int(m.group(2)); hi = int(m.group(3) or 99)
            if not lo <= step <= hi:
                continue
            line = m.group(1)
        out.append(line)
    assert not stack, "unclosed block"
    return "\n".join(out)

def main():
    text = open(SRC).read()
    for step in range(1, FINAL + 1):
        if step == FINAL:
            folder, assets = os.path.join(HERE, ".."), "assets"
        else:
            folder, assets = os.path.join(HERE, "step%d" % step), "../../assets"
        os.makedirs(folder, exist_ok=True)
        body = render(text, step).replace("@ASSETS@", assets).replace("@STEP@", str(step))
        body = re.sub(r"(?m)^---#", "--#", body)
        body = re.sub(r"\n{3,}", "\n\n", body)
        with open(os.path.join(folder, "scroller.lua"), "w") as f:
            f.write(body)

main()

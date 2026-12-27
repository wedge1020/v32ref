#!/usr/bin/env python3
"""Writes the finished program AND the program as it stands after each step of chapter 13.
Python 3 standard library only.

    python3 make_steps.py

steps/src/*.in are the annotated masters of the modules of the finished game (one per module,
in the order scroller.asm includes them).  Markers are ordinary assembler comments:

    ;@ N          a line holding only this opens a block that exists from step N on
    ;@ N-M        ... only in steps N to M
    ;@ end        closes the innermost block (blocks nest)
    code   ;@N    a marker at the end of a line: this one line exists from step N on
    code   ;@N-M  ... only in steps N to M

Besides, a routine or table that is introduced by a step is listed in FROM below (its first
step, found by its label): the label, and the comment block above it, belong to it.  Unmarked
text is in every step.  @ASSETS@ becomes the path of the assets folder, @LIB@ that of the shared
include files and @STEP@ the step number.

Steps 1 to 8 are one file each (steps/stepN-name.asm, the modules pasted in include order); step 9
is the finished game, in modules, written into the folder above (no marker is left in any of them).
"""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
OUT = os.path.dirname(HERE)
FINAL = 9
NAMES = {1: "regions", 2: "parallax", 3: "terrain", 4: "ship", 5: "shots", 6: "drones",
         7: "tanks", 8: "sound"}
MODULES = ["defs.inc", "game.asm", "video.asm", "screens.asm", "ship.asm", "shots.asm",
           "enemies.asm", "collide.asm", "sound.asm", "hud.asm", "data.asm"]

FROM = {
    # video.asm
    "_draw_layer": 2, "_draw_background": 2, "_draw_ground": 3, "_tile_at": 3, "_solid_at": 3,
    "_ground_top": 7, "_sees": 5, "_to_screen": 4,
    # screens.asm
    "_text_width": 6, "_draw_text": 6, "_draw_text_centered": 9, "_draw_number": 6,
    "_title_enter": 9, "_title_update": 9, "_title_draw": 9, "_end_enter": 9, "_end_update": 9,
    "_end_draw": 9, "_nothing": 9,
    # ship.asm
    "_ship_spawn": 4, "_ship_spawn_start": 4, "_ship_update": 4, "_ship_draw": 4,
    # shots.asm
    "_fire_shot": 5, "_update_shots": 5, "_draw_shots": 5,
    "_fire_eshot": 7, "_update_eshots": 7, "_draw_eshots": 7,
    "_explode": 6, "_update_blasts": 6, "_draw_blasts": 6,
    # enemies.asm
    "_spawn_waves": 6, "_launch_wave": 6, "_acquire": 6, "_spawn_drone": 6, "_spawn_tank": 7,
    "_update_drones": 6, "_update_tanks": 7, "_tank_fire": 7, "_draw_enemies": 6, "_draw_pool": 6,
    # collide.asm
    "_touches": 6, "_collide": 4, "_shots_vs_pool": 6, "_enemy_hit": 6, "_ship_box": 6,
    "_ship_vs_pool": 6, "_ship_vs_eshots": 7, "_ship_in_terrain": 4, "_ship_hit": 4,
    # game.asm
    # (game.asm is controlled by block markers only)
    # sound.asm
    "_music_start": 8, "_music_stop": 8, "_music_pause": 8, "_music_resume": 8, "_play_sfx": 8,
    # hud.asm
    "_draw_hud": 6,
    # data.asm
    "_kind_drone": 6, "_kind_tank": 7, "_states": 9, "_str_title": 9, "_str_help": 9,
    "_str_press": 9, "_str_win": 9, "_str_over": 9, "_str_score": 6,
}

BLOCK = re.compile(r"\s*;@\s*(\d+)(?:-(\d+))?\s*$")
END = re.compile(r"\s*;@\s*end\s*$")
TRAIL = re.compile(r"^(.*\S)\s+;@(\d+)(?:-(\d+))?\s*$")
LABEL = re.compile(r"^(_[A-Za-z0-9_]+):")

def chunks(lines):
    """Split lines into (first_step, lines): a label in FROM starts a chunk together with the
    comment block right above it; a chunk runs to the start of the next one."""
    starts = []
    for i, l in enumerate(lines):
        m = LABEL.match(l)
        if m and m.group(1) in FROM:
            j = i
            while j > 0 and lines[j - 1].startswith(";") and not lines[j - 1].startswith(";@"):
                j -= 1
            starts.append((j, FROM[m.group(1)]))
    # a chunk also ends where an unlisted label with a comment block begins
    ends = {}
    for i, l in enumerate(lines):
        m = LABEL.match(l)
        if m and m.group(1) not in FROM:
            j = i
            while j > 0 and lines[j - 1].startswith(";") and not lines[j - 1].startswith(";@"):
                j -= 1
            if j < i:
                ends[j] = True
    out, cur_step, buf = [], 0, []
    sidx = dict(starts)
    for i, l in enumerate(lines):
        if l.strip() == ";@chunk":
            out.append((cur_step, buf)); buf = []; cur_step = 0
            continue
        if i in sidx or i in ends:
            out.append((cur_step, buf)); buf = []
            cur_step = sidx.get(i, 0)
        buf.append(l)
    out.append((cur_step, buf))
    return out

def render(text, step):
    lines = text.split("\n")
    kept = []
    for first, buf in chunks(lines):
        if first <= step:
            kept += buf
    out, stack = [], []
    for line in kept:
        m = BLOCK.match(line)
        if m:
            lo = int(m.group(1)); hi = int(m.group(2) or 99)
            stack.append(lo <= step <= hi)
            continue
        if END.match(line):
            stack.pop(); continue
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

def tidy(s):
    return re.sub(r"\n{3,}", "\n\n", s).strip("\n") + "\n"

def main():
    src = {m: open(os.path.join(SRC, m + ".in")).read() for m in MODULES + ["scroller.asm"]}
    for step in range(1, FINAL + 1):
        final = step == FINAL
        assets, lib = ("assets", "../lib") if final else ("../assets", "../../lib")
        def fix(s):
            return s.replace("@ASSETS@", assets).replace("@LIB@", lib).replace("@STEP@", str(step))
        main_text = render(src["scroller.asm"], step)
        if final:
            for m in MODULES:
                if m.endswith(".asm"):
                    with open(os.path.join(OUT, m), "w") as f:
                        f.write(tidy(fix(render(src[m], step))))
                else:
                    with open(os.path.join(OUT, m), "w") as f:
                        f.write(tidy(fix(render(src[m], step))))
            with open(os.path.join(OUT, "scroller.asm"), "w") as f:
                f.write(tidy(fix(main_text)))
        else:
            def inline(mo):
                name = mo.group(1)
                body = tidy(fix(render(src[name], step)))
                code = [x for x in body.split("\n") if x.strip() and not x.startswith(";")]
                return body if code else ""
            body = re.sub(r'(?m)^%include "([a-z]+\.(?:asm|inc))"\s*$', inline, main_text)
            body = tidy(fix(body))
            with open(os.path.join(HERE, "step%d-%s.asm" % (step, NAMES[step])), "w") as f:
                f.write(body)

main()

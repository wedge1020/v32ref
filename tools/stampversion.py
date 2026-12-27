#!/usr/bin/env python3
"""stampversion.py: report or update the tool versions that the documents describe.

    python3 -I tools/stampversion.py                      report TOOLVERSIONS against the documents
    python3 -I tools/stampversion.py v32lua=20261130-release [v32as=...] [devtools=v26.11.05]
    python3 -I tools/stampversion.py --dry-run v32lua=...  list what would change, write nothing

A tool version is YYYYMMDD-status (status = letters/digits starting with a letter: dev, release,
rc1); the official DevTools version is vYY.MM.DD. TOOLVERSIONS (one `tool version` per line, # for
comments) records what the documents describe and is updated by a stamp.

Only a version tied to the tool's name is replaced: the name, then at most a few characters of
filler (spaces, one line break, * ` ( ) : , | > -, and the words version/release/is/was/tag/build),
then the version.  `v32lua 20261128-dev`, v32lua `20261128-dev`, **v32lua `20261128-dev`**,
v32lua version 20261128-dev, v32lua (20261128-dev), v32lua-20261128-dev-linux.zip, `--version`
output lines and table rows ("| v32lua | 20261128-dev |") all match; a version of another tool, a
bare date, "before 20261128-dev" or "20261124-dev and later" (a threshold) do not, and neither
does a version that history words lead up to ("since v32sim `20261203-dev`", "Before v32cc
20261203-dev", "needs v32cc ...", "new in v32lua ...", "from v32cc ...", also before a list of tools:
"before v32as, v32cc and v32lua 20261204-dev").  For DevTools
("DevTools", "Dev Tools", "devtools-") only the version recorded in TOOLVERSIONS is replaced, so
"Dev Tools v26.04.24 was the newest" (history) stays.  Files: every *.md, plus the comment lines
of example sources (.asm .inc .lua .c .h .cpp .hpp .py .sh .bas .bi .cs); obj/ bin/ .git/ tools/ and the generated
Make.sh/Make.bat are skipped.  After a stamp, remaining occurrences of the replaced version that
were not tied to the name are listed so that you can check them by hand.  Exit 1 on a malformed
version or an unknown tool, 2 on a file error.
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TV = os.path.join(ROOT, 'TOOLVERSIONS')
TOOLS = ['v32as', 'V32BASIC', 'v32cc', 'v32cxx', 'v32csharp', 'v32lua', 'v32opt', 'v32sim', 'v32io', 'MEDIAtoVIRCON', 'devtools']
SKIP_DIRS = {'.git', 'obj', 'bin', '__pycache__', 'node_modules', 'tools'}
SKIP_FILES = {'Make.sh', 'Make.bat'}
SRC_EXT = {'.asm', '.inc', '.lua', '.c', '.h', '.cpp', '.hpp', '.py', '.sh', '.bas', '.bi', '.cs'}
COMMENT = re.compile(r"^\s*(;|#|//|/\*|\*|'|REM\b)")

TOOL_VER = r'\d{8}-[A-Za-z][A-Za-z0-9]*'
DEV_VER = r'v\d{1,2}\.\d{1,2}\.\d{1,2}'
FILLER = (r'(?:[\s*`():,>|\-]|\b(?:version|release|is|was|tag|build)\b'
          # the same filler words in the Spanish (.es.md) and French (.fr.md) translations
          r'|\b(?:versión|es|era|la|el|etiqueta|oficiales|oficial|est|était|étiquette|officielle|officiel|officielles|officiels)\b){0,40}')
THRESHOLD = (r'(?![`*]*\s+(?:(?:and|or)\s+(?:later|newer|above|higher)'
             r'|[yo]\s+(?:las\s+)?(?:versiones\s+)?(?:posterior(?:es)?|superior(?:es)?|más\s+recientes?|siguientes)|(?:ou|et)\s+(?:les\s+)?(?:versions?\s+)?(?:plus\s+récente?s?|ultérieure?s?|suivante?s?|supérieure?s?)))')
# a version named as a point in history ("since v32sim `X`", "Before v32cc X", "This needs v32cc X",
# "new in v32lua X", "from v32cc X") is not the version the documents describe: it stays
HISTORY = re.compile(r'(?i)\b(?:since|before|until|till|up\s+to|prior\s+to|as\s+of|needs?|requires?|new\s+in|from|older\s+than'
                     # the same history words in the Spanish (.es.md) and French (.fr.md) translations
                     r'|desde|antes\s+de(?:\s+(?:la|el))?|hasta|a\s+partir\s+de(?:\s+(?:la|el))?|necesita(?:n|s)?|requiere(?:n|s)?'
                     r'|nuev[oa]s?\s+en|novedad(?:es)?\s+de|anteriores?\s+a'
                     r'|depuis|avant|jusqu\'à|à\s+partir\s+de|nécessite(?:nt)?|exige(?:nt)?|requiert|demande(?:nt)?|il\s+faut|nouvelles?\s+dans|nouveau(?:té)?s?\s+(?:dans|de)'
                     r'|apparu(?:e|s)?\s+dans|antérieure?s?\s+à)'
                     r'(?:[\s*`(]+v32(?:as|basic|cc|cxx|c\+\+|cs|lua|opt|sim|io)(?![A-Za-z0-9_])[\s*`),]*(?:\b(?:and|y|et)\b)?)*'
                     r'[\s*`(]*$')


def valid(tool, v):
    if tool == 'devtools':
        return re.fullmatch(r'v\d{2}\.(0[1-9]|1[0-2])\.(0[1-9]|[12]\d|3[01])', v) is not None
    m = re.fullmatch(r'(\d{4})(\d{2})(\d{2})-[A-Za-z][A-Za-z0-9]*', v)
    return bool(m) and 1 <= int(m.group(2)) <= 12 and 1 <= int(m.group(3)) <= 31


def pattern(tool):
    if tool == 'devtools':
        name = r'(?<![\w.])(?:dev ?tools|devtools)(?![A-Za-z0-9_])'
        ver = DEV_VER
    else:
        name = r'(?<![\w.\-/])' + re.escape(tool) + r'(?![A-Za-z0-9_])'
        ver = TOOL_VER
    return re.compile(name + '(?P<sep>' + FILLER + ')(?P<ver>' + ver + r')(?![A-Za-z0-9])' + THRESHOLD,
                      re.I if tool in ('devtools', 'V32BASIC') else 0)


PATTERNS = {t: pattern(t) for t in TOOLS}


def read_tv():
    vers, lines = {}, []
    if os.path.exists(TV):
        with open(TV, encoding='utf-8', newline='') as f:
            lines = f.read().splitlines()
    for ln in lines:
        s = ln.split('#', 1)[0].split()
        if len(s) == 2:
            vers[s[0]] = s[1]
    return vers, lines


def write_tv(lines, updates):
    done, out = set(), []
    for ln in lines:
        s = ln.split('#', 1)[0].split()
        if len(s) == 2 and s[0] in updates:
            ln = '%s %s' % (s[0], updates[s[0]])
            done.add(s[0])
        out.append(ln)
    out += ['%s %s' % (t, v) for t, v in updates.items() if t not in done]
    with open(TV, 'w', encoding='utf-8', newline='') as f:
        f.write('\n'.join(out) + '\n')


def files():
    for d, dirs, names in os.walk(ROOT):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS)
        for n in sorted(names):
            if n in SKIP_FILES:
                continue
            ext = os.path.splitext(n)[1].lower()
            if ext == '.md' or ext in SRC_EXT:
                yield os.path.join(d, n), ext == '.md'


def read(path):
    with open(path, encoding='utf-8', newline='') as f:
        return f.read()


def ok_sep(sep):
    return sep.count('\n') <= 1          # never across a blank line


def scan(text, is_md, tool, repl=None, only=None):
    """Return (new_text, [old versions replaced or seen]) for one tool."""
    pat, seen = PATTERNS[tool], []

    def sub(m):
        old = m.group('ver')
        if not ok_sep(m.group('sep')):
            return m.group(0)
        if HISTORY.search(m.string, max(0, m.start() - 100), m.start()):
            return m.group(0)
        if only is not None and old != only:
            return m.group(0)
        seen.append(old)
        if repl is None:
            return m.group(0)
        return m.group(0)[:m.start('ver') - m.start()] + repl
    if is_md:
        return pat.sub(sub, text), seen
    out = []
    for ln in text.splitlines(True):
        out.append(pat.sub(sub, ln) if COMMENT.match(ln) else ln)
    return ''.join(out), seen


def parse(args):
    dry, ups = False, {}
    for a in args:
        if a == '--dry-run':
            dry = True
            continue
        if '=' not in a:
            sys.exit('stampversion: unexpected argument %r (use tool=version or --dry-run)' % a)
        t, v = a.split('=', 1)
        if t not in TOOLS:
            sys.exit('stampversion: unknown tool %r (known: %s)' % (t, ' '.join(TOOLS)))
        if not valid(t, v):
            want = 'vYY.MM.DD' if t == 'devtools' else 'YYYYMMDD-status (status: letters/digits, starting with a letter)'
            sys.exit('stampversion: %r is not a valid %s version; expected %s' % (v, t, want))
        ups[t] = v
    return dry, ups


def report():
    rec, _ = read_tv()
    found = {}
    for path, md in files():
        for t in TOOLS:
            for v in scan(read(path), md, t, only=None)[1]:
                found.setdefault(t, {}).setdefault(v, 0)
                found[t][v] += 1
    print('tool versions the documents describe (TOOLVERSIONS):')
    for t in TOOLS:
        r = rec.get(t)
        seen = found.get(t, {})
        if r is None and not seen:
            print('  %-8s -' % t)
            continue
        line = '  %-8s %s' % (t, r or '(not recorded)')
        if r and not seen:
            line += '   (no tied mention in the documents)'
        elif seen:
            line += '   in the documents: ' + ', '.join('%s x%d' % (v, n) for v, n in sorted(seen.items()))
            if r and set(seen) - {r}:
                line += '   <- differs from TOOLVERSIONS (historical, or run make version %s=...)' % t
        print(line)
    return 0


def stamp(dry, ups):
    rec, tvlines = read_tv()
    total, changed, stale = 0, 0, {}
    for path, md in files():
        text = read(path)
        new, n = text, 0
        for t, v in ups.items():
            only = rec.get(t) if t == 'devtools' else None
            new, seen = scan(new, md, t, repl=v, only=only)
            n += sum(1 for s in seen if s != v)
        if n:
            rel = os.path.relpath(path, ROOT)
            print('%s%s: %d' % ('would change ' if dry else 'changed ', rel, n))
            total += n
            changed += 1
            if not dry:
                with open(path, 'w', encoding='utf-8', newline='') as f:
                    f.write(new)
    # report occurrences of the old recorded version that were not tied to the name
    for path, md in files():
        text = read(path)
        if not md:
            text = ''.join(l if COMMENT.match(l) else '\n' for l in text.splitlines(True))
        text = re.sub(r'^\*\*v32ref version:\*\*.*$', '', text, flags=re.M)
        for t, v in ups.items():
            old = rec.get(t)
            if not old or old == v:
                continue
            tied = set()
            for m in PATTERNS[t].finditer(text):
                if m.group('ver') == old and ok_sep(m.group('sep')):
                    tied.add(m.start('ver'))
            for m in re.finditer(r'(?<![A-Za-z0-9])' + re.escape(old) + r'(?![A-Za-z0-9])', text):
                if m.start() not in tied and not dry:
                    stale.setdefault(t, []).append('%s:%d' % (os.path.relpath(path, ROOT), text.count('\n', 0, m.start()) + 1))
    print('%s%d replacement(s) in %d file(s)' % ('would make ' if dry else '', total, changed))
    for t, locs in stale.items():
        print('left alone (%s %s not tied to the name; check by hand): %s' % (t, rec[t], ' '.join(locs)))
    if not dry:
        write_tv(tvlines, {t: v for t, v in ups.items() if rec.get(t) != v})
    return 0


def main(argv):
    dry, ups = parse(argv)
    try:
        return stamp(dry, ups) if ups else report()
    except OSError as e:
        print('stampversion: %s' % e, file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

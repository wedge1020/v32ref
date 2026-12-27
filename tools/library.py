#!/usr/bin/env python3
"""library.py: write library.json, the list of what is in this repository, for programs that show it.

    python3 -I tools/library.py               write library.json                     (make library)
    python3 -I tools/library.py --check       say if it is not up to date, status 1  (make check)
    python3 -I tools/library.py --zip FILE    everything library.json names, in one .zip  (make library-zip)

v32emu's IDE reads it: the tutorials open beside the editor, and an example opens as a project, with the files it needs and
nothing else. The IDE takes library.json, the pages, pictures and sources one by one from a web server (a clone of this repository in a
folder that a server hands out, or GitHub), or all together from the .zip.

    format      1
    name, version, home     home: where the pages can be read on the web, with a / at the end
    languages   ["en", "es", "fr"]: PAGE.md, PAGE.es.md, PAGE.fr.md
    shelves     [{ "dir", "kind": c cpp cs bas lua asm or "", "title": { "en": ... }, "pages": [{ "file", "title": { ... } }] }]
    projects    { "v32cc/examples/hello/hello.c": { "name", "root", "main", "files": [below root], "options": { ... }, "fails": true } }
                the key is the file a page links to; main is the key below root; options are the IDE's (docs/IDE.md in v32emu); fails: it is meant not to build
    words       { "": { "MOV": "asmref.md#mov" }, "v32lua": { ... } }: where a word is explained, by shelf ("": for all)
"""
import json, os, re, struct, sys, zipfile, zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = ['en', 'es', 'fr']
SHELVES = [('', '', ['README', 'v32emu-ide', 'asmref', 'starfall']), ('v32cc', 'c', None), ('v32as', 'asm', None), ('v32lua', 'lua', None), ('V32BASIC', 'bas', None),
           ('v32cxx', 'cpp', None), ('v32csharp', 'cs', None), ('v32sim', 'asm', None), ('v32opt', 'asm', None)]
KIND = {'.c': 'c', '.cpp': 'cpp', '.asm': 'asm', '.lua': 'lua', '.bas': 'bas', '.cs': 'cs', '.p8': 'lua', '.tic': 'lua'}
SKIP = {'.git', 'obj', 'bin', 'out', '__pycache__', 'node_modules'}
# Programs that an editor in a browser cannot build as they are: a BIOS, objects and libraries joined by hand, assets that a Makefile makes
# (synth/), demonstrations that need options of the command line. tests/library.js in v32emu builds all the others
NOT = [r'^v32opt/', r'/mybios/', r'/minibios\.', r'/two-files/', r'/mixed/', r'/mixlib/', r'/portable/', r'^v32sim/examples/(toolbox|visits|traces)/', r'/synth/', r'^v32cc/examples/ch14-multifile/demos/',
       r'^v32cc/examples/ch04-build/demos/(hints|missing|ub|viainc)\.', r'^v32as/examples/ch06-macros/demos/errors\.', r'/ch18-advanced/c/']
TEXT = {'.c', '.h', '.cpp', '.hpp', '.asm', '.inc', '.lua', '.bas', '.bi', '.cs', '.tmx', '.tsx', '.p8', '.tone', '.regions'}
sys.path.insert(0, os.path.join(ROOT, 'tools'))


def slug(text):                                          # as in checklinks.py
    text = re.sub(r'<[^>]+>', '', text)
    text = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', text).strip().lower()
    return re.sub(r'[^\w\- ]', '', text).replace(' ', '-')


def read(path):
    with open(os.path.join(ROOT, path), encoding='utf-8', errors='replace') as f:
        return f.read()


def there(path):
    return os.path.isfile(os.path.join(ROOT, path))


def headings(path):
    fence, seen = False, {}
    for line in read(path).splitlines():
        if re.match(r'^\s*(```|~~~)', line):
            fence = not fence
        m = None if fence else re.match(r'^(#{1,6})\s+(.*?)\s*#*\s*$', line)
        if m:
            s = slug(m.group(2)); n = seen.get(s, 0); seen[s] = n + 1
            yield len(m.group(1)), m.group(2), s if not n else '%s-%d' % (s, n)


def page(base, lang):
    return base + ('.md' if lang == 'en' else '.%s.md' % lang)


def titles(base):
    t = {}
    for l in LANGS:
        if there(page(base, l)):
            t[l] = re.sub(r'[`*]', '', next((h[1] for h in headings(page(base, l)) if h[0] == 1), os.path.basename(base)))
    return t


def pages(folder):
    out = []
    for sub in ('', 'api'):
        d = os.path.join(ROOT, folder, sub)
        if os.path.isdir(d):
            names = sorted(f[:-3] for f in os.listdir(d) if f.endswith('.md') and not re.search(r'\.(es|fr)\.md$', f))
            names.sort(key=lambda n: n != 'README')
            out += ['/'.join(p for p in (folder, sub, n) if p) for n in names]
    return out


# ---- the examples ----

def tree(folder):
    for d, dirs, files in os.walk(os.path.join(ROOT, folder)):
        dirs[:] = sorted(x for x in dirs if x not in SKIP)
        for f in sorted(files):
            yield os.path.relpath(os.path.join(d, f), ROOT).replace(os.sep, '/')


def is_program(path, text):
    e = os.path.splitext(path)[1]
    if e == '.asm':
        return bool(re.search(r'^_main:', text, re.M)) and not re.search(r'(Pre|Opt)\.asm$', path)
    if e in ('.c', '.cpp'):
        return bool(re.search(r'^\s*(int|void)\s+main\s*\(', text, re.M)) and not text.startswith('//@file')
    if e == '.lua':
        return bool(re.search(r'^--#title', text, re.M))
    if e == '.cs':
        return bool(re.search(r'\bstatic\s+(void|int)\s+Main\s*\(', text))
    return e in ('.bas', '.p8', '.tic')


def parts(path):
    """C#: the .cs files beside a program that have no Main belong to it, as in the Makefile."""
    d = os.path.dirname(path)
    return [d + '/' + f for f in sorted(os.listdir(os.path.join(ROOT, d))) if f.endswith('.cs') and not is_program(f, read(d + '/' + f))]


def needs(path, top):
    """The files that PATH names between quotes and that are there, and theirs: sources, pictures, sounds, maps."""
    found, todo = {path}, [path]
    while todo:
        p = todo.pop()
        beside = [os.path.splitext(p)[0] + '.regions'] if p.endswith('.png') else []
        if os.path.splitext(p)[1] in TEXT:
            t = read(p)
            for name in re.findall(r'"([^"\n]{1,200})"', t) + re.findall(r"\$INCLUDE:\s*'([^'\n]+)'", t, re.I):
                if '.' in name:
                    beside += [os.path.normpath(os.path.join(os.path.dirname(p), name)), os.path.normpath(os.path.join(os.path.dirname(path), name)), os.path.normpath(os.path.join(os.path.dirname(path), 'inc', name))]
        for b in (b.replace(os.sep, '/') for b in beside):
            if b not in found and not b.startswith('..') and there(b) and not set(b.split('/')) & SKIP:
                found.add(b); todo.append(b)
    return found


def options(path, text):
    e, head, o = os.path.splitext(path)[1], '\n'.join(text.splitlines()[:20]), {}
    if path.startswith('v32cxx/'):
        if e == '.c':
            o['v32c'] = True
        m = re.search(r'--alloc=[a-z]+', '\n'.join(text.splitlines()[:3]))
        if m:
            o['cxx'] = m.group(0)
    elif e == '.cs':
        m = [w for l in text.splitlines()[:8] if 'v32csharp ' in l for w in re.findall(r'--(?:alloc|heap-words|gc-threshold)=\w+|--exceptions|--null-checks|--no-bounds-check', l)]
        if m:
            o['cs'] = ' '.join(m)
    elif e == '.c' and ('--hosted' in head or re.search(r'^#include <(stdio|stdlib)\.h>', text, re.M) or re.search(r'-- hosted|a hosted program|smallest hosted', '\n'.join(text.splitlines()[:3]), re.I)):
        o['hosted'] = True
    return o


def projects():
    out, names = {}, {}
    for shelf, _, _ in SHELVES[1:]:
        everything = [p for p in tree(shelf + '/examples') if not any(re.search(n, p) for n in NOT)]
        for p in everything:
            if os.path.splitext(p)[1] not in KIND:
                continue
            t = read(p)
            if not is_program(p, t):
                continue
            here = os.path.dirname(p) + '/'
            if p.endswith('.asm') and any(q != p and os.path.dirname(q) == os.path.dirname(p) and '%include "' + os.path.basename(p) + '"' in read(q) for q in everything if q.endswith('.asm')):
                continue                                  # a part of the program beside it
            files = needs(p, shelf)
            if p.endswith('.cs'):
                files = files.union(*(needs(q, shelf) for q in parts(p)))
            above = os.path.dirname(os.path.dirname(p))
            if os.path.basename(os.path.dirname(p)) == 'src' and there(above + '/Makefile'):      # several sources: all of src/ and lib/, and the Makefile, from which the IDE takes the -I
                files |= {above + '/Makefile'}
                for q in everything:
                    if q.startswith((above + '/src/', above + '/lib/')) and os.path.splitext(q)[1] in TEXT:
                        files |= needs(q, shelf)
            root = os.path.commonpath([os.path.dirname(f) for f in files])
            name = os.path.splitext(os.path.basename(p))[0]
            if name == 'main':
                name = os.path.basename(root)
            elif name in ('game', 'step', 'tune') or re.match(r'step\d', name):
                name = os.path.basename(os.path.dirname(p.replace('/steps/', '/'))) + '-' + name
            out[p] = {'name': name, 'root': root, 'main': os.path.relpath(p, root).replace(os.sep, '/'), 'files': sorted(os.path.relpath(f, root).replace(os.sep, '/') for f in files)}
            o = options(p, t)
            if o:
                out[p]['options'] = o
            if 'v32ref: expect-fail' in t.split('\n', 1)[0]:
                out[p]['fails'] = True
    return out


def words():
    out = {'': {}}
    for level, text, at in headings('asmref.md'):
        if re.fullmatch(r'[A-Z][A-Z0-9]+', text):
            out[''].setdefault(text, 'asmref.md#' + at)
        for w in re.findall(r'\b((?:TIM|RNG|GPU|SPU|INP|CAR|MEM)_\w+)', text):
            out[''].setdefault(w, 'asmref.md#' + at)
    at = ''                                              # the ports: a table row that begins with one belongs to the heading above
    ids = iter([h[2] for h in headings('asmref.md')])
    fence = False
    for line in read('asmref.md').splitlines():
        if re.match(r'^\s*(```|~~~)', line):
            fence = not fence
        elif not fence and re.match(r'^#{1,6}\s', line):
            at = next(ids)
        elif not fence:
            for w in re.findall(r'^\|(?:[^|]*\|){0,2}\s*`((?:TIM|RNG|GPU|SPU|INP|CAR|MEM)_\w+)`', line):
                out[''].setdefault(w, 'asmref.md#' + at)
    for shelf, _, _ in SHELVES[1:]:
        mine = {}
        for base in pages(shelf):
            for level, text, at in headings(base + '.md'):
                if level == 1:
                    continue
                for code in re.findall(r'`([^`]+)`', text) or ([text] if re.fullmatch(r'[a-z_]\w*[_.(]\S*', text) else []):
                    w = re.match(r'(?:--#|[#%])?[A-Za-z_][\w.$]*', code)
                    if w and len(w.group(0)) > 2:
                        mine.setdefault(w.group(0), '%s.md#%s' % (base, at))
        out[shelf] = mine
    return out


def library():
    shelves = []
    for folder, kind, only in SHELVES:
        l = [b for b in only if there(b + '.md')] if only else pages(folder)
        shelves.append({'dir': folder, 'kind': kind, 'title': titles(l[0]), 'pages': [{'file': b + '.md', 'title': titles(b)} for b in l]})
    return {'format': 1, 'name': 'v32ref', 'version': read('VERSION').strip(), 'home': 'https://github.com/wedge1020/v32ref/blob/main/', 'languages': LANGS,
            'shelves': shelves, 'projects': projects(), 'words': words()}


def as_text(lib):                                        # a line for each page and project, so that git shows what changed
    line = lambda x: json.dumps(x, ensure_ascii=False, separators=(',', ':'))
    s = '{\n' + ''.join('%s: %s,\n' % (line(k), line(lib[k])) for k in ('format', 'name', 'version', 'home', 'languages')) + '"shelves": [\n'
    s += ',\n'.join('{"dir":%s,"kind":%s,"title":%s,"pages":[\n%s]}' % (line(x['dir']), line(x['kind']), line(x['title']), ',\n'.join(map(line, x['pages']))) for x in lib['shelves'])
    s += '],\n"projects": {\n' + ',\n'.join('%s: %s' % (line(k), line(v)) for k, v in lib['projects'].items())
    return s + '},\n"words": {\n' + ',\n'.join('%s: %s' % (line(k), line(v)) for k, v in lib['words'].items()) + '}\n}\n'


def smaller(png):                                        # the same picture, its data compressed well: v32sim writes screenshots without compression
    at, data, before, after = 8, b'', png[:8], b''
    while at + 8 <= len(png):
        n, kind = struct.unpack('>I4s', png[at:at + 8]); chunk = png[at:at + 12 + n]; at += 12 + n
        if kind == b'IDAT':
            data += chunk[8:-4]
        elif data:
            after += chunk
        else:
            before += chunk
    try:
        d = b'IDAT' + zlib.compress(zlib.decompress(data), 9)
    except zlib.error:
        return png
    new = before + struct.pack('>I', len(d) - 4) + d + struct.pack('>I', zlib.crc32(d)) + after
    return new if len(new) < len(png) else png


def zipped(out, lib):
    files = set()
    for s in lib['shelves']:
        for p in s['pages']:
            files |= {q for q in (page(p['file'][:-3], l) for l in LANGS) if there(q)}
    for shelf, _, _ in SHELVES[1:]:                       # and the pages, sources and pictures those link to
        files |= {p for p in tree(shelf) if p.endswith('.md')}
    for f in list(files):
        t = re.sub(r'^(```|~~~).*?^\1', '', read(f), flags=re.M | re.S)
        for m in re.findall(r'\]\(([^)\s#]+)', t):
            q = os.path.normpath(os.path.join(os.path.dirname(f), m)).replace(os.sep, '/')
            if not re.match(r'\w+:', m) and there(q):
                files.add(q)
    for p in lib['projects'].values():
        files |= {(p['root'] + '/' + f).lstrip('/') for f in p['files']}
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        def put(name, data):
            i = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)); i.compress_type = zipfile.ZIP_DEFLATED; i.external_attr = 0o644 << 16
            z.writestr(i, data)
        put('library.json', as_text(lib))
        for f in sorted(files):
            with open(os.path.join(ROOT, f), 'rb') as h:
                put(f, smaller(h.read()) if f.endswith('.png') else h.read())
    print('%s: %d files, %d KB' % (out, len(files) + 1, os.path.getsize(out) // 1024))


if __name__ == '__main__':
    args, target = sys.argv[1:], os.path.join(ROOT, 'library.json')
    lib = library()
    new = as_text(lib); json.loads(new)
    if args[:1] == ['--check']:
        old = read('library.json') if there('library.json') else ''
        if old != new:
            print('library.json is not up to date: make library'); sys.exit(1)
        print('library.json: %d pages, %d example projects' % (sum(len(s['pages']) for s in lib['shelves']), len(lib['projects'])))
    elif args[:1] == ['--zip'] and len(args) == 2:
        zipped(args[1], lib)
    elif not args:
        with open(target, 'w', encoding='utf-8', newline='\n') as f:
            f.write(new)
        print('library.json: %d KB, %d pages, %d example projects' % (len(new.encode()) // 1024, sum(len(s['pages']) for s in lib['shelves']), len(lib['projects'])))
    else:
        sys.exit(__doc__)

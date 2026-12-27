#!/usr/bin/env python3
"""site.py: the pages of v32ref on the web: for each series one with v32emu's IDE, the series beside the editor, and its first program to run.

    python3 -I tools/site.py FOLDER [--ide URL]        (make site)

FOLDER gets index.html, a folder for each series (v32cc/index.html...), all/ with every language, and library/, the tutorials and examples.
URL: where ide.js and embed.js of v32emu are, seen from FOLDER (default ../v32emu/). On GitHub Pages that is right as it is: this repository's
pages are at NAME.github.io/v32ref/ and v32emu's at NAME.github.io/v32emu/ (.github/workflows/pages.yml). To try it here, put v32emu's web build
beside FOLDER as v32emu/, and run `python3 -m http.server` in the folder that holds both.
"""
import html, os, shutil, sys, tempfile, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import library

GITHUB = 'https://github.com/wedge1020/'
# folder, name, one line about it, data-languages, the page to read, the program to begin with, more attributes
PAGES = [
    ('v32cc', 'C', 'v32cc, a C compiler', 'c', 'v32cc/README.md', 'v32cc/examples/hello/hello.c', ''),
    ('v32cxx', 'C++', 'v32c++, a C++ transpiler', 'cpp,c', 'v32cxx/README.md', 'v32cxx/examples/hello/hello_class.cpp', ''),
    ('v32as', 'Assembly', 'v32as, an assembler', 'asm', 'v32as/README.md', 'v32as/examples/hello/hello.asm', ''),
    ('v32lua', 'Lua', 'v32lua, a Lua compiler, also for PICO-8 and TIC-80 carts', 'lua', 'v32lua/README.md', 'v32lua/examples/hello/hello.lua', ''),
    ('V32BASIC', 'BASIC', 'V32BASIC, BASIC the QBasic way', 'bas', 'V32BASIC/README.md', 'V32BASIC/examples/hello/hello.bas', ''),
    ('v32csharp', 'C#', 'v32csharp, C# without a virtual machine', 'cs', 'v32csharp/README.md', 'v32csharp/examples/hello/hello.cs', ''),
    ('v32sim', 'Debugging', 'the debugger of v32sim, for programs in every language', 'asm,c,cpp,cs,lua,bas', 'v32sim/README.md', 'v32sim/examples/bounce/bounce.asm', ''),
    ('v32opt', 'Optimizing', 'v32opt, an optimizer: turned on here, with Options to compare', 'c,cpp,cs,lua,bas,asm', 'v32opt/README.md', 'v32cc/examples/pong/pong.c', ' data-defaults=\'{"optimize":"-O2"}\''),
    ('all', 'Everything', 'every language and all the series', '', 'README.md', 'v32cc/examples/hello/hello.c', ''),
]
HEAD = '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n<title>%s</title>\n'
IDE = HEAD + '''<style>body { margin: 0; background: #12181f; }</style>
</head>
<body>
<div data-v32ide%s data-library="../library/" data-read="%s" data-open="%s"%s><p style="margin:0;padding:35vh 16px 0;text-align:center;color:#8b98a5;font:15px/1.5 system-ui,sans-serif">Loading the IDE…</p></div>
<script src="%side.js"></script>
</body>
</html>
'''
INDEX = HEAD + '''<style>
:root { color-scheme: dark; }
body { margin: 0; background: #12181f; color: #d6dee6; font: 16px/1.55 system-ui, sans-serif; }
main { max-width: 60rem; margin: 0 auto; padding: 3.5rem 1.25rem 4rem; }
h1 { font-size: 1.9rem; line-height: 1.2; margin: 0 0 .75rem; }
p { max-width: 42rem; margin: 0 0 1rem; } a { color: #7cc0ff; }
ul { list-style: none; margin: 2rem 0; padding: 0; display: grid; gap: .75rem; grid-template-columns: repeat(auto-fill, minmax(min(100%%, 17rem), 1fr)); }
li a { display: block; height: 100%%; box-sizing: border-box; padding: 1rem 1.1rem; background: #18212a; border: 1px solid #2c3844; border-radius: 8px; color: inherit; text-decoration: none; }
li a:hover { border-color: #8b98a5; } li a:focus-visible { outline: 2px solid #ffd060; outline-offset: 2px; }
li b { display: block; font-size: 1.15rem; color: #ffd060; } li span { color: #a9b6c2; font-size: .95rem; } footer { color: #8b98a5; font-size: .9rem; }
</style>
</head>
<body>
<main>
<h1>Make Vircon32 games in your browser</h1>
<p>Each page has an editor, the tools and the emulator, with a tutorial series open beside them and its first program loaded. Press Run. There is nothing to install, and what you write stays in your browser until you export it.</p>
<ul>
%s
</ul>
<p>The tutorials are in English, Spanish and French; the menu at the top right of each page changes the language. They can also be read <a href="%sv32ref">on GitHub</a>.</p>
<footer>The console is <a href="http://www.vircon32.com/">Vircon32</a>, by Carra. The IDE is part of <a href="%sv32emu">v32emu</a>.</footer>
</main>
</body>
</html>
'''


def main(args):
    ide = '../v32emu/'
    if '--ide' in args:
        i = args.index('--ide'); ide = args[i + 1].rstrip('/') + '/'; del args[i:i + 2]
    if len(args) != 1:
        sys.exit(__doc__)
    out, lib = args[0], library.library()
    os.makedirs(out, exist_ok=True)
    with tempfile.TemporaryDirectory() as t:
        z = os.path.join(t, 'library.zip'); library.zipped(z, lib)
        shutil.rmtree(os.path.join(out, 'library'), ignore_errors=True)
        zipfile.ZipFile(z).extractall(os.path.join(out, 'library'))
    above = ide if '://' in ide or ide.startswith('/') else '../' + ide
    items = []
    for folder, name, about, languages, read, first, more in PAGES:
        if first not in lib['projects'] or not library.there(read):
            sys.exit('site.py: %s: no %s or no %s' % (folder, first, read))
        os.makedirs(os.path.join(out, folder), exist_ok=True)
        with open(os.path.join(out, folder, 'index.html'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(IDE % ('Vircon32: ' + name, ' data-languages="%s"' % languages if languages else '', read, first, more, above))
        items.append('<li><a href="%s/"><b>%s</b><span>%s</span></a></li>' % (folder, html.escape(name), html.escape(about)))
    with open(os.path.join(out, 'index.html'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(INDEX % ('Vircon32 in your browser', '\n'.join(items), GITHUB, GITHUB))
    open(os.path.join(out, '.nojekyll'), 'w').close()
    print('%s: %d pages' % (out, len(PAGES) + 1))


if __name__ == '__main__':
    main(sys.argv[1:])

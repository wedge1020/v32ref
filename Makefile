# v32ref: Vircon32 references and tutorials (markdown; nothing to compile)
#
#   make            the same as make help
#   make check      check every relative link and #anchor in the markdown files, and that every page has its
#                   Spanish and French translation in step with it (needs python3)
#   make library    write library.json, the list of pages and examples that v32emu's IDE reads (tools/library.py); after
#                   adding or renaming a page or an example. make check says when it is not up to date
#   make library-zip  the pages, pictures and examples in one file for the IDE: ../v32ref-library-YYYYMMDD.zip
#   make site       web pages with the IDE and each series beside it, in SITE (default: ../v32ref-site); tools/site.py
#   make examples   build every v32as, v32sim, v32cc, v32cxx, v32csharp, v32lua and V32BASIC example with its generated Make.sh (needs v32as,
#                   v32cc, v32c++, v32csharp, v32lua, V32BASIC, the official compile/assemble/packrom/png2vircon/wav2vircon on the PATH;
#                   v32sim/examples/visits also needs v32io: V32IO=/path/to/v32io when it is not ../v32io; the V32SYNTH
#                   examples of the sound chapters, the synth/ folders, also need MEDIAtoVIRCON 20261217-dev or later)
#   make test       after make examples: the game tests and smoke run of the v32sim tutorial's chapter 12,
#                   v32sim/12-testing-a-game.md (needs v32sim, python3)
#   make clean      remove the examples' build products (what make examples and Make.sh write) and old
#                   archives (*.zip, *.patch here, ../v32ref-project-*.zip)
#   make version    stamp v32ref's own version (VERSION) where it is quoted (README.md, .es.md, .fr.md) and report the tool
#                   versions the documents describe (TOOLVERSIONS); VERSION=YYYYMMDD-status (or V=)
#                   sets a new v32ref version first:  make version VERSION=20261201-dev
#                   v32as= V32BASIC= v32cc= v32cxx= v32csharp= v32lua= v32opt= v32sim= v32io= MEDIAtoVIRCON= devtools= update that
#                   tool's version everywhere the documents tie it to its name, several at once:
#                   make version v32lua=20261130-release v32as=20261201-dev devtools=v26.12.01
#                   (tools: YYYYMMDD-status; devtools: vYY.MM.DD; DRY=1 only lists what would change)
#   make archive    clean, then zip the repository to ../v32ref-project-YYYYMMDD.zip, YYYYMMDD
#                   being the date part of the version
#
# Layout:  asmref.md the assembly reference   v32as/ v32cc/ v32cxx/ v32csharp/ v32lua/ V32BASIC/ the language tutorial series
#          v32sim/ the v32sim tutorial (debugging and testing; v32sim/README.md)
#          v32opt/ the v32opt tutorial (the optimizer; v32opt/README.md)
#          images/ the reference's figures     tools/ checklinks.py, checki18n.py, stampversion.py,
#                                             library.py and site.py (for v32emu's IDE)
#          Translations: NAME.es.md (Spanish) and NAME.fr.md (French) beside every NAME.md

PROJ      = v32ref
PYTHON   ?= python3

# The version: VERSION (the file) is the single source; VERSION= or V= on the command line sets a
# new one, which `make version` writes into the file before stamping.
FILEVERSION := $(shell cat VERSION 2>/dev/null)
ifdef V
  VERSION := $(V)
endif
ifneq ($(filter command line,$(origin VERSION) $(origin V)),)
  STAMP := 1
endif
VERSION  ?= $(FILEVERSION)
# Tool versions: any of these given on the command line (make version v32lua=20261130-release) is
# passed to tools/stampversion.py, which rewrites the documents and TOOLVERSIONS.
TOOLS     = v32as V32BASIC v32cc v32cxx v32csharp v32lua v32opt v32sim v32io MEDIAtoVIRCON devtools
TOOLARGS  = $(foreach t,$(TOOLS),$(if $(filter command line,$(origin $(t))),'$(t)=$($(t))'))
ARCHDATE  = $(shell echo '$(VERSION)' | cut -c1-8)
ARCHIVE   = ../$(PROJ)-project-$(ARCHDATE).zip

# every example program: a .asm under v32as/examples/ or v32sim/examples/ (steps/ folders included) that defines _main
# (modules that a program %includes, and the shared lib/, have none). A file whose first line has
# `; v32ref: expect-fail` is meant to fail to assemble (a diagnostics demo) and is skipped; so is a file that
# another .asm of its folder %includes by name (scroller/game.asm holds _main but is part of scroller.asm). A folder with a Makefile of its
# own (a chapter that teaches one) is built with that Makefile instead.
#
# v32cxx examples: every .cpp/.c under v32cxx/examples with a main() is built `v32c++ -o obj/NAME.c NAME.cpp
# && ./Make.sh` (`v32c` for a .c file; `--alloc=arena|gc` when its first lines name it). A file whose first line
# has `// v32ref: expect-fail` is a diagnostics demo meant to fail and is skipped; so is a master with `//@file`
# on its first line (the scroller's steps/src, expanded by make_steps.py). Folders with a Makefile of their own are
# built with it; the multi-file programs of chapter 18 and ch04-build/portable have explicit rules below.
# v32cc examples: every .c under v32cc/examples with a main() is built `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml
# && ./Make.sh`. A file whose first line has `// v32ref: expect-fail` is a diagnostics demo meant to fail and is skipped;
# folders with a Makefile of their own are built with it (and their sources are not built one by one).
# v32lua examples: every .lua with a `--#title` is built `v32lua -o obj/NAME.asm NAME.lua && ./Make.sh`.
# V32BASIC examples: every .bas under V32BASIC/examples is a program (include files are .bi), built
# `V32BASIC NAME.bas -o obj/NAME.vbin --rom-xml=obj/NAME.xml && ./Make.sh`; folders with a Makefile of their own are built
# with it (and their .bas files are not built one by one).
# v32csharp examples: every .cs under v32csharp/examples with a Main is built `v32csharp OPTIONS NAME.cs OTHERS.cs -o obj/NAME.vbin
# --rom-xml=obj/NAME.xml && ./Make.sh`: OTHERS are the .cs files beside it without a Main, OPTIONS the --alloc=, --exceptions and
# the like in its first lines. `// v32ref: expect-fail` and Makefile folders: as above.
CXX_ROOT    = v32cxx/examples
CC_ROOT     = v32cc/examples
CC_MAKE     = $(patsubst %/Makefile,%,$(shell find $(CC_ROOT) -name Makefile ! -path '*/obj/*' 2>/dev/null | sort))
LUA_ROOT    = v32lua/examples
BAS_ROOT    = V32BASIC/examples
CS_ROOT     = v32csharp/examples
CS_MAKE     = $(patsubst %/Makefile,%,$(shell find $(CS_ROOT) -name Makefile ! -path '*/obj/*' 2>/dev/null | sort))
CS_MAIN     = static[[:space:]]+(void|int)[[:space:]]+Main[[:space:]]*[(]
BAS_MAKE    = $(patsubst %/Makefile,%,$(shell find $(BAS_ROOT) -name Makefile ! -path '*/obj/*' 2>/dev/null | sort))
EXAMPLE_BAS = $(filter-out $(addsuffix /%,$(BAS_MAKE)),$(shell find $(BAS_ROOT) -name '*.bas' ! -path '*/obj/*' 2>/dev/null | sort))
EXAMPLE_CS  = $(filter-out $(addsuffix /%,$(CS_MAKE)),$(shell find $(CS_ROOT) -name '*.cs' ! -path '*/obj/*' 2>/dev/null \
                | xargs grep -lE '$(CS_MAIN)' 2>/dev/null \
                | while read f; do head -1 $$f | grep -q 'v32ref: expect-fail' && continue; echo $$f; done | sort))
CXX_MAKE    = $(patsubst %/Makefile,%,$(shell find $(CXX_ROOT) -name Makefile 2>/dev/null | sort))
LUA_MAKE    = $(patsubst %/Makefile,%,$(shell find $(LUA_ROOT) -name Makefile 2>/dev/null | sort))
CXX_SPECIAL = $(CXX_ROOT)/ch18-advanced/c/libmain.c $(CXX_ROOT)/ch18-advanced/mixlib/main.cpp \
              $(CXX_ROOT)/ch04-build/portable/portable.cpp
EXAMPLE_CXX = $(filter-out $(CXX_SPECIAL) $(addsuffix /%,$(CXX_MAKE)),$(shell find $(CXX_ROOT) \( -name '*.cpp' -o -name '*.c' \) \
                ! -path '$(CXX_ROOT)/lib/*' ! -path '*/obj/*' 2>/dev/null \
                | xargs grep -lE '^[[:space:]]*(int|void)[[:space:]]+main[[:space:]]*[()]' 2>/dev/null \
                | while read f; do head -1 $$f | grep -qE 'v32ref: expect-fail|^//@file' && continue; echo $$f; done | sort))
EXAMPLE_CC  = $(filter-out $(addsuffix /%,$(CC_MAKE)),$(shell find $(CC_ROOT) -name '*.c' ! -path '*/obj/*' 2>/dev/null \
                | xargs grep -lE '^[[:space:]]*(int|void)[[:space:]]+main[[:space:]]*[()]' 2>/dev/null \
                | while read f; do head -1 $$f | grep -q 'v32ref: expect-fail' && continue; echo $$f; done | sort))
EXAMPLE_LUA = $(filter-out $(addsuffix /%,$(LUA_MAKE)),$(shell find $(LUA_ROOT) -name '*.lua' ! -path '*/obj/*' 2>/dev/null \
                | xargs grep -l '^--\#title' 2>/dev/null | sort))
MAKE_DIRS   = $(patsubst %/Makefile,%,$(shell find v32as/examples v32sim/examples -name Makefile 2>/dev/null | sort))
# scroller.asm has no _main: of its own (it is in game.asm, which it includes), so it is listed by name
EXAMPLE_ASM = $(sort v32as/examples/scroller/scroller.asm $(filter-out $(addsuffix /%,$(MAKE_DIRS)),$(shell find v32as/examples v32sim/examples -name '*.asm' \
                ! -path 'v32as/examples/lib/*' ! -path 'v32sim/examples/lib/*' ! -path '*/obj/*' ! -name '*Pre.asm' ! -name '*Opt.asm' 2>/dev/null \
                | xargs grep -l '^_main:' 2>/dev/null \
                | while read f; do head -1 $$f | grep -q 'v32ref: expect-fail' && continue; \
                    grep -qs "^%include \"$$(basename $$f)\"" $$(dirname $$f)/*.asm && continue; echo $$f; done | sort)))

.PHONY: all help check library library-zip site test examples clean version archive

all: help

help:
	@sed -n '3,27s/^# \{0,1\}//p' Makefile

check:
	@$(PYTHON) tools/checklinks.py
	@$(PYTHON) -I tools/checki18n.py
	@$(PYTHON) -I tools/library.py --check

library:
	@$(PYTHON) -I tools/library.py
library-zip:
	@$(PYTHON) -I tools/library.py --zip ../$(PROJ)-library-$(ARCHDATE).zip
SITE ?= ../$(PROJ)-site
site:
	@$(PYTHON) -I tools/site.py $(SITE)

# The tests of v32sim chapter 12, v32sim/12-testing-a-game.md (build the examples first): the game tests, then the smoke run.
test:
	@bash v32sim/examples/tests/run-tests.sh && bash v32sim/examples/tests/smoke.sh

# Each program is built the way the tutorials do it: v32as writes Make.sh beside the source, every
# intermediate file goes to obj/ and the cartridges to bin/ (so `make clean` is mostly rm -rf bin obj).
# NO_OPT=1 skips the optimized twin; `make examples OPT=1` builds it too (needs v32opt).
examples:
	@set -e; for src in $(EXAMPLE_ASM); do \
	    dir=$$(dirname $$src); name=$$(basename $$src .asm); \
	    echo "== $$src"; \
	    ( cd $$dir && v32as -g --build-scripts=sh -o obj/$$name.vbin $$name.asm >/dev/null && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(MAKE_DIRS); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	for src in $(EXAMPLE_CXX); do \
	    dir=$$(dirname $$src); file=$$(basename $$src); name=$${file%.*}; echo "== $$src"; \
	    tool=v32c++; case $$file in *.c) tool=v32c;; esac; \
	    alloc=$$(head -3 $$src | grep -o -- '--alloc=[a-z]*' | head -1); \
	    ( cd $$dir && mkdir -p obj bin && $$tool $$alloc -o obj/$$name.c $$file && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	echo "== v32cxx special: ch18 libmain, mixlib, ch04 portable"; \
	( cd $(CXX_ROOT)/ch18-advanced/c && mkdir -p obj bin && v32c -o obj/libmain.c libmain.c lib/clamp.c lib/lerp.c lib/square.c && \
	  $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: ch18 libmain"; exit 1; }; \
	( cd $(CXX_ROOT)/ch18-advanced/mixlib && mkdir -p obj bin && v32c++ --mklib obj/vecmath.v32a src/clamp.cpp src/square.cpp src/lerp.cpp && \
	  v32c++ -o obj/main.c main.cpp obj/vecmath.v32a && $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: ch18 mixlib"; exit 1; }; \
	( cd $(CXX_ROOT)/ch04-build/portable && mkdir -p obj && v32c++ --target=standard -o obj/portable.c portable.cpp ) || { echo "FAILED: ch04 portable"; exit 1; }; \
	for d in $(CXX_MAKE); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	for src in $(EXAMPLE_CC); do \
	    dir=$$(dirname $$src); name=$$(basename $$src .c); echo "== $$src"; \
	    hosted=$$( { head -20 $$src | grep -q -- '--hosted' || grep -qE '^#include <(stdio|stdlib)\.h>' $$src || \
	               head -3 $$src | grep -qiE -- '-- hosted|a hosted program|smallest hosted'; } && echo --hosted || true ); \
	    ( cd $$dir && v32cc $$hosted $$name.c -o obj/$$name.asm --rom-xml obj/$$name.xml >/dev/null && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(CC_MAKE); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	lib=$${V32LUA_INCLUDE:-$$(dirname $$(readlink -f $$(command -v v32lua)))/../lib}; \
	for src in $(EXAMPLE_LUA); do \
	    dir=$$(dirname $$src); file=$$(basename $$src); name=$${file%.lua}; echo "== $$src"; \
	    ( cd $$dir && mkdir -p obj bin && export V32LUA_INCLUDE=$$lib && v32lua -o obj/$$name.asm $$file && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(LUA_MAKE); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	for src in $(EXAMPLE_BAS); do \
	    dir=$$(dirname $$src); name=$$(basename $$src .bas); echo "== $$src"; \
	    ( cd $$dir && V32BASIC $$name.bas -o obj/$$name.vbin --rom-xml=obj/$$name.xml >/dev/null && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(BAS_MAKE); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	for src in $(EXAMPLE_CS); do \
	    dir=$$(dirname $$src); name=$$(basename $$src .cs); echo "== $$src"; \
	    opts=$$(head -8 $$src | grep 'v32csharp ' | grep -oE -- '--(alloc|heap-words|gc-threshold)=[a-z0-9]+|--exceptions|--null-checks|--no-bounds-check' || true); \
	    ( cd $$dir && others=$$(grep -LE '$(CS_MAIN)' *.cs || true) && \
	      v32csharp $$opts $$name.cs $$others -o obj/$$name.vbin --rom-xml=obj/$$name.xml >/dev/null && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(CS_MAKE); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	echo "all examples built: v32as $(words $(EXAMPLE_ASM)) programs, $(words $(MAKE_DIRS)) Makefile folders; v32cc $(words $(EXAMPLE_CC)) programs + $(words $(CC_MAKE)) Makefile folders; v32cxx $(words $(EXAMPLE_CXX)) programs + 3 special + $(words $(CXX_MAKE)) Makefile folders; v32lua $(words $(EXAMPLE_LUA)) programs + $(words $(LUA_MAKE)) Makefile folders; V32BASIC $(words $(EXAMPLE_BAS)) programs + $(words $(BAS_MAKE)) Makefile folders; v32csharp $(words $(EXAMPLE_CS)) programs + $(words $(CS_MAKE)) Makefile folders"

clean:
	@for d in $(MAKE_DIRS); do $(MAKE) -s -C $$d clean >/dev/null 2>&1 || true; done
	@find v32as/examples v32sim/examples \( -name bin -o -name obj \) -type d -prune -exec rm -rf {} +
	@find v32as/examples v32sim/examples -type f \( -name '*.vbin' -o -name '*.vtex' -o -name '*.vsnd' -o -name '*.v32' \
	    -o -name '*.v32ob' -o -name '*.debug' -o -name '*.sym' -o -name '*.vars' -o -name '*.d' \
	    -o -name '*Pre.asm' -o -name '*Opt.asm' -o -name '*.sav' -o -name '*.memc' -o -name 'Make.sh' -o -name 'Make.bat' \) -exec rm -f {} +
	@find v32as/examples v32sim/examples -type f -name '*.xml' -exec sh -c 'for f; do [ -f "$${f%.xml}.asm" ] && rm -f "$$f"; done; true' sh {} +
	@for d in $(CC_MAKE) $(CXX_MAKE) $(LUA_MAKE) $(BAS_MAKE) $(CS_MAKE); do $(MAKE) -s -C $$d clean >/dev/null 2>&1 || true; done
	@find $(CC_ROOT) $(CXX_ROOT) $(LUA_ROOT) $(BAS_ROOT) $(CS_ROOT) \( -name bin -o -name obj \) -type d -prune -exec rm -rf {} +
	@find $(CC_ROOT) $(CXX_ROOT) $(LUA_ROOT) $(BAS_ROOT) $(CS_ROOT) -type f \( -name 'Make.sh' -o -name 'Make.bat' \) -exec rm -f {} +
	@find $(BAS_ROOT) $(CS_ROOT) -type f \( -name '*.memc' -o -name 's.cmd' -o -name 'v32synth_*.wav' \) -exec rm -f {} +
	@find v32opt/examples \( -name obj -o -name bin -o -name var \) -type d -prune -exec rm -rf {} + 2>/dev/null; find v32opt/examples \( -name '*Opt.asm' -o -name Make.sh -o -name Make.bat -o -name '*.csv' -o -name '*.png' -o -name '*.dot' -o -name '*.svg' -o -name out.asm -o -name 'clob*.asm' -o -name g.asm -o -name gO2.asm \) -exec rm -f {} + 2>/dev/null; rm -f v32opt/examples/ch11-wholefn/work.c v32opt/examples/ch11-wholefn/work.asm; true
	@find . -name '__pycache__' -type d -prune -exec rm -rf {} +
	@rm -rf v32sim/examples/tests/out v32sim/examples/traces/out v32sim/examples/v32trace/out v32sim/examples/toolbox/out
	@rm -f *.zip *.patch ../$(PROJ)-project.zip ../$(PROJ)-project-[0-9]*.zip

version:
	@v='$(VERSION)'; \
	if [ -z "$$v" ]; then echo "make version: no version (VERSION must hold one, or pass VERSION=YYYYMMDD-status)" >&2; exit 1; fi; \
	case "$$v" in [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-*) ;; \
	    *) echo "make version: '$$v' is not a version of the form YYYYMMDD-status" >&2; exit 1 ;; esac; \
	case "$$v" in *[!A-Za-z0-9._+-]*) echo "make version: '$$v' has characters other than letters, digits and . _ + -" >&2; exit 1 ;; esac
	@$(PYTHON) -I tools/stampversion.py $(if $(DRY),--dry-run) $(TOOLARGS)
	@if [ -n "$(DRY)" ]; then echo "(DRY=1: v32ref's own version not stamped)"; exit 0; fi; \
	if [ -n "$(STAMP)" ] && [ "$(FILEVERSION)" != "$(VERSION)" ]; then echo '$(VERSION)' > VERSION; echo "VERSION: $(VERSION)"; fi; \
	for f in README.md README.es.md README.fr.md; do \
	    [ -f $$f ] || continue; \
	    sed -e 's/^\(\*\*v32ref version:\*\* \)`[^`]*`/\1`$(VERSION)`/' \
	        -e 's/^\(\*\*Versión de v32ref:\*\* \)`[^`]*`/\1`$(VERSION)`/' \
	        -e 's/^\(\*\*Version de v32ref :\*\* \)`[^`]*`/\1`$(VERSION)`/' $$f > $$f.tmp && \
	    if cmp -s $$f $$f.tmp; then rm -f $$f.tmp; else mv $$f.tmp $$f; echo "stamped $$f"; fi; \
	done; \
	$(PYTHON) -I tools/library.py; echo "$(PROJ) $(VERSION)"; grep -n '^\*\*\(v32ref version:\|Versión de v32ref:\|Version de v32ref :\)\*\*' README.md README.es.md README.fr.md

archive: clean
	@rm -f $(ARCHIVE)
	@zip -qr $(ARCHIVE) . -x '.git/*' '*.zip' '*.patch' '*.tmp' && echo "wrote $(ARCHIVE)"

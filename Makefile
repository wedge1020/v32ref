# v32ref: Vircon32 references and tutorials (markdown; nothing to compile)
#
#   make            the same as make help
#   make check      check every relative link and #anchor in the markdown files (needs python3)
#   make examples   build every v32as example with its generated Make.sh (needs v32as, packrom,
#                   png2vircon and wav2vircon on the PATH; v32opt is used when present)
#   make clean      remove the examples' build products (what make examples and Make.sh write)
#   make version    stamp v32ref's own version (VERSION) where it is quoted and report the tool
#                   versions the documents describe (TOOLVERSIONS); VERSION=YYYYMMDD-status (or V=)
#                   sets a new v32ref version first:  make version VERSION=20261201-dev
#                   v32as= v32cc= v32cxx= v32lua= v32opt= v32sim= v32io= devtools= update that
#                   tool's version everywhere the documents tie it to its name, several at once:
#                   make version v32lua=20261130-release v32as=20261201-dev devtools=v26.12.01
#                   (tools: YYYYMMDD-status; devtools: vYY.MM.DD; DRY=1 only lists what would change)
#   make archive    clean, then zip the repository to ../v32ref-project-YYYYMMDD.zip, YYYYMMDD
#                   being the date part of the version
#
# Layout:  asmref.md the assembly reference   v32as/ v32lua/ ... the tutorial series
#          images/ the reference's figures     tools/ checklinks.py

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
TOOLS     = v32as v32cc v32cxx v32lua v32opt v32sim v32io devtools
TOOLARGS  = $(foreach t,$(TOOLS),$(if $(filter command line,$(origin $(t))),'$(t)=$($(t))'))
ARCHDATE  = $(shell echo '$(VERSION)' | cut -c1-8)
ARCHIVE   = ../$(PROJ)-project-$(ARCHDATE).zip

# every example program: a .asm under v32as/examples/ (steps/ folders included) that defines _main
# (modules that a program %includes, and the shared lib/, have none). A file whose first line has
# `; v32ref: expect-fail` is meant to fail to assemble (a diagnostics demo) and is skipped; so is a file that
# another .asm of its folder %includes by name (scroller/game.asm holds _main but is part of scroller.asm). A folder with a Makefile of its
# own (a chapter that teaches one) is built with that Makefile instead.
MAKE_DIRS   = $(patsubst %/Makefile,%,$(shell find v32as/examples -name Makefile 2>/dev/null | sort))
EXAMPLE_ASM = $(filter-out $(addsuffix /%,$(MAKE_DIRS)),$(shell find v32as/examples -name '*.asm' \
                ! -path 'v32as/examples/lib/*' ! -path '*/obj/*' ! -name '*Pre.asm' ! -name '*Opt.asm' 2>/dev/null \
                | xargs grep -l '^_main:' 2>/dev/null \
                | while read f; do head -1 $$f | grep -q 'v32ref: expect-fail' && continue; \
                    grep -qs "^%include \"$$(basename $$f)\"" $$(dirname $$f)/*.asm && continue; echo $$f; done | sort))

.PHONY: all help check examples clean version archive

all: help

help:
	@sed -n '3,17s/^# \{0,1\}//p' Makefile

check:
	@$(PYTHON) tools/checklinks.py

# Each program is built the way the tutorials do it: v32as writes Make.sh beside the source, every
# intermediate file goes to obj/ and the cartridges to bin/ (so `make clean` is mostly rm -rf bin obj).
# NO_OPT=1 skips the optimized twin; `make examples OPT=1` builds it too (needs v32opt).
examples:
	@set -e; for src in $(EXAMPLE_ASM); do \
	    dir=$$(dirname $$src); name=$$(basename $$src .asm); \
	    echo "== $$src"; \
	    ( cd $$dir && v32as --build-scripts=sh -o obj/$$name.vbin $$name.asm >/dev/null && \
	      $(if $(OPT),,NO_OPT=1) bash ./Make.sh >/dev/null ) || { echo "FAILED: $$src"; exit 1; }; \
	done; \
	for d in $(MAKE_DIRS); do echo "== $$d (make)"; $(MAKE) -s -C $$d >/dev/null || { echo "FAILED: $$d"; exit 1; }; done; \
	echo "all examples built: $(words $(EXAMPLE_ASM)) programs, $(words $(MAKE_DIRS)) Makefile folders"

clean:
	@for d in $(MAKE_DIRS); do $(MAKE) -s -C $$d clean >/dev/null 2>&1 || true; done
	@find v32as/examples \( -name bin -o -name obj \) -type d -prune -exec rm -rf {} +
	@find v32as/examples -type f \( -name '*.vbin' -o -name '*.vtex' -o -name '*.vsnd' -o -name '*.v32' \
	    -o -name '*.v32ob' -o -name '*.debug' -o -name '*.sym' -o -name '*.vars' -o -name '*.d' \
	    -o -name '*Pre.asm' -o -name '*Opt.asm' -o -name 'Make.sh' -o -name 'Make.bat' \) -exec rm -f {} +
	@find v32as/examples -type f -name '*.xml' -exec sh -c 'for f; do [ -f "$${f%.xml}.asm" ] && rm -f "$$f"; done; true' sh {} +
	@find . -name '__pycache__' -type d -prune -exec rm -rf {} +

version:
	@v='$(VERSION)'; \
	if [ -z "$$v" ]; then echo "make version: no version (VERSION must hold one, or pass VERSION=YYYYMMDD-status)" >&2; exit 1; fi; \
	case "$$v" in [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-*) ;; \
	    *) echo "make version: '$$v' is not a version of the form YYYYMMDD-status" >&2; exit 1 ;; esac; \
	case "$$v" in *[!A-Za-z0-9._+-]*) echo "make version: '$$v' has characters other than letters, digits and . _ + -" >&2; exit 1 ;; esac
	@$(PYTHON) -I tools/stampversion.py $(if $(DRY),--dry-run) $(TOOLARGS)
	@if [ -n "$(DRY)" ]; then echo "(DRY=1: v32ref's own version not stamped)"; exit 0; fi; \
	if [ -n "$(STAMP)" ] && [ "$(FILEVERSION)" != "$(VERSION)" ]; then echo '$(VERSION)' > VERSION; echo "VERSION: $(VERSION)"; fi; \
	sed 's/^\(\*\*v32ref version:\*\* \)`[^`]*`/\1`$(VERSION)`/' README.md > README.md.tmp && \
	    if cmp -s README.md README.md.tmp; then rm -f README.md.tmp; else mv README.md.tmp README.md; echo "stamped README.md"; fi; \
	echo "$(PROJ) $(VERSION)"; grep -n '^\*\*v32ref version:\*\*' README.md

archive: clean
	@rm -f $(ARCHIVE)
	@zip -qr $(ARCHIVE) . -x '.git/*' '*.zip' '*.patch' '*.tmp' && echo "wrote $(ARCHIVE)"

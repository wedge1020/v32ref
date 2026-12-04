# Makefile: build visits.c, the C cartridge of chapter 15 that uses v32dev devices.
#
#   make          bin/visits.v32
#   make clean    removes obj/, bin/ and the files the chapter's runs write
#
# visits.c includes serial.h and storage.h, the v32dev library of the v32io project.
# `make sysinstall COMPONENTS=v32dev` in v32io puts them in the DevTools include folder,
# which is searched here; or point V32IO at a copy of the v32io project, or V32DEV at the
# folder that holds the headers.

V32CC  ?= v32cc
V32AS  ?= v32as
V32IO  ?= ../../../../v32io
V32DEV ?= $(patsubst %/serial.h,%,$(firstword $(wildcard $(V32IO)/lib/v32dev/serial.h \
            /usr/local/Vircon32/DevTools/include/serial.h /usr/Vircon32/DevTools/include/serial.h \
            $(HOME)/Vircon32/DevTools/include/serial.h)))

all: bin/visits.v32

bin/visits.v32: obj/visits.xml obj/visits.vbin
	@mkdir -p bin
	packrom $< -o $@

# -g: the debug files v32sim reads (chapter 7)
obj/visits.asm obj/visits.xml: visits.c
	@test -n "$(V32DEV)" || { echo "visits: serial.h not found: install v32io's v32dev headers or set V32IO or V32DEV"; exit 1; }
	@mkdir -p obj
	$(V32CC) -g -I $(V32DEV) visits.c -o obj/visits.asm --rom-xml obj/visits.xml --no-build-scripts

obj/visits.vbin: obj/visits.asm
	$(V32AS) -g $<

clean:
	rm -rf obj bin card.memc disk.bin out.txt

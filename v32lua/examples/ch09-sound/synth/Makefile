# Makefile: chapter 9's V32SYNTH example (synth.lua), built the usual way after one extra step:
# the recorded twin of the song, obj/tune.wav, is played from tune.tone by MEDIAtoVIRCON.
#
#   make          obj/tune.wav, then v32lua and ./Make.sh: bin/synth.v32
#   make clean    removes what the build wrote
#
# Without MEDIAtoVIRCON, v32lua's v32tone makes the same file:
#   make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'

MEDIA_WAV ?= MEDIAtoVIRCON -o obj/tune.wav tune.tone

all: obj/tune.wav
	v32lua -o obj/synth.asm synth.lua
	$(if $(OPT),,NO_OPT=1) bash ./Make.sh

obj/tune.wav: tune.tone
	@mkdir -p obj
	$(MEDIA_WAV)

clean:
	rm -rf obj bin Make.sh Make.bat

.PHONY: all clean

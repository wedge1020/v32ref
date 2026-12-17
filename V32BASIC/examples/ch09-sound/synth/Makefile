# Makefile: chapter 9's V32SYNTH example (synth.bas), built the usual way after one extra step:
# the recorded twin of the song, obj/tune.wav, is played from tune.tone by MEDIAtoVIRCON.
#
#   make          obj/tune.wav, then V32BASIC and ./Make.sh: bin/synth.v32
#   make clean    removes what the build wrote (obj/, bin/, Make.sh, the v32synth_*.wav waves)
#
# Without MEDIAtoVIRCON, v32lua's v32tone makes the same file:
#   make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'

MEDIA_WAV ?= MEDIAtoVIRCON -o obj/tune.wav tune.tone

all: obj/tune.wav
	V32BASIC synth.bas -o obj/synth.vbin --rom-xml=obj/synth.xml
	$(if $(OPT),,NO_OPT=1) bash ./Make.sh

obj/tune.wav: tune.tone
	@mkdir -p obj
	$(MEDIA_WAV)

clean:
	rm -rf obj bin Make.sh Make.bat v32synth_*.wav

.PHONY: all clean

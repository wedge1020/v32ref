# Makefile: build the chapter 5 demo without the generated Make.sh
#
#   make          build bin/main.v32
#   make clean    remove obj/ and bin/
#
# Layout:  src/ sources   assets/ PNG and WAV   obj/ intermediate files   bin/ the cartridge
# Tools that are not on your PATH:  make V32AS=/opt/v32tools/v32as PACKROM=/opt/DevTools/packrom

V32AS      ?= v32as
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon

NAME  := main
SRC   := src/$(NAME).asm
OBJ   := obj
BIN   := bin

# every PNG becomes a .vtex and every WAV a .vsnd, next to the XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

.PHONY: all clean
all: $(BIN)/$(NAME).v32

# 3. pack: the XML names the .vbin, the .vtex and the .vsnd files
$(BIN)/$(NAME).v32: $(OBJ)/$(NAME).vbin $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$(NAME).xml -o $@

# 1. assemble: one run writes the .vbin, the XML and (-MD) obj/main.d
$(OBJ)/$(NAME).vbin: $(SRC) | $(OBJ)
	$(V32AS) -MD -MP --rom-xml $(OBJ)/$(NAME).xml -o $@ $<

# the XML comes out of the same command: say so, with nothing more to do
$(OBJ)/$(NAME).xml: $(OBJ)/$(NAME).vbin ;

# 2. convert the assets
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# output folders: the tools do not create them
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf obj bin

# the dependency file written by -MD: every %include of the sources
-include $(OBJ)/$(NAME).d

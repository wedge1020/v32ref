# Makefile: build the chapter 4 demo without the generated Make.sh
#
#   make              build bin/main.v32 (and bin/mainOpt.v32 when v32opt is installed)
#   make CXXFLAGS=-DSPEED=8   pass options to v32c++
#   make clean        remove obj/ and bin/
#
# Layout:  src/ sources   assets/ PNG and WAV   obj/ intermediate files   bin/ the cartridges
# Tools that are not on your PATH:  make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom

V32CXX     ?= v32c++
COMPILE    ?= compile
ASSEMBLE   ?= assemble
V32OPT     ?= v32opt
V32OPT_FLAGS ?= -O3
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
CXXFLAGS   ?=

NAME    := main
SRCS    := src/main.cpp src/ship.cpp
HEADERS := $(wildcard src/*.hpp)
OBJ     := obj
BIN     := bin

# every PNG becomes a .vtex and every WAV a .vsnd, next to the XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

# the optimized twin, only when the optimizer is installed and NO_OPT is not set
CARTS := $(BIN)/$(NAME).v32
ifeq ($(NO_OPT),)
ifneq ($(shell command -v $(V32OPT) 2>/dev/null),)
CARTS += $(BIN)/$(NAME)Opt.v32
endif
endif

.PHONY: all clean
# keep the intermediate files (make would delete the .asm, .vbin, .vtex and .vsnd it built)
.SECONDARY:

all: $(CARTS)

# pack: each XML names its .vbin, and the .vtex and .vsnd files
$(BIN)/%.v32: $(OBJ)/%.vbin $(OBJ)/%.xml $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$*.xml -o $@

# assemble
$(OBJ)/%.vbin: $(OBJ)/%.asm
	$(ASSEMBLE) $< -o $@

# optimize (the Opt twin only)
$(OBJ)/$(NAME)Opt.asm: $(OBJ)/$(NAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@

# compile the generated C
$(OBJ)/%.asm: $(OBJ)/%.c
	$(COMPILE) $< -o $@

# transpile: one run writes the C and both XML files (obj/main.xml, obj/mainOpt.xml)
$(OBJ)/$(NAME).c: $(SRCS) $(HEADERS) | $(OBJ)
	$(V32CXX) --no-build-scripts $(CXXFLAGS) -o $@ $(SRCS)

# the XML files come out of the same command: say so, with nothing more to do
$(OBJ)/$(NAME).xml $(OBJ)/$(NAME)Opt.xml: $(OBJ)/$(NAME).c ;

# convert the assets
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# output folders: the tools do not create them
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf $(OBJ) $(BIN)

# Makefile: the minimal BIOS and two cartridges to try it with
all: bin/bios.v32 bin/cart.v32 bin/fail.v32

# the BIOS: the generated Make.sh converts the placeholder texture and sound and packs it
bin/bios.v32: bios.asm assets/texture.png assets/silence.wav
	v32as -b -g --build-scripts -o obj/bios.vbin bios.asm
	NO_OPT=1 ./Make.sh

# the cartridges are plain programs; fail.v32 is the same source with -DFAIL
bin/cart.v32: cart.asm
	v32as -g --rom-xml obj/cart.xml -o obj/cart.vbin cart.asm
	mkdir -p bin
	packrom obj/cart.xml -o $@

bin/fail.v32: cart.asm
	v32as -g -DFAIL --rom-xml obj/fail.xml -o obj/fail.vbin cart.asm
	mkdir -p bin
	packrom obj/fail.xml -o $@

clean:
	rm -rf bin obj Make.sh Make.bat

# Makefile: build the self-patching demo (walk.bin first, because selfpatch.asm includes it)
all: bin/selfpatch.v32

# the RAM module, assembled for the RAM address it runs at (committed too, so the demo builds without this step)
walk.bin: walk.asm
	v32as -O 0x2000 -o $@ walk.asm

bin/selfpatch.v32: selfpatch.asm walk.bin
	v32as -g --build-scripts -o obj/selfpatch.vbin selfpatch.asm
	./Make.sh

clean:
	rm -rf bin obj Make.sh Make.bat

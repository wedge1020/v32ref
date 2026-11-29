# Makefile: the C version of the checksum in three builds, to compare what v32opt can do.
#   bin/ck.v32        no optimizer
#   bin/ckOpt.v32     v32opt -O3 on the compiler's own assembly
#   bin/ckPreOpt.v32  v32opt -O3 on the preprocessed assembly (v32as -E -P --keep-locals: what the generated Make.sh gives it)
# (checksum.asm and frames.asm are built with the generated Make.sh: see chapter 16)
all: bin/ck.v32 bin/ckOpt.v32 bin/ckPreOpt.v32

obj/ck.asm: ck.c
	mkdir -p obj
	v32cc -g --no-build-scripts --rom-xml obj/ck.xml -o $@ ck.c

obj/ckOpt.asm: obj/ck.asm
	v32opt -O3 obj/ck.asm -o $@

obj/ckPre.asm: obj/ck.asm
	v32as -E -P --keep-locals obj/ck.asm -o $@

obj/ckPreOpt.asm: obj/ckPre.asm
	v32opt -O3 obj/ckPre.asm -o $@

obj/ck.vbin obj/ckOpt.vbin obj/ckPreOpt.vbin: obj/%.vbin: obj/%.asm
	v32as -w $< -o $@

obj/ckOpt.xml obj/ckPreOpt.xml: obj/%.xml: obj/ck.asm
	sed 's/ck.vbin/$*.vbin/' obj/ck.xml > $@

bin/ck.v32 bin/ckOpt.v32 bin/ckPreOpt.v32: bin/%.v32: obj/%.vbin obj/%.xml
	mkdir -p bin
	packrom obj/$*.xml -o $@

clean:
	rm -rf bin obj Make.sh Make.bat

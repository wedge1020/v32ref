# chapter 4: a Makefile of your own instead of the generated Make.sh and Make.bat
SOURCES = bounce.cs Ball.cs
V32CSHARPFLAGS = -O3

bin/bounce.v32: obj/bounce.vbin obj/ball.vtex obj/blip.vsnd
	@mkdir -p bin
	packrom obj/bounce.xml -o $@

obj/bounce.vbin: $(SOURCES)
	@mkdir -p obj
	v32csharp $(SOURCES) $(V32CSHARPFLAGS) -o $@ --rom-xml=obj/bounce.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin

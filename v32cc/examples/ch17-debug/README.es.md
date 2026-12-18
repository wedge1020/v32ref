[English](README.md) | **Español** | [Français](README.fr.md)

# ch17-debug: los programas del capítulo 17

Acompaña al [capítulo 17, Depuración](../../17-debugging.es.md). Sin recursos gráficos: los programas dibujan con la fuente de la BIOS.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh       # bin/catch.v32 y los archivos de depuración en obj/
$ v32cc -g -DBUG=1 -DDEBUG=1 catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh   # el error, con la caja de herramientas
$ v32sim -q -L C --source --fast --seed=1 -C session.cmd bin/catch.v32                  # una sesión del depurador (las órdenes están en el capítulo)
$ v32sim -r --fast --max-frames=150 --screenshot-at=100 --screenshot-file=shot-%d.png bin/bug_null.v32
```

| Archivo | Qué es |
|---|---|
| `catch.c` | el ejemplo que recorre el capítulo: caen gotas y una cesta las recoge. `-D BUG=1` (una gota con velocidad 0), `-D DEBUG=1` (la caja de herramientas) |
| `dbg.h`, `say.h` | la caja de herramientas (superposición, `ASSERT`, L pausa y R avanza un fotograma, medidor de ciclos); una diminuta consola de texto para los programas con errores |
| `bug_null.c` | un puntero global que nadie ha asignado vale 0, no NULL (-1). `-D FIXED=1`, `-D CRASH=1` |
| `bug_uninit.c` | tres lecturas de locales sin inicializar. `-D FIXED=1` |
| `bug_offbyone.c` | `<=` escribe en la global siguiente. `-D FIXED=1` |
| `bug_signed.c` | desplazamientos, `/`, `%`, con signo frente a sin signo, una cuenta atrás que nunca termina. `-D FIXED=1` |
| `bug_float.c` | división entera en una expresión de coma flotante, `(int)` frente a `floor`, un prototipo que falta. `-D FIXED=1` |
| `bug_stack.c` | recursión sin salida; pulsa A (`--input='A@50-52'`). `-D FIXED=1` |
| `bug_heap.c` | un nivel que nunca se libera; pulsa A 30 veces. `-D FIXED=1` |
| `trace.c` | depurar imprimiendo: compílalo con `v32cc --hosted -g trace.c ...` |
| `err_syntax.c`, `err_names.c`, `err_link.c`, `badrom.c` | hechos para fallar (la primera línea de los tres primeros es `// v32ref: expect-fail`); `badrom.c` compila con dos avisos `rom-hint` que `packrom` convertiría en una parada |
| `kinds.c` | compila, con diez tipos de aviso: `v32cc -Wall -Wimplicit-int kinds.c -o /tmp/kinds.asm` |
| `ramsize.c` | `-D HUGE=4190000` avisa (`ram-size`), `-D HUGE=5000000` es un error |

Las capturas de pantalla del capítulo salieron de ejecuciones con `--input=` como `--input='RIGHT@50-100'` (catch), `--input='L@20-21'` (la superposición, con `-D DEBUG=1`) y 30 pulsaciones de A (`bug_heap`). Limpia con `rm -rf bin obj Make.sh Make.bat`.

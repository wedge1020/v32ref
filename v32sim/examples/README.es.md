[English](README.md) | **Español** | [Français](README.fr.md)

# Ejemplos

Los programas y las sesiones de v32sim de los capítulos de v32sim. Compila un programa como lo hacen los capítulos, desde su carpeta (con v32as, packrom y las demás herramientas oficiales en el PATH):

```sh
v32as -g --build-scripts -o obj/NAME.vbin NAME.asm   # -g: los archivos de depuración que lee v32sim
./Make.sh                                            # obj/ recibe los archivos intermedios, bin/ el cartucho
```

y luego reproduce una sesión:

```sh
v32sim bin/NAME.v32 < sessions/SESSION.cmd
```

`catch/` está en C y se compila con v32cc: `v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml`, y luego `NO_OPT=1 ./Make.sh` ([capítulo 7](../07-source-level-debugging.es.md)). `visits/` y `hud/` tienen un `Makefile` propio (`make` allí). Algunas sesiones necesitan opciones en la línea de órdenes de v32sim (`-e`, `-L C`, ...); el capítulo que usa una sesión muestra su línea de órdenes.

Desde la raíz del repositorio, `make examples` compila todos los programas, `make test` ejecuta las pruebas del capítulo 12 y `make clean` elimina los productos de la compilación (`bin/`, `obj/`, `Make.sh`, `Make.bat`).

| Carpeta | Qué contiene | Capítulos |
|---|---|---|
| [`lib/`](lib/README.es.md) | `hw.inc`, `text.asm` y `draw.asm`, copiados de los ejemplos de v32as | todos |
| [`tally/`](tally/) | `tally.asm`, que cuenta fotogramas, segundos y pulsaciones de A, y `sessions/` (un archivo `.cmd` por transcripción; `check`, `fail`, `press` y `tap` son scripts por lotes) | [3](../03-first-session.es.md), [4](../04-looking-at-the-machine.es.md), [9](../09-scripts-and-batch-mode.es.md), [10](../10-input-from-a-script.es.md) |
| [`bounce/`](bounce/) | `bounce.asm`, una pelota con estela y un contador de rebotes, y un error de desfase por uno que sobrescribe el contador | [5](../05-stopping-where-you-want.es.md), [8](../08-changing-the-machine.es.md) |
| [`crash/`](crash/) | `average.asm` (una división por cero), `deep.asm` (recursión desbocada), `poke.asm` (una escritura en el cartucho) | [6](../06-cpu-errors.es.md), [8](../08-changing-the-machine.es.md) |
| [`catch/`](catch/) | `catch.c` y `dbg.h`, el juego en C del capítulo de depuración de la serie de v32cc, compilado con `v32cc -g` | [7](../07-source-level-debugging.es.md) |
| [`lucky/`](lucky/) | `lucky.asm`, que lee el generador aleatorio, la fecha, la hora y el contador de ciclos: lo que hace que dos ejecuciones difieran | [9](../09-scripts-and-batch-mode.es.md) |
| [`typer/`](typer/) | `typer.asm`, un editor de líneas para el teclado de v32io que deja de leerlo durante 30 fotogramas después de cada línea (BUSY, en rojo), y `sessions/` para las teclas perdidas, `kbd sync` y la espera con `until` | [10](../10-input-from-a-script.es.md), [11](../11-seeing-the-screen.es.md) |
| [`tests/`](tests/) | el conjunto de pruebas para el Pong, el Snake y el Starfall de la serie de v32as (`run-tests.sh`, las comprobaciones `.cmd`, las capturas de `golden/`) y `smoke.sh`, que ejecuta todos los cartuchos de ejemplo | [12](../12-testing-a-game.es.md) |
| [`perf/`](perf/) | `budget.cmd`, una sesión que mide los fotogramas de Starfall y los comprueba con `expect stats`, y `compare.sh`, que compara las estadísticas de fotogramas de dos compilaciones y falla cuando una es más lenta | [13](../13-performance.es.md) |
| [`card/`](card/) | sesiones para la mejor puntuación de Snake en la tarjeta de memoria (`best500.cmd`) y para cambiar la tarjeta con el juego en marcha (`swap.cmd`) | [15](../15-the-memory-card-and-v32dev.es.md) |
| [`visits/`](visits/) | `visits.c`, un programa de v32cc que cuenta sus ejecuciones en un archivo de almacenamiento de v32dev y devuelve una línea serie en mayúsculas, con su `Makefile` (necesita v32io: `V32IO=/path/to/v32io`), `typed.txt` y `sessions/look.cmd` | [15](../15-the-memory-card-and-v32dev.es.md), [16](../16-language-aids-and-traces.es.md) |
| [`hud/`](hud/) | `hud.lua` (una línea de puntuación que pierde un poco de montón en cada fotograma) y `hud_arena.lua` (lo mismo en una arena), compilados por su `Makefile` con `v32lua -g`, y `sessions/` (`values.cmd` con `-L lua`, `leak.cmd`) | [16](../16-language-aids-and-traces.es.md) |
| [`traces/`](traces/) | `record.sh`, que graba las trazas de la GPU y la SPU de 400 fotogramas de Pong, y `plays.awk` y `draws.awk`, que leen sus volcados | [16](../16-language-aids-and-traces.es.md) |
| [`v32trace/`](v32trace/) | `gap.asm`, un sustituto de un cartucho traducido que provoca una excepción cuando se pulsa A, su `gap.v32trace.meta`, y `trace.sh`, que lo compila, escribe su archivo de etiquetas y graba una sesión de V32TRACE | [16](../16-language-aids-and-traces.es.md) |
| [`toolbox/`](toolbox/) | `selftest.c`, un cartucho en C que se comprueba a sí mismo (`test_errors`; `-DWRONG_EXPECTATION` hace fallar una comprobación), `shift.asm` (desplazamientos de 32 y más, comparados con el oráculo), `pong.script` y `pong-shots.cmd` (una misma entrada para las herramientas oráculo y para v32sim), `imgdiff.py`, y `build.sh` (`make`), que los compila con `v32mkcart.sh` y v32as | [17](../17-the-toolbox-and-the-oracle.es.md) |

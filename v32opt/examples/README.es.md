[English](README.md) | **Español** | [Français](README.fr.md)

# Serie de v32opt: ejemplos

Una carpeta por cada capítulo que tiene archivos propios.

| Carpeta | Capítulo |
|---|---|
| [ch03-first/](ch03-first/README.es.md) | [3. Una primera optimización](../03-first-optimization.es.md): un pequeño programa en C y su ensamblador de v32cc, optimizado en cada nivel |
| [ch05-levels/](ch05-levels/) | [5. Elegir un nivel](../05-choosing-a-level.es.md): `levels.sh`, que compila el gemelo de un juego en cada nivel y mide cada compilación en v32sim |
| [ch06-compare/](ch06-compare/) | [6. ¿Sigue siendo mi juego?](../06-is-it-still-my-game.es.md): `compare.sh`, que ejecuta dos cartuchos lado a lado en v32sim, y `busy.c`, un programa cuya compilación normal se queda sin ciclos |
| [ch07-breaks/](ch07-breaks/) | [7. Cuando algo se rompe](../07-when-something-breaks.es.md): `bounce.c`, cuyo bloque de ensamblador rompe la convención de llamada de v32cc, y `try.sh`, `findpass.sh` y `findstep.sh`, que acotan un gemelo roto hasta un nivel, una pasada y un único cambio |
| [ch08-languages/](ch08-languages/) | [8. Tu lenguaje y v32opt](../08-your-language.es.md): `work.c`, que compilan tanto el compilador oficial como v32cc, `stockbuild.sh`, una compilación oficial con gemelo, y `cycles.sh`, que mide cartuchos |
| [ch09-reading/](ch09-reading/) | [9. Leer la salida](../09-reading-the-output.es.md): una copia de `work.c`, y `extra.sh`, que mide los ciclos de su cálculo |
| [ch10-peephole/](ch10-peephole/) | [10. Las pasadas de mirilla](../10-the-peephole-passes.es.md): `peephole.asm`, una pequeña función para cada pasada de `-O1`, y `onepass.sh`, que ejecuta una pasada (o un nivel) y muestra las funciones que ha cambiado |
| [ch11-wholefn/](ch11-wholefn/) | [11. Análisis de función completa](../11-whole-function-analysis.es.md): `wholefn.asm`, una función para cada una de `cse`, `constant-folding`, `dce` y `omit-frame-pointers`, y `fngraph.sh`, que dibuja el grafo de flujo de control de una función |
| [ch12-registers/](ch12-registers/) | [12. Registros en lugar de memoria](../12-registers-instead-of-memory.es.md): `regs.c`, tres bucles que la promoción trata de forma distinta, `build.sh`, que lo compila con cualquiera de los dos compiladores en cualquier nivel, y `cycles.sh`, que mide cada función por llamada |
| [ch13-loops/](ch13-loops/) | [13. Expansión en línea y bucles](../13-inlining-and-loops.es.md): `loops.c`, una función para cada pasada de `-O3`, `build.sh`, que lo compila en cualquier nivel o con cualquier pasada activada o desactivada, y `cycles.sh`, que mide cada función por llamada y el tamaño del programa |
| [ch14-partner/](ch14-partner/) | [14. El optimizador como compañero de laboratorio](../14-the-optimizer-as-a-lab-partner.es.md): `partner.asm` y su versión optimizada a mano `partner-hand.asm`, `lab.sh`, que compila, comprueba y mide un programa de laboratorio, y `steps.sh`, que muestra los cambios de v32opt de uno en uno |
| [ch15-labs/](ch15-labs/) | [15. Laboratorios](../15-labs.es.md): los siete archivos de laboratorio, sus respuestas en `answers/` y [ANSWERS.md](ch15-labs/ANSWERS.es.md), y `check.sh`, que los ejecuta todos |
| [ch16-hints/](ch16-hints/) | [16. Lo que los compiladores le dicen al optimizador](../16-what-compilers-tell-the-optimizer.es.md): un programa por pista, `facts.c`, `variants.sh`, que añade o cambia las líneas de pistas, y `check.sh` |
| [ch17-shapes/](ch17-shapes/) | [17. Escribir ensamblador para el optimizador](../17-writing-assembly-for-the-optimizer.es.md): una misma tarea escrita de cuatro formas, `exact.asm`, `keep.asm`, `variants.sh`, `mixed.sh` (C y ensamblador enlazados) y `check.sh` |
| [ch18-tuning/](ch18-tuning/) | [18. Ajuste, perfiles y pruebas de rendimiento](../18-tuning-profiles-and-benchmarks.es.md): `job.c`, la misma tarea como conjunto de `bench.py` en `suite/`, y `check.sh` |
| [ch19-debug/](ch19-debug/) | [19. Depurar código optimizado](../19-debugging-optimized-code.es.md): `score.c`, las sesiones del depurador en `sessions/`, y `check.sh` |
| [ch20-inside/](ch20-inside/) | [20. Dentro de v32opt](../20-inside-v32opt.es.md): `hunt.sh`, que planta un error en una copia de v32opt y lo localiza, `bisect.sh`, que encuentra el primer cambio que falla, y `check.sh` |

Las salidas van a `obj/` y `bin/` (y a `NAMEOpt.asm` junto a la entrada cuando no se da
`-o`), junto con el `Make.sh` / `Make.bat` que escribe un compilador y los archivos CSV y
capturas de pantalla de v32sim; `make clean` en la raíz de v32ref los elimina.

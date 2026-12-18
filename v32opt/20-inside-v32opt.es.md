[English](20-inside-v32opt.md) | **Español** | [Français](20-inside-v32opt.fr.md)

# 20. Dentro de v32opt

> **Itinerario:** programador con experiencia. Lee primero el [capítulo 11](11-whole-function-analysis.es.md) y el [capítulo 7](07-when-something-breaks.es.md). Necesitas el código fuente de v32opt, un compilador de C, `make`, Python 3, v32cc, v32as y v32sim; las pruebas unitarias también usan `assemble` y `packrom` oficiales.

Los capítulos anteriores usaron v32opt desde fuera. Este lo abre: cómo se organiza una ejecución, cómo están organizadas sus pruebas y cómo encontrar un error en el propio optimizador cuando se cuela uno. Es el capítulo que hay que leer antes de cambiar una pasada, o antes de escribir un informe de error que vaya más allá de «mi juego se ha roto».

## Contenido

- [El árbol de código fuente](#el-árbol-de-código-fuente)
- [Una ejecución, de principio a fin](#una-ejecución-de-principio-a-fin)
- [Dos redes de seguridad dentro de una ejecución](#dos-redes-de-seguridad-dentro-de-una-ejecución)
- [Las pruebas](#las-pruebas)
- [A la caza de una compilación errónea](#a-la-caza-de-una-compilación-errónea)
- [Añadir o cambiar una pasada](#añadir-o-cambiar-una-pasada)
- [Informar y contribuir](#informar-y-contribuir)

## El árbol de código fuente

v32opt es C sencillo, unas 17.000 líneas, sin más biblioteca que la estándar.

| Archivos | Qué contienen |
|---|---|
| `src/main.c`, `src/args.c` | la ejecución en sí: qué pasadas están activadas, en qué orden, y la línea de órdenes |
| `src/tools.c`, `src/helpers.c`, `src/defines.c` | leer el ensamblador en una lista de instrucciones, pequeñas preguntas sobre ellas, valores de `%define`, escribir el resultado |
| `src/liveness.c`, `src/stack.c`, `src/cfg.c` | los análisis del [capítulo 11](11-whole-function-analysis.es.md): si un registro está muerto, qué aspecto tiene la pila, el grafo de flujo de control |
| `src/peephole/*.c` | un archivo por pasada de mirilla, y uno por pasada de bucles |
| `src/promote.c`, `src/inline.c`, `src/loops.c`, `src/cse.c`, `src/dce.c` | las pasadas más grandes, y lo que comparten las pasadas de bucle |
| `src/hints.c`, `src/profile.c`, `src/srcmarks.c`, `src/layout.c` | las líneas `;@`, `--profile`, los marcadores de código fuente y los registros de variables, una comprobación de disposición para v32lua |
| `testing/` | las pruebas |
| `scripts/` | `v32prof.py` ([capítulo 18](18-tuning-profiles-and-benchmarks.es.md#un-perfil)) y `v32srcmark.py` ([capítulo 19](19-debugging-optimized-code.es.md)) |
| `doc/` | notas de diseño: pistas, marcadores de código fuente, las pasadas de bucle, una auditoría del análisis de vida |

El programa se guarda como una lista doblemente enlazada de nodos, uno por línea de la entrada. Una pasada recorre la lista y reescribe, elimina o inserta nodos. No hay ninguna otra forma intermedia, y por eso la salida se parece a la entrada, comentarios incluidos.

## Una ejecución, de principio a fin

`main.c` se lee como un guion. Antes de que ninguna pasada cambie nada, analiza el archivo, lee las pistas, carga el perfil si lo hay, asocia los marcadores de código fuente y toma instantáneas con las que comparan las comprobaciones posteriores.

Después vienen tres fases.

**La fase 1** es un bucle. Cada ronda ejecuta todas las pasadas activadas de esta lista, en este orden, sobre todo el programa:

1. `inline`
2. `peephole-lua-checks`, `lua-loop-var`, `lua-loop-version` (solo Lua)
3. `promote-regs`, `promote-leaf`, `promote-loops`
4. las pasadas de mirilla: `compiler-myopia`, `forwarding`, `immediates`, `reduce`, `algebra`, `pairs`, `movs`, `dead-stores`, `loads`, `immediate-prop`, `repeat-imm`, `jmp-chain`, `shifts`, `zero-test`, `copies`, `dead-regs`, `abs`, `jumps`
5. `cse`, `dce`, `omit-frame-pointers`

Si una ronda cambió algo, hay otra ronda. Se detiene en la primera ronda sin cambios, lo que se llama un *punto fijo*, o después de `-fmax-passes` rondas (1000 salvo que digas otra cosa).

**La fase 2** se ejecuta una vez, en un orden que importa: `constant-folding` sobre el grafo de flujo de control, y después las pasadas de bucle `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist` y `loop-invert`. El plegado de constantes va primero porque convierte el valor inicial de un bucle en un número simple, que el desenrollado completo necesita. `loop-invert` va al final porque las demás reconocen un bucle por el salto hacia atrás que la inversión sustituye.

**La fase 3** es otro bucle, de las pasadas de mirilla y `omit-frame-pointers`, que ordena lo que dejó la fase 2.

`-v` muestra las tres fases. Este es el trabajo del [capítulo 18](18-tuning-profiles-and-benchmarks.es.md#el-trabajo) en `-O3`, compilado con `v32cc -O1`:

```text
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 100 optimizations:
  - peephole-dead-stores:    2
  - peephole-forwarding:     16
  - peephole-movs:           2
  - peephole-dead-regs:      15
  - peephole-copies:         20
  - omit-frame-pointers:     2
  - promote-loops:           9
  - promote-regs:            34
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 1
  - Loop indexes folded: 1
  - Loop pointers strength-reduced: 2
  - Loops partially unrolled: 4
  - Loop-invariant chains hoisted: 1
  - Loops inverted: 9
Cleanup Pass applied 21 follow-up optimizations:
  - peephole-immediate-prop: 1
  - peephole-copies:         20
```

Las pasadas aparecen en un orden fijo propio, no en el orden en que se ejecutaron; para eso, usa la lista de arriba o numera los cambios ([capítulo 14](14-the-optimizer-as-a-lab-partner.es.md#un-cambio-cada-vez)).

## Dos redes de seguridad dentro de una ejecución

**Cada cambio pregunta primero.** Antes de confirmar un cambio, una pasada llama a `trigger_allowed()`. Sin `--trigger-max`, la respuesta es siempre sí. Con `--trigger-max=N`, las N primeras llamadas reciben un sí y todas las posteriores un no, y la pasada debe entonces dejar el código como lo encontró. Esa única función es lo que hace funcionar la búsqueda del [capítulo 7](07-when-something-breaks.es.md#de-la-pasada-al-cambio-concreto), para todas las pasadas a la vez.

> [!NOTE]
> Antes de v32opt `20261205-dev`, `loop-invert`, `loop-unroll` y `loop-unroll-partial` no preguntaban, así que en `-O3` incluso `--trigger-max=0` reescribía bucles. `testing/trigger-max` comprueba ahora que, con el límite en 0, todas las entradas de prueba salen exactamente igual que en `-O0`.

**Una promesa rota reinicia la ejecución.** Una pista `clobbers=` dice qué registros puede escribir una función ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#qué-registros-cambia-una-llamada)). La promoción y el desenrollado pueden hacer que una función escriba más. Al final de una ejecución, v32opt comprueba si algún llamador contaba con una lista que ya no es cierta. Si es así, descarta el resultado y vuelve a ejecutarse, ignorando esa lista. La ejecución del trabajo mostrada arriba es uno de esos primeros intentos; termina así, y le sigue una segunda ejecución:

```text
clobbers: __function_mix may now also change R4 R5
clobbers: R4 is live across a call of __function_mix (input line 197), which may now change it
clobbers: R5 is live across a call of __function_mix (input line 197), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_mix
```

El principio detrás de ambas es el mismo: ante la duda, producir código más lento, nunca un cartucho incorrecto. Una tercera comprobación, en `layout.c`, se niega a escribir ninguna salida si una pasada ha movido algo más allá de las etiquetas que un cartucho de v32lua comprueba al arrancar.

## Las pruebas

`make tests` las ejecuta todas. Sin v32as ni v32sim, las pruebas que necesitan un simulador se omiten, y la ejecución lo dice. Son de tres tipos.

**Las pruebas unitarias** preguntan qué le hace una pasada al texto. Cada pasada antigua tiene una carpeta en `testing/` con una entrada en la que las líneas están marcadas en comentarios:

```asm
    IMUL R1, 0         ; MATCH(1) Debería convertirse en: MOV R1, 0
    ...
    IMUL R1, 3         ; KEEP(1) Ningún patrón de reducción
```

Una línea `MATCH` debe haber desaparecido de la salida; una línea `KEEP` debe seguir ahí. El Makefile de la carpeta ejecuta esa pasada, ensambla y empaqueta las dos versiones e informa:

```text
---MATCH results----------------------------------------
ASM: 15
OPT: 0 (should be 0)
--------------------------------------------------------

---KEEP results-----------------------------------------
ASM: 10
OPT: 10 (should be identical)
--------------------------------------------------------

peephole-reduce: SUCCESSFULLY PASSED UNIT TESTS
```

Las líneas `KEEP` son la mitad más valiosa. Una pasada que no hace nada no supera ninguna de las líneas `MATCH` y se nota enseguida; una pasada que hace demasiado solo se nota si alguien dejó escrito lo que debe dejar en paz.

**Las pruebas de regresión y de *lint*** son scripts, `testing/NAME/run.sh`, cada uno vigilando un problema corregido o una propiedad. Una propiedad se comprueba sobre todas las entradas de prueba en `-O1`, `-O2` y `-O3`: con la convención de llamada oficial, ninguna pasada puede hacer que una función escriba un registro que la entrada no guardaba ([capítulo 12](12-registers-instead-of-memory.es.md#de-quién-son-los-registros)).

```text
PASS: callee-save lint (249 runs)
```

**Las pruebas diferenciales** hacen la única pregunta que le importa a un juego: ¿se comporta el programa optimizado como el original? `testing/differential/run.py` compila un programa, lo optimiza, ejecuta ambos en v32sim y compara el resultado de las comprobaciones propias del programa y, con `STRICT=1`, toda la RAM. Acepta casos escritos a mano en C y en ensamblador, y programas aleatorios de una familia de generadores:

```sh
cd testing/differential
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" programs/*.c asm/fold_*.asm
mkdir -p work
for s in 1 2 3 4 5; do python3 gen.py $s work/g$s.c; done
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" work/g*.c
```

Cada una termina con totales. Para los cinco programas aleatorios:

```text
totals over the programs where every variant ran:
  -O0 (baseline)                                       cycles      7874963 ( +0.00%)  words      8135 ( +0.00%)
  -O2                                                  cycles      6960467 (-11.61%)  words      7639 ( -6.10%)
  -O3                                                  cycles      6535872 (-17.00%)  words      7981 ( -1.89%)
0 problem(s)
```

`fuzz.sh` hace esto con cientos de semillas. Un generador solo encuentra errores en formas que sabe escribir, y el README de la carpeta dice lo que estos no saben: la coma flotante, los puertos de la GPU y la SPU y las instrucciones de cadenas apenas se ejercitan.

## A la caza de una compilación errónea

Para mostrar el método en una ejecución real sin esperar a un error real, [`hunt.sh`](examples/ch20-inside/hunt.sh) fabrica uno. Copia el código fuente de v32opt y, en la copia, cambia una línea de `src/peephole/reduce.c`, de modo que la reducción de fuerza, que elimina una multiplicación por 1, también elimine una multiplicación por 3:

```c
} else if (imm == 1 || imm == 3) {      /* el error plantado */
```

> [!NOTE]
> Este error está plantado para el capítulo. No está en v32opt, y el script solo cambia su propia copia.

```sh
V32OPT_SRC=/path/to/v32opt sh hunt.sh
```

**La prueba unitaria lo habría atrapado.** Ejecutar `make` en `testing/peephole-reduce` de la copia da:

```text
---KEEP results-----------------------------------------
ASM: 10
OPT: 8 (should be identical)
--------------------------------------------------------
!!! FALSE POSITIVES: peephole-reduce triggering on invalid data
--------------------------------------------------------

---OPT TRIGGERED ON KEEP--------------------------------
<     IMUL R1, 3         ; KEEP(1) No reduction pattern
<     IMUL R2, 3         ; KEEP(7) No reduction
```

La mayoría de los errores reales no son tan complacientes, porque a nadie se le ocurrió escribir la línea `KEEP`. Así que haz como si la prueba unitaria no existiera.

**El banco de pruebas lo atrapa** en un programa aleatorio, y no dice más que algo es distinto:

```text
ok    g2.c           -O0 (baseline)                                       checks=1 cycles=1476686 words=1045
FAIL  g2.c           -O1                                                  checks=1 cycles=1463816 words=984  RAM differs from baseline
FAIL  g2.c           -O3                                                  checks=1 cycles=1433736 words=978  RAM differs from baseline
```

Ya falla en `-O1`, así que solo las pasadas de mirilla son sospechosas. **Desactiva una cada vez:**

```text
FAIL  g2.c           -O1 -fno-peephole-algebra                            checks=1 cycles=1463816 words=984  RAM differs from baseline
ok    g2.c           -O1 -fno-peephole-reduce                             checks=1 cycles=1463817 words=986
FAIL  g2.c           -O1 -fno-peephole-movs                               checks=1 cycles=1464611 words=990  RAM differs from baseline
```

**Después encuentra el cambio concreto.** [`bisect.sh`](examples/ch20-inside/bisect.sh) divide a la mitad el rango de `--trigger-max` hasta dar con el primer número con el que el programa falla, y conserva la salida de justo antes y justo después:

```text
-O1 makes 48 changes
  24: FAIL
  12: ok
  18: FAIL
  15: FAIL
  13: FAIL
first failing change: number 13
661c661
<   imul R1, 3
---
> ; [DEBUG peephole-reduce] imul R1, 3
```

Cinco ejecuciones, y 48 cambios se han convertido en una línea, con el nombre de la pasada escrito al lado. A partir de aquí es lectura corriente: abre `reduce.c`, busca dónde elimina un `IMUL` y pregúntate por qué se cuela un 3.

Dos cosas facilitan mucho una caza así:

- **Una entrada pequeña.** Prueba con menos funciones (`GEN_NF=2` para `gen.py`), o recorta un caso escrito a mano hasta la función que falla.
- **El primer cambio que falla no siempre es el culpable.** Una pasada puede hacer un cambio correcto por sí mismo que deja al descubierto un error en otra posterior, o al revés. La bisección da el primer N con el que el programa sale mal; lee el cambio antes de creértelo.

## Añadir o cambiar una pasada

Las pasadas existentes comparten un patrón que vale la pena conservar:

- **Demuestra, y después cambia.** Una pasada que no puede demostrar que un registro está muerto, o que dos direcciones son distintas, deja el código en paz. `reg_dead_from()` en `liveness.c` responde «muerto» solo cuando puede demostrarlo; `doc/liveness-audit.md` recoge los casos en que una vez no fue así.
- **Llama a `trigger_allowed()`** justo antes de confirmar cada cambio, nunca mientras solo estás mirando.
- **Deja rastro.** `insert_debug_comment()` o `remove_with_debug()` le dan a `-d` algo que mostrar.
- **Respeta lo que dijo el compilador.** Los accesos volátiles, los ámbitos de las etiquetas `.local`, los marcadores de código fuente y los registros de variables tienen que sobrevivir; las funciones auxiliares para ellos están en `hints.c`, `loops.c` y `srcmarks.c`.
- **Escribe primero los casos `KEEP`**, y después un caso diferencial que ejecute el código nuevo. Añade la batería al `Makefile` principal y a `CMakeLists.txt`.
- **Ejecuta `--check-src` y `--check-vars`** sobre un programa compilado con `-g` si la pasada mueve o copia instrucciones ([capítulo 19](19-debugging-optimized-code.es.md)).

Una pasada se activa y desactiva por su nombre en `args.c`, que es también donde se construyen los niveles `-O` y de donde saca `--help` su lista.

## Informar y contribuir

Un informe sobre el que se puede actuar tiene las partes enumeradas en el [capítulo 7](07-when-something-breaks.es.md#escribir-un-informe-de-error). Si has llegado hasta este capítulo, añade:

- el ensamblador de entrada (no solo el C): es lo que ve v32opt;
- `good.asm` y `bad.asm`, o las dos líneas en que difieren;
- la salida de `v32opt --version`.

Antes de informar, mira el archivo `ISSUES`. Enumera lo que se sabe y sigue abierto, incluidos los límites deliberados, donde v32opt es correcto pero deja velocidad sin aprovechar. El [capítulo 17](17-writing-assembly-for-the-optimizer.es.md) trata de cómo trabajar con ellos.

El proyecto está en [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt). Un cambio es bienvenido con su prueba: la entrada más corta que muestre el problema, como una carpeta `testing/NAME/` con un `run.sh`.

## Resumen

- Una ejecución es un bucle de pasadas locales hasta un punto fijo, después las pasadas globales y de bucles una vez, y después un bucle de limpieza.
- `trigger_allowed()` numera cada cambio, que es lo que hace posible la bisección.
- Cuando la promesa de una pista se rompe durante una ejecución, v32opt vuelve a empezar sin ella.
- Las pruebas unitarias dicen lo que una pasada cambia y conserva; los scripts de *lint* y de regresión vigilan propiedades; el banco de pruebas diferencial compara el comportamiento.
- De un programa que falla a una línea cambiada: el nivel, la pasada y después `--trigger-max`.

---

Anterior: [Depurar código optimizado](19-debugging-optimized-code.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Referencia rápida](21-quick-reference.es.md)

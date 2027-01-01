[English](04-the-optimized-twin.md) | **Español** | [Français](04-the-optimized-twin.fr.md)

# 4. El gemelo optimizado

> **Itinerario:** creador de juegos (y cualquiera que compile con un `Make.sh` generado). Necesitas un compilador o ensamblador de esta colección (v32as, v32cc o v32lua), las DevTools de Vircon32 y v32opt en el `PATH` ([capítulo 2](02-installing.es.md)). No hace falta leer ensamblador.

Si construyes tus juegos con el `Make.sh` o el `Make.bat` que escriben v32as, v32cc o v32lua, puede que ya estés usando v32opt sin haber escrito nunca su nombre. Cuando está instalado, esos scripts construyen cada cartucho dos veces: una tal como está escrito y otra pasando por el optimizador. Este capítulo construye el mismo juego, Pong, con las tres herramientas, examina el segundo cartucho que generan y muestra los interruptores que lo controlan: `NO_OPT`, `V32OPT` y `V32OPT_FLAGS`, en los scripts y en los Makefiles. (Los scripts y Makefiles de v32c++ se comportan igual).

## Contenido

- [Dos cartuchos de una compilación](#dos-cartuchos-de-una-compilación)
- [De qué está hecho el gemelo](#de-qué-está-hecho-el-gemelo)
- [Pong de tres maneras](#pong-de-tres-maneras)
- [¿Funciona?](#funciona)
- [Los tres interruptores](#los-tres-interruptores)
- [Cuando el optimizador falta o falla](#cuando-el-optimizador-falta-o-falla)
- [En un Makefile](#en-un-makefile)
- [Conservar ambos cartuchos](#conservar-ambos-cartuchos)
- [Resumen](#resumen)

## Dos cartuchos de una compilación

Toma el Pong de la [serie de v32cc](../v32cc/README.es.md) (su código fuente está en [`../v32cc/examples/pong/`](../v32cc/examples/pong/README.es.md)), compílalo de la forma habitual y ejecuta el script que escribió el compilador:

```text
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
pong.v32  pongOpt.v32
```

Nada en la pantalla menciona un optimizador, y sin embargo `bin/` contiene dos cartuchos. `pongOpt.v32` es el **gemelo optimizado**: el mismo programa, después de que v32opt reescribiera su ensamblador. Cárgalo en el emulador y la barra de título dice `pong [optimized]`, así que los dos no se pueden confundir en un menú ni en una captura de pantalla.

El gemelo solo se crea cuando el script encuentra v32opt. En una máquina sin él obtienes un único cartucho y una nota al principio de la salida, `note: v32opt not used -- skipping the optimized (Opt) build`; nada falla. Por eso tantos proyectos llevan un gemelo que sus autores nunca pidieron, y por eso esta parte de la serie empieza aquí.

## De qué está hecho el gemelo

Los compiladores escriben dos definiciones de cartucho, no una. Junto a `obj/pong.xml` hay un `obj/pongOpt.xml`, y la diferencia son dos líneas:

```text
$ diff obj/pong.xml obj/pongOpt.xml
3,4c3,4
<     <rom type="cartridge" title="pong" version="1.0" />
<     <binary path="pong.vbin" />
---
>     <rom type="cartridge" title="pong [optimized]" version="1.0" />
>     <binary path="pongOpt.vbin" />
```

El título recibe ` [optimized]`, el programa es `pongOpt.vbin`, y todo lo demás (texturas, sonidos, versión) se comparte: los recursos convertidos en `obj/` los usan ambos cartuchos y se convierten una sola vez. El script añade entonces tres pasos, cada uno junto a su equivalente normal:

| Compilación normal | Gemelo |
|---|---|
| compilar → `obj/pong.asm` | `v32opt -O3 obj/pong.asm -o obj/pongOpt.asm` |
| `obj/pong.asm` → ensamblar → `obj/pong.vbin` | `obj/pongOpt.asm` → ensamblar → `obj/pongOpt.vbin` |
| `packrom obj/pong.xml -o bin/pong.v32` | `packrom obj/pongOpt.xml -o bin/pongOpt.v32` |

Así que todo el trabajo del optimizador en una compilación es la primera línea de la columna de la derecha: leer un archivo de ensamblador y escribir otro. Todo lo que viene después es el mismo ensamblador y el mismo `packrom` que para el cartucho normal.

Dos detalles cambian de una herramienta a otra:

- **v32lua** añade `-L lua` (`v32opt -L lua -O3 ...`), que le dice a v32opt que el código viene de v32lua y activa las pasadas que conocen su entorno de ejecución (la salida actual de v32lua también lo dice en su primera línea: [capítulo 8](08-your-language.es.md#lua-con-v32lua)).
- **v32as** no le da a v32opt el código fuente tal como lo escribiste. v32opt no expande macros ni abre archivos `%include`, así que solo podría tratar cada llamada a una macro como código que no puede ver ([capítulo 17](17-writing-assembly-for-the-optimizer.es.md#macros-y-archivos-de-inclusión)); primero se expanden las macros, los archivos `%include` y los condicionales. Su script ejecuta `v32as -E -P --keep-locals` para escribir el programa preprocesado, `obj/pongPre.asm`, y optimiza ese. El cartucho normal se sigue ensamblando directamente desde `pong.asm`.

## Pong de tres maneras

Cada una de las tres series de lenguajes tiene un Pong. Construidos con sus propias herramientas y los scripts generados, estos son los tamaños del programa (el `.vbin`, que es lo que carga la consola; el cartucho `.v32` también contiene las texturas y los sonidos, que el optimizador no toca):

| Pong escrito en | `.vbin` normal | `.vbin` gemelo (`-O3`) | cambio |
|---|---|---|---|
| ensamblador (v32as, [`../v32as/examples/pong/`](../v32as/examples/pong/)) | 4464 bytes | 4468 bytes | +4 bytes |
| C (v32cc, [`../v32cc/examples/pong/`](../v32cc/examples/pong/README.es.md)) | 18972 bytes | 17412 bytes | −8,2 % |
| Lua (v32lua, [`../v32lua/examples/pong/`](../v32lua/examples/pong/)) | 71380 bytes | 67376 bytes | −5,6 % |

(Construidos con v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` y v32opt `20270101-release`. Un `.vbin` tiene una cabecera de 12 bytes, y cada instrucción ocupa 4 u 8 bytes).

Dos cosas de esa tabla merecen un momento, aunque nunca leas ensamblador:

- **La salida de un compilador encoge; el ensamblador escrito a mano apenas se mueve.** Un compilador escribe código de propósito general, con la misma preparación del marco, los mismos guardados y recargas, el mismo patrón para cada bucle, y eso es exactamente lo que el optimizador está hecho para reconocer y eliminar. Quien escribe ensamblador a mano normalmente ya ha hecho lo que haría v32opt. El Pong en ensamblador sale una palabra de instrucción *más grande*, y no es un fallo: con `-O3` v32opt reescribió dos bucles para que cada vuelta ejecute un salto menos, y la copia de la comprobación del bucle que eso necesita cuesta una palabra en cada uno. Un programa más grande que ejecuta menos instrucciones es el intercambio de `-O3` que describía el [capítulo 3](03-first-optimization.es.md#por-qué--o3-es-más-grande), y el [capítulo 5](05-choosing-a-level.es.md) lo sopesa.
- **El programa en Lua es sobre todo su entorno de ejecución.** Los cartuchos de v32lua llevan la biblioteca que implementa las tablas, las cadenas y el recolector de basura, y el gemelo lo optimiza todo. El porcentaje parece menor que para C, pero 4000 bytes son más que todo el Pong en ensamblador.

> [!NOTE]
> Los ejemplos se construyeron en copias de las carpetas de las series: `cp -r ../v32cc/examples/pong /tmp/pong-cc`, etcétera. El capítulo de cada Pong explica su compilación: [v32as](../v32as/README.es.md), [v32cc](../v32cc/README.es.md), [v32lua](../v32lua/README.es.md). El Pong en ensamblador incluye `../lib/`, así que copia `../v32as/examples/lib` a su lado.

## ¿Funciona?

Más pequeño solo es bueno si el juego sigue funcionando. La respuesta completa está en el [capítulo 6](06-is-it-still-my-game.es.md); la rápida es arrancar ambos cartuchos en v32sim y dejarlos funcionar. Aquí cada cartucho se ejecutó durante 900 fotogramas desde el encendido sin pulsar ningún botón (así que, sobre todo, la pantalla de título), dejando fuera de las estadísticas los primeros 250 fotogramas, el logotipo de la BIOS:

```sh
$ v32sim -r -q --fast --max-frames=900 --fixed-clock \
    --frame-stats=fs.csv --frame-stats-skip=250 bin/pong.v32 </dev/null
```

| Pong en | normal: CPU por fotograma (media) | gemelo: CPU por fotograma (media) |
|---|---|---|
| ensamblador | 0,58 % | 0,53 % |
| C | 1,69 % | 1,13 % |
| Lua | 1,81 % | 1,69 % |

(La columna de CPU es la parte de los 250.000 ciclos del fotograma que usó el programa; el [capítulo 13 de la serie de v32sim](../v32sim/13-performance.es.md) lee el resto del resumen).

Ambos cartuchos de cada pareja arrancaron, se ejecutaron durante 900 fotogramas y usaron menos CPU en el gemelo, incluido el de ensamblador, a pesar de su palabra adicional. Estas cifras salen de una pantalla de título en reposo, así que todavía no dicen nada de un peloteo con la pelota en juego; el [capítulo 5](05-choosing-a-level.es.md) mide los juegos bajo carga, con entrada guionizada, y el [capítulo 6](06-is-it-still-my-game.es.md) compara lo que dibuja cada cartucho.

> [!TIP]
> Sin `-B`, v32sim usa la ruta de la BIOS con la que se compiló. Si ves un error de «no BIOS», dale una: `-B /path/to/StandardBios.v32` (las DevTools oficiales la incluyen).

## Los tres interruptores

Tres variables de entorno controlan el gemelo. Las lee todo lo que pueden generar v32as, v32cc, v32c++ y v32lua: `Make.sh`, `Make.bat` y el Makefile:

| Variable | Valor por defecto | Efecto |
|---|---|---|
| `NO_OPT` | sin definir | Cualquier valor se salta el gemelo: un solo cartucho, aunque v32opt esté instalado. |
| `V32OPT` | `v32opt` | El optimizador que se ejecuta. Úsala para uno que no está en el `PATH`, como una copia que acabas de compilar. |
| `V32OPT_FLAGS` | `-O3` | Las opciones del optimizador. Los scripts de v32lua les añaden `-L lua` por su cuenta. |

En Linux y macOS, pon la variable delante del comando; dura solo para ese comando:

```sh
$ NO_OPT=1 ./Make.sh                                    # solo bin/pong.v32
$ V32OPT_FLAGS=-Os ./Make.sh                            # un gemelo más pequeño
$ V32OPT_FLAGS="-O2 -v" ./Make.sh                       # -O2, y que diga qué cambió
$ V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh          # un v32opt sin instalar
```

En el Símbolo del sistema de Windows, defínela primero con `set`; dura hasta que cierres la ventana:

```bat
> set V32OPT_FLAGS=-Os
> Make.bat
> set V32OPT_FLAGS=
```

`V32OPT_FLAGS` sustituye al valor por defecto en lugar de añadirse a él, así que `V32OPT_FLAGS=-v` significa «sin nivel», y el nivel por defecto del propio v32opt es `-O0`: el gemelo se construye, pero no se optimiza nada en él. Escribe el nivel siempre: `V32OPT_FLAGS="-O3 -v"`.

Esto es lo que el nivel les hace a los tres gemelos:

| `V32OPT_FLAGS` | gemelo en ensamblador | gemelo en C | gemelo en Lua |
|---|---|---|---|
| (cartucho normal) | 4464 | 18972 | 71380 |
| `-O1` | 4460 | 18320 | 66400 |
| `-O2` | 4460 | 17988 | 66168 |
| `-O3` (por defecto) | 4468 | 17412 | 67376 |
| `-Os` | 4460 | 17248 | 66364 |

(Bytes del `.vbin`, cada gemelo reconstruido con `V32OPT_FLAGS=LEVEL ./Make.sh`). El gemelo más pequeño nunca es el de `-O3`, y para el Pong en Lua `-O3` es incluso más grande que `-O1`. Es lo esperado: `-O3` gasta espacio donde ahorra tiempo. Cuál elegir, y cómo saber si el tiempo se ahorró de verdad, es el tema del [capítulo 5](05-choosing-a-level.es.md).

> [!NOTE]
> Estas tres variables son las mismas en los scripts de las cuatro herramientas desde v32cc, v32c++ y v32lua `20261204-dev`. Los scripts anteriores de v32cc, v32c++ y v32lua ejecutaban `v32opt -O3` (`v32opt -L lua -O3`) por su nombre e ignoraban `V32OPT` y `V32OPT_FLAGS`; los scripts anteriores de v32c++ y v32lua también ignoraban `NO_OPT`. Si una variable parece no hacer nada, actualiza el compilador y vuelve a compilar, para que reescriba el script.

## Cuando el optimizador falta o falla

El gemelo es un extra, así que los scripts nunca dejan que te cueste el cartucho normal. Los mensajes son los mismos en el `Make.sh`, el `Make.bat` y el Makefile de v32as, v32cc, v32c++ y v32lua:

| Mensaje | Cuándo |
|---|---|
| `note: v32opt not used -- skipping the optimized (Opt) build` | no se encuentra v32opt (o `V32OPT` nombra un programa que no está), o `NO_OPT` está definida |
| `warning: the source did not preprocess -- skipping the optimized (Opt) build` | solo v32as: falló su paso de preprocesado para el gemelo |
| `warning: v32opt failed -- skipping the optimized (Opt) build` | v32opt se ejecutó y devolvió un error |
| `warning: the optimized code did not assemble -- skipping the optimized (Opt) build` | el ensamblador rechazó la salida de v32opt |
| `warning: the optimized cartridge was not packed` | `packrom` falló con el gemelo |

**No está instalado, o `NO_OPT` está definida.** El gemelo se salta con la nota de una línea, y la compilación sale bien.

**Se ejecuta y falla.** Se imprime el aviso correspondiente, el gemelo se salta y se construye el cartucho normal. Con una opción mal escrita:

```text
$ V32OPT_FLAGS=--bogus ./Make.sh

Compile the C code
--------------------------
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Hasta v32cc `20261203-dev`, el script de v32cc se detenía aquí con `BUILD FAILED`, antes incluso de ensamblar el cartucho normal; lo mismo hacía el de v32c++ hasta `20261129-dev`. Antes de `20261205-dev` el texto variaba de una herramienta a otra: v32lua, por ejemplo, tenía mensajes propios).

> [!WARNING]
> **Un gemelo antiguo se borra.** Los scripts borran `bin/pongOpt.v32` antes de compilar, y otra vez si falla el empaquetado del nuevo, así que tras una compilación que se saltó el gemelo o en la que falló no hay ningún `...Opt.v32` en `bin/`, en lugar del cartucho de una versión *anterior* de tu juego. Los Makefiles generados hacen lo mismo: lo borran cuando no construyen gemelo (`make NO_OPT=1`, o sin v32opt) y antes de intentar crear uno nuevo. Los scripts y Makefiles generados antes de v32as, v32cc, v32c++ y v32lua `20261204-dev` dejaban el antiguo ahí: vuelve a compilar para obtener unos que lo borren.

Un aviso del gemelo es también el primer indicio de un error del optimizador. El [capítulo 7](07-when-something-breaks.es.md) trata de qué hacer a continuación; la versión corta es seguir compilando con `NO_OPT=1` o con un nivel más bajo hasta que lo sepas.

## En un Makefile

**Los Makefiles generados.** Las cuatro herramientas escriben un `Makefile` de GNU cuando se les pide con `--build-scripts=make` (o `=sh,bat,make`): [capítulo 5 de v32as](../v32as/05-build-pipeline.es.md#el-makefile-generado), [capítulo 4 de v32cc](../v32cc/04-the-build-pipeline.es.md#el-makefile-generado), [capítulo 4 de v32c++](../v32cxx/04-the-build-pipeline.es.md#el-makefile-generado), [capítulo 4 de v32lua](../v32lua/04-build-pipeline.es.md#el-makefile-generado). Lee las mismas tres variables, del entorno o de la línea de comandos de `make`. La parte del gemelo, del Makefile de v32cc para Pong:

```make
# the optimizer is optional: without v32opt in the PATH (or with NO_OPT set) only the regular cartridge is built;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT ?= v32opt
V32OPT_FLAGS ?= -O3
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo 1)
endif
ifneq ($(HAVE_OPT),1)
$(info note: v32opt not used -- skipping the optimized (Opt) build)
endif
```

Los pasos del gemelo son una sola receta, ejecutada en una sola shell, para que un paso que falla sea un aviso, como en `Make.sh`, y `make` siga saliendo bien con el cartucho normal:

```text
$ make V32OPT_FLAGS=--bogus
v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml -MD -MF obj/pong.d --no-build-scripts
v32as -c obj/pong.asm -o obj/pong.vbin
png2vircon assets/pong.png -o obj/pong.vtex
wav2vircon assets/hit.wav -o obj/hit.vsnd
wav2vircon assets/wall.wav -o obj/wall.vsnd
wav2vircon assets/point.wav -o obj/point.vsnd
wav2vircon assets/over.wav -o obj/over.vsnd
packrom obj/pong.xml -o bin/pong.v32
v32opt --bogus obj/pong.asm -o obj/pongOpt.asm
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build
```

(Hasta v32cc `20261204-dev`, el Makefile de v32cc se detenía ahí con un error). Como el gemelo fallido no se creó, el siguiente `make` lo vuelve a intentar.

`make` construye ambos cartuchos y `make NO_OPT=1` solo el normal. Una cosa que debes saber sobre `V32OPT_FLAGS`: make compara fechas de archivos, no opciones, así que un gemelo que está al día se queda tal como se construyó. Después de cambiar el nivel, empieza desde limpio: `make clean && make V32OPT_FLAGS=-Os`.

**Tu propio Makefile.** La regla es una línea, y vale la pena copiar las convenciones de arriba para que tu proyecto responda a los mismos interruptores que los de todos los demás:

```make
V32OPT       ?= v32opt
V32OPT_FLAGS ?= -O3

ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo yes)
endif

obj/$(GAME)Opt.asm: obj/$(GAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@
```

Para un proyecto en Lua escribe `$(V32OPT) -L lua $(V32OPT_FLAGS) -o $@ $<`: [`../v32lua/examples/hello-make/Makefile`](../v32lua/examples/hello-make/Makefile) es un ejemplo completo, que construye el gemelo solo cuando encuentra v32opt y no deja que un gemelo fallido haga fallar `make`. Para un proyecto en ensamblador, optimiza el archivo preprocesado como hace el script de v32as (`v32as -E -P --keep-locals -c game.asm -o obj/gamePre.asm`, y después v32opt sobre `obj/gamePre.asm`).

## Conservar ambos cartuchos

Los scripts crean el gemelo además del cartucho normal, nunca en su lugar, y ese es el comportamiento por defecto correcto. Conserva ambos, al menos hasta que hayas jugado al gemelo:

- **El cartucho normal es la referencia.** Cuando el gemelo se porta mal, el normal te dice si el error está en tu juego o en la optimización. El [capítulo 6](06-is-it-still-my-game.es.md) compara los dos.
- **Depura el normal.** El depurador puede seguir el código optimizado ([capítulo 19](19-debugging-optimized-code.es.md)), pero las variables solo están donde dice el código fuente en la compilación normal. El [capítulo de depuración de v32cc](../v32cc/17-debugging.es.md) compila con `NO_OPT=1` por esa razón.
- **Publica el gemelo cuando confíes en él.** El gemelo no es de segunda categoría en nada: funciona en la consola real, y el sufijo del título es la única diferencia visible. Para publicarlo con el título normal, copia `obj/pongOpt.xml`, quita ` [optimized]` del título de la copia y empaqueta con ella (`packrom obj/release.xml -o bin/pong-release.v32`): el XML generado se reescribe en cada compilación. O publica ambos y deja que los jugadores comparen.

## Resumen

- Cuando v32opt está instalado, los `Make.sh`, `Make.bat` y Makefiles generados por v32as, v32cc, v32c++ y v32lua construyen un segundo cartucho, `NAMEOpt.v32`, titulado `... [optimized]`, a partir de `NAMEOpt.asm`.
- El gemelo comparte los recursos del cartucho normal; solo cambia el programa. v32lua añade `-L lua`; v32as optimiza el código fuente preprocesado.
- La salida de un compilador encoge (Pong: −8 % para C, −6 % para Lua); el ensamblador escrito a mano apenas cambia, y `-O3` puede hacerlo un poco más grande a la vez que más rápido.
- `NO_OPT=1` se salta el gemelo, `V32OPT=PATH` elige el optimizador, `V32OPT_FLAGS="-Os"` sus opciones (por defecto `-O3`, dadas completas, nivel incluido).
- Un optimizador que falta o que falla es una nota o un aviso, nunca una compilación fallida del cartucho normal, tanto en los scripts como en los Makefiles generados. Ambos borran un gemelo antiguo, así que un gemelo en `bin/` tras una compilación correcta es el actual.

| Quieres | Haz |
|---|---|
| ningún gemelo esta vez | `NO_OPT=1 ./Make.sh` (`set NO_OPT=1` en Windows) |
| otro nivel | `V32OPT_FLAGS=-Os ./Make.sh` |
| ver lo que hizo v32opt | `V32OPT_FLAGS="-O3 -v" ./Make.sh` |
| un v32opt que no está instalado | `V32OPT=/path/to/v32opt ./Make.sh` |
| lo mismo con un Makefile generado | `make NO_OPT=1`; `make clean && make V32OPT_FLAGS=-Os` |
| asegurarte de que el gemelo está al día | nada: los scripts y los Makefiles generados borran uno antiguo |

Anterior: [Una primera optimización](03-first-optimization.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Elegir un nivel](05-choosing-a-level.es.md)

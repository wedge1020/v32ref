[English](18-quick-reference.md) | **Español** | [Français](18-quick-reference.fr.md)

# 18. Referencia rápida

Este capítulo reúne en unas pocas páginas todo lo que enseña la serie: las órdenes de sesión, las opciones de la línea de órdenes, los formatos, el entorno, los archivos y los estados de salida. Cada fila remite al capítulo que lo explica. Sigue a v32sim `20270101-release`. Para la referencia completa de la propia herramienta, consulta `v32sim --help`, `help COMMAND` en el prompt, `man v32sim` y la página [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md).

## Contenido

- [Arrancar v32sim](#arrancar-v32sim)
- [Órdenes de sesión](#órdenes-de-sesión)
- [Abreviaturas](#abreviaturas)
- [Ubicaciones, valores y formatos](#ubicaciones-valores-y-formatos)
- [Ajustes](#ajustes)
- [El mando](#el-mando)
- [Nombres de las estadísticas](#nombres-de-las-estadísticas)
- [Opciones de la línea de órdenes](#opciones-de-la-línea-de-órdenes)
- [Entorno](#entorno)
- [Archivos](#archivos)
- [Estados de salida](#estados-de-salida)
- [La caja de herramientas](#la-caja-de-herramientas)
- [Recetas](#recetas)

## Arrancar v32sim

```text
v32sim [OPTION]... [CARTFILE.v32]
```

| Forma de trabajo | Orden típica | Capítulo |
|---|---|---|
| una sesión de depuración | `v32sim bin/game.v32` (se detiene en la primera instrucción de la BIOS) | 3 |
| ejecutar y detenerse en un punto de ruptura | `v32sim -r -b main bin/game.v32` | 5 |
| un script | `v32sim -q -C session.cmd bin/game.v32` o `... < session.cmd` | 9 |
| una ejecución sin interfaz | `v32sim -r --fast --max-frames=600 -x bin/game.v32` | 9, 14 |
| un programa de texto en esta terminal | `v32sim --tty bin/shell.v32` (Ctrl-] para el depurador, Ctrl-\ para la velocidad) | 10 |

La BIOS es `-B FILE`; si no, `$V32BIOS`; si no, la StandardBios instalada; y si no, la StubBios incluida (capítulo 2). El primer fotograma del cartucho es el **fotograma 0 del cartucho**, después de que la BIOS le ceda el control; `--max-frames` y `run N` cuentan desde el encendido (capítulo 1).

## Órdenes de sesión

### Ejecutar y detenerse

| Orden | Qué hace | Capítulo |
|---|---|---|
| `step`, `next` | una instrucción (`next` pasa por encima de un `CALL`); por línea de código fuente en los modos de código fuente | 3, 7 |
| *(línea en blanco)* | repite el último `step`, `next` o `continue` | 3 |
| `continue` | reanuda hasta que algo detenga la ejecución | 3 |
| `run N` (`wait N`) | reanuda durante N fotogramas | 3 |
| `finish` | ejecuta hasta que vuelva la función actual | 7 |
| `until [LINE \| FILE:LINE]` | ejecuta hasta una línea de código fuente posterior (para salir de un bucle), o hasta esa línea | 7 |
| `until "TEXT" [timeout N] [rows N]` | ejecuta hasta que la consola de texto muestre TEXT (`^`, `$` lo anclan a una fila; 3600 fotogramas por defecto) | 5, 10 |
| `break [0xMEM \| LABEL \| FILE:LINE]` | pone un punto de ruptura, o los lista | 5 |
| `tbreak ...` | un punto de ruptura de un solo uso | 3 |
| `unbreak #` | elimina el punto de ruptura # | 5 |
| `watch[/d] LOC OP VALUE [LABEL]` | se detiene cuando la comparación *pasa a ser* cierta (por flanco; `/d` con signo) | 5 |
| `watchlist`, `unwatch # \| LABEL` | lista o elimina puntos de vigilancia | 5 |
| `ignore` | se salta la instrucción actual (también en una parada de `-e`) | 6, 8 |
| Ctrl-C | detiene una sesión en marcha y vuelve al prompt | 3 |
| `quit [N]` | sale, con estado de salida N | 3, 9 |

### Mirar

| Orden | Qué hace | Capítulo |
|---|---|---|
| `print[/F] LOC` | muestra un valor una vez | 4 |
| `x[/F] LOC [COUNT]` | COUNT palabras desde LOC, una por línea (`/D` decodifica instrucciones; un array de C se muestra entero) | 4 |
| `display[/F] LOC [LABEL]`, `undisplay #` | muestra LOC en cada parada | 4 |
| `label [0xMEM LABEL]`, `unlabel #` | lista o añade etiquetas | 4 |
| `backtrace` (`bt`) | las llamadas, con líneas de código fuente cuando se conocen | 7 |
| `frame \| up \| down [N]` | selecciona un marco de la pila | 7 |
| `locals [NAME]` | las variables locales del marco seleccionado | 7 |
| `list [FILE:LINE \| FUNC]` | el código fuente alrededor de una línea | 7 |
| `console [FILE]` | el texto con la fuente de la BIOS que hay en pantalla, como texto | 4, 11 |
| `inventory` | RAM, BIOS, cartucho y tarjeta de memoria, con sus texturas y sonidos | 4 |
| `mailbox [CHANNEL]` | el buzón v32dev de la tarjeta de memoria | 15 |
| `version`, `help [COMMAND]`, `?` | | 3 |

### Cambiar

| Orden | Qué hace | Capítulo |
|---|---|---|
| `set R3=5`, `set 0x20000010=-1`, `set GPU_ClearColor=0xFF000000` | un registro, una palabra de memoria, un puerto (cambiar `IP` es un salto) | 8 |
| `asm [@ADDR \| -x] INSTR` | ensambla una instrucción en memoria, o la ejecuta una vez (`-x`) | 8 |
| `replace IP:X IR:Y IV:Z` | parchea una palabra de instrucción | 8 |
| `save [FILE]`, `restore FILE` | el estado completo de la máquina | 8 |
| `load cart\|memc:FILE`, `unload bios\|cart\|memc` | cambia un componente | 8, 15 |
| `gamepad [#] [COMMAND]` | ve o pulsa los mandos ([abajo](#el-mando)) | 4, 10 |
| `kbd SUBCOMMAND`, `mouse SUBCOMMAND` | el teclado y el ratón de v32io | 10 |
| `dev SUBCOMMAND` | el host v32dev nativo: attach, detach, swap, format, info | 15 |
| `mark [NOTE]` | V32TRACE: divide el informe aquí | 16 |

### Comprobar y medir

| Orden | Qué hace | Capítulo |
|---|---|---|
| `expect[/d] LOC OP VALUE` | falla (estado de salida 1; con `-q` la ejecución termina) salvo que se cumpla | 9 |
| `expect console "TEXT" [rows N]` | falla salvo que la pantalla muestre TEXT ahora | 9, 11 |
| `expect stats NAME[.AGG] OP VALUE` | falla salvo que se cumpla una estadística del fotograma | 13 |
| `stats [show]` | los contadores del último fotograma, con media, p95 y máximo | 13 |
| `stats regions [N]` | las regiones a las que se cargaron más píxeles de la GPU | 13 |
| `stats reset \| on \| off`, `stats save FILE [json]` | | 13 |
| `profile` | el perfil de instrucciones (con `-p` o `set profile=true`) | 13 |
| `screenshot [FILE]` | la pantalla como PNG | 11 |
| `screengrid [ARGS]`, `highlight [ARGS]`, `noextra [on\|off]` | la cuadrícula y los contornos de regiones sobre las capturas | 11 |

Las líneas que empiezan por `#` son comentarios, en una sesión y en un archivo de órdenes.

## Abreviaturas

Funciona cualquier comienzo no ambiguo de una orden; cuando varias órdenes comparten las primeras letras, gana la primera de la tabla de `help`.

| Letra | Orden | | Letra | Orden |
|---|---|---|---|---|
| `b` | break | | `n` | next |
| `c` | continue | | `p` | print |
| `d` | display | | `q` | quit |
| `g` | gamepad | | `r` | **replace** (run es `ru`) |
| `h`, `?` | help | | `s` | step |
| `i` | ignore | | `w` | watch |
| `l` | label | | `x` | x |

Más largas: `se` set, `pro` profile, `in` inventory, `lo` load, `ru` run. En los scripts, escribe el nombre completo.

## Ubicaciones, valores y formatos

| Ubicación | Significa | Capítulo |
|---|---|---|
| `R0`–`R15`, `BP`, `SP`, `CR`, `SR`, `DR`, `IP`, `IR`, `IV`; `reg` | registros (`reg` = R0–R15) | 4 |
| `0x500`, `GPU_ClearColor` | un puerto de E/S: hexadecimal con **hasta 3 dígitos**, o su nombre | 4 |
| `0x20000010` | una palabra de memoria: hexadecimal con más dígitos; `ram:0x75` para una palabra baja de la RAM | 4 |
| `0xA-0xB` | un rango de palabras | 4 |
| `[...]` | la palabra en una ubicación; `[[SYMBOL]]` la palabra a la que apunta una variable puntero | 4 |
| `SYMBOL[+N]`, `&SYMBOL` | una etiqueta o global de C, su dirección | 4, 7 |
| `NAME.member.member` | un miembro de un struct (con tipos de depuración) | 7 |

Valores: `0xHEX`, `0bBINARY`, `0OCTAL`, `+/-SIGNED`, `UNSIGNED`, `F.LOAT`. Operadores de comparación (`watch`, `expect`): `=` `==` `!=` `<` `>` `<=` `>=`; sin signo de 32 bits salvo con `/d`.

| Formato | Muestra | | Formato | Muestra |
|---|---|---|---|---|
| `/X` | hexadecimal en mayúsculas (por defecto) | | `/d` | decimal con signo |
| `/x` | hexadecimal en minúsculas | | `/u` | decimal sin signo |
| `/b` | binario | | `/f` | float |
| `/o` | octal | | `/s` | cadena |
| `/B` | booleano (TRUE/FALSE) | | `/D` | instrucción decodificada |

## Ajustes

`set NAME=VALUE` (valores `true/false`, `on/off`, `yes/no`, `1/0`); `set` a secas los lista.

| Ajuste | Igual que la opción | Qué hace | Capítulo |
|---|---|---|---|
| `color` | `-c` | salida en color | 3 |
| `deref` | `-d` | muestra la dirección de una desreferencia | 4 |
| `profile` | `-p` | cuenta instrucciones para `profile` | 13 |
| `errorchk` | `-e` | se detiene *antes* de una instrucción que provocaría un error de la CPU | 6 |
| `verbose` | `-v` | la traza de instrucciones | 6 |
| `source` | `--source` | muestra la línea de código fuente en cada parada | 7 |
| `mode` | `-L` | `asm`, `src`, `C` o `lua`: qué código fuente se muestra y cómo avanzan `step` y `next` | 7, 16 |
| `debug` | `-D` | la salida de depuración del propio simulador | |

## El mando

| Orden | Qué hace |
|---|---|
| `gamepad` | muestra el estado de todos los mandos |
| `gamepad 1` | selecciona el mando 1 y lo muestra |
| `gamepad 0 connect`, `disconnect` | enchufa, desenchufa (**los mandos empiezan desenchufados**) |
| `gamepad 0 start`, `up`, `A`, ... | **alterna** un botón: una vez para pulsar, otra para soltar |

Un botón pulsado se lee como un número positivo de fotogramas mantenido, uno suelto como un número negativo. Desde la línea de órdenes, `--input='START@0-3,UP@30-80'` mantiene botones por fotograma del cartucho y conecta el mando por sí mismo (capítulo 10).

## Nombres de las estadísticas

Para `expect stats`, `stats save` y el JSON de `--frame-stats` (capítulo 13):

| Grupo | Nombres |
|---|---|
| GPU | `gpu.draws` `gpu.dropped` `gpu.clears` `gpu.pixels` `gpu.tex_switches` `gpu.region_switches` `gpu.regions` `gpu.region_defs` `gpu.scaled_draws` `gpu.rotated_draws` `gpu.color_changes` `gpu.blend_changes` |
| SPU | `spu.cmds` `spu.plays` `spu.assignments` `spu.param_writes` `spu.channels_playing` |
| bus | `bus.movs_words` `bus.sets_words` `bus.gamepad_reads` `bus.memcard_accesses` |
| CPU | `cpu.instructions` `cpu.cycles` |

Agregados (`NAME.AGG`): `last` (por defecto), `mean`, `min`, `max`, `p50`, `p95`, `p99`, `total`. `gpu.pixels` cuenta también los borrados (115.200 píxeles cada uno).

## Opciones de la línea de órdenes

### La sesión

| Opción | Qué hace | Capítulo |
|---|---|---|
| `-B FILE`, `--biosfile` | la BIOS | 2 |
| `-M FILE`, `--memcfile` | la tarjeta de memoria | 15 |
| `-C FILE`, `--command-file` | órdenes desde un archivo | 9 |
| `-r`, `--run` | empieza ejecutando, no paso a paso | 5 |
| `-b SPEC`, `--break` | un punto de ruptura (repetible): etiqueta, dirección hexadecimal o `FILE:LINE` | 5 |
| `-w OPCODE`, `--watch-for` | ejecuta hasta esa palabra de instrucción | 5 |
| `-E OFFSET`, `--entry-point`; `-S` | dónde empezar (`-S`: el inicio de la BIOS, el valor por defecto) | |
| `-e`, `-c`, `-d`, `-p`, `-v`, `-D` | consulta [Ajustes](#ajustes) | |
| `-q`, `--batch`, `--quiet` | para scripts: sin prompt, sin eco; stdout contiene solo lo que imprimen las órdenes | 9 |
| `-x`, `--exit-status` | el estado de salida dice cómo terminó el programa | 9 |
| `-V`, `-h` | versión, ayuda | 2 |

### Información de depuración y lenguajes

| Opción | Qué hace | Capítulo |
|---|---|---|
| `-n`, `--no-debug` | no lee archivos de depuración | 7 |
| `--debug-dir=DIR` | busca los archivos de depuración primero en DIR | 7 |
| `--cart-asm-debug`, `--cart-c-debug`, `--bios-asm-debug`, `--bios-c-debug` `=FILE` | indica un archivo de depuración | 7 |
| `--symbol-file=FILE` | más símbolos de datos | 7 |
| `--source`; `-L C\|lua\|src` | líneas de código fuente en cada parada; el modo de código fuente | 7, 16 |
| `--heap[=PROG.asm]` | el montón de v32lua al final de cada fotograma | 16 |
| `--v32trace=PREFIX` (y `--v32trace-meta`, `--v32trace-labels`, `--v32trace-norestart`) | V32TRACE (especificación 2.5) para un cartucho traducido | 16 |

### Ejecución desatendida

| Opción | Qué hace | Capítulo |
|---|---|---|
| `--max-frames=N` | se detiene tras N fotogramas (desde el encendido) | 9 |
| `--dump=N[@ADDR]` | imprime N palabras de RAM tras la ejecución (vale una etiqueta; `NAME` prueba también `global_NAME`; repetible) | 9 |
| `--expect-reach LABELS` | sale con 0 cuando se alcanza una; si no, `EXPECT MISSED` y 1 | 9, 12 |
| `--warn-halt`, `--halt-status=N` | lo indica al llegar a HLT; su estado de salida | 9 |
| `--fixed-clock[=Y,D,S]`, `--seed=N`, `--fixed-cycles` | fecha, RNG y contador de ciclos reproducibles | 9 |
| `--fixed-rng[=N]` | como `--seed=N` (1), y las semillas del propio programa pasan a ser N | 9 |
| `--dirty-ram[=WORD\|random]` | llena la RAM con WORD (`0xFFFFFFFF`) al arrancar el cartucho | 9 |
| `--host-math` | coma flotante y rotación como las hace este ordenador | 1, 17 |
| `--input=SCRIPT`, `--input2=SCRIPT`, `--input-port=N` | botones por fotograma del cartucho (`BUTTON[+BUTTON]@A-B,...` o `@FILE`) | 10 |
| `--v32kbd[=PORT]`, `--kbd-input=SOURCE`, `--kbd-sync` | el teclado de v32io (puerto 2 por defecto) | 10 |
| `--v32mouse[=PORT]` | el ratón de v32io (puerto 3 por defecto) | 10 |
| `--tty`, `--console-color=MODE`, `--cursor-color=COLOR` | modo de texto a pantalla completa | 10, 11 |
| `--console` | imprime la pantalla de texto al final | 11 |

### Capturas de pantalla

| Opción | Qué hace | Capítulo |
|---|---|---|
| `--screenshot-at=FRAMES` | después de estos fotogramas del cartucho (`N`, `A-B`, `A-B/STEP`, separados por comas) | 11 |
| `--screenshot-file=PAT` | nombres de archivo, `%d` el fotograma (por defecto `v32sim-shot-%05d.png`) | 11 |
| `--screengrid[=SPEC]`, `--highlight=T:R[:COLOR]`, `--noextra` | cuadrícula y contornos | 11 |

### Medir

| Opción | Qué hace | Capítulo |
|---|---|---|
| `--frame-stats=FILE` (`--stats`) | una fila CSV por fotograma y un resumen en stderr | 13 |
| `--stats-format=json` | lo mismo como JSON Lines | 13 |
| `--frame-stats-skip=N`, `--frame-stats-top=N` | deja fuera el logotipo de la BIOS; regiones en el resumen | 13 |
| `--profile-top=N`, `--profile-by=function` | las direcciones o funciones más activas en stderr | 13 |
| `--profile-out=FILE`, `--profile-format=text\|bin` | la cuenta de cada dirección | 13 |
| `--profile-event=KIND` | cuenta `instr`, `gpu-draw`, `gpu-portwrite`, `spu-write` o `cycles` | 13 |
| `--gpu-trace=FILE`, `--spu-trace=FILE`, `--trace-dump=FILE` | graba e imprime trazas de puertos | 16, 17 |
| `--audio=FILE` | el sonido de la ejecución como archivo WAV | 16 |
| `--time-breakdown`, `--frame-log=FILE` | en qué se va el tiempo del propio v32sim | 14 |

> [!TIP]
> Dale a las opciones de salida su archivo con `=`: `--frame-stats=out.csv`. Con un espacio, un nombre de archivo olvidado hace que la opción tome el siguiente argumento. Desde `20261204-dev`, v32sim se niega a escribir encima de un archivo de Vircon32 y se detiene con estado de salida 1 (capítulo 13).

### Velocidad

| Opción | Qué hace | Capítulo |
|---|---|---|
| `--fast` (`--frame-us=0`) | sin limitación a tiempo real | 14 |
| `--frame-us=N` | microsegundos por fotograma (16666) | 14 |
| `--turbo[=report]` | `--fast` más saltarse los bucles de espera ociosos y descartar una cola de la GPU llena | 14 |
| `--gpu-eager` | pinta cada orden de la GPU en el acto | 14 |

### La tarjeta de memoria y v32dev

| Opción | Qué hace | Capítulo |
|---|---|---|
| `--v32dev-host=N=SPEC` | atiende el canal N del buzón: `storage:FILE[,...]` o `serial:stdio\|echo\|tcp=PORT[,...]` | 15 |
| `--v32dev-host-force` | formatea por encima de otros datos | 15 |
| `--v32dev-doorbell[=MS]` | el protocolo del timbre (*doorbell*) | 15 |

## Entorno

| Variable | Se usa para | Capítulo |
|---|---|---|
| `V32BIOS` | la BIOS cuando no se indica `-B` (los scripts de herramientas también la leen) | 2, 17 |
| `V32_INPUT`, `V32_INPUT2` | scripts de mando cuando no se indican `--input`, `--input2` | 10 |
| `V32DEV_SERVER`, `V32DEV_CH0`..`V32DEV_CH3` | el servidor v32dev integrado y sus canales | 15 |
| `V32DEV_DISABLE` | sin buzón v32dev en la tarjeta | 15 |
| `NO_COLOR`, `COLORTERM`, `TERM` | lo que elige `--console-color=auto` | 11 |
| `V32SIM`, `V32SIM_FLAGS`, `V32TC`, `V32SIM_HOME` | los leen los scripts de `tools/` | 17 |

## Archivos

| Leídos | |
|---|---|
| `NAME.vbin.debug`, `NAME.asm.debug` | etiquetas y tabla de líneas: junto al cartucho, en `obj/`, `../obj/` o `--debug-dir` |
| `NAME.asm.sym`, `NAME.vbin.sym`, `NAME.asm` | símbolos de datos |
| `NAME.vbin.vars` | variables locales para `locals` |

| Escritos | |
|---|---|
| `v32sim.YYYYMMDD-HHMMSS.png`, `.sav` | nombres por defecto para `screenshot` y `save` |
| `v32sim-shot-NNNNN.png` | `--screenshot-at` |
| la tarjeta de memoria | al final de cada fotograma |
| `PREFIX.traps.txt`, `.blocks.txt`, `.trace.txt` | `--v32trace` |

## Estados de salida

| Estado | Significado | Capítulo |
|---|---|---|
| 0 | final normal: HLT, `quit`, fin de la entrada; con `-x`, el límite de fotogramas tras todas las capturas de `--screenshot-at` | 9 |
| 1 | falló una comprobación (`expect`, `until` agotó el tiempo, `EXPECT MISSED`), o un problema al arrancar: una opción incorrecta, un archivo `-C` que no se puede abrir, `--tty` sin terminal, una opción de salida que nombra un archivo de Vircon32 | 9, 13 |
| 2 | el límite de fotogramas (solo con `-x`) | 9 |
| 3 | un error de la CPU (solo con `-x`: la ejecución se detiene en lugar de entrar en el gestor de la BIOS) | 6, 9 |
| 4 | `--batch` no pudo analizar una orden, o falló una orden `dev` | 9, 15 |
| 5 | `--dump` no pudo imprimir lo que se pidió | 9 |
| 11, 12, 21 | al arrancar: un archivo de BIOS, cartucho o tarjeta no se puede abrir, no se puede leer o no es un archivo V32 | 2 |
| N | `quit N`; `--halt-status=N` al llegar a HLT | 9 |

## La caja de herramientas

En `tools/v32sim/` de una versión publicada (capítulo 17):

| Script | Qué hace |
|---|---|
| `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` | compila un cartucho con todos sus archivos de depuración, en cualquier lenguaje |
| `v32sim-selfcheck.sh [--oracle] CART...` | ejecuta cartuchos que se comprueban a sí mismos (`test_errors`) |
| `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` | lee una global tras N fotogramas |
| `v32sim-corpus.py [-F N] [-o CSV] [--shots DIR] CART...` | ejecuta muchos cartuchos: OK, HALT, CPU_ERROR, TRAP, TIMEOUT, SIM_ERROR |
| `v32sim-statdiff.py`, `v32sim-addrprof.py` | compara estadísticas de fotogramas; perfil por función |
| `v32sim-statediff.py` | compara dos estados guardados |
| `vprof2cmd.py`, `v32io-script.py` | convierte scripts de entrada |
| `v32sim-session.py`, `v32sim-golden.sh` | sesiones tecleadas contra un programa de texto, con pantallas de referencia |
| `oracle/build.sh COMPUTERSOFTWARE [OUT]` | compila las herramientas oráculo: `v32orun`, `refrun`, `v32shot`, `v32gpureplay`, `v32peek`, `v32prof`, ... |

## Recetas

| Para | Haz |
|---|---|
| encontrar dónde ocurrió un error de la CPU | `v32sim -r -x bin/game.v32`; luego `break 0xFAULT` da la línea (capítulo 6) |
| detenerse *antes* de él | `-e`, luego `ignore` para saltárselo (capítulo 6) |
| pillar una variable que toma un valor erróneo | `watch/d [hp] < 0` (capítulo 5) |
| probar un juego de forma desatendida | `-q -C test.cmd` con `gamepad`, `run`, `expect`, `quit` (capítulos 9, 12) |
| demostrar que se alcanza una etiqueta | `--expect-reach _game_over --max-frames=3000` (capítulo 12) |
| una imagen en el fotograma 120 del cartucho | `--screenshot-at=120` (capítulo 11) |
| lo que cuesta un fotograma | `--frame-stats=out.csv --frame-stats-skip=250` (capítulo 13) |
| una ejecución larga, rápido | `--turbo` (capítulo 14) |
| conservar una puntuación máxima entre ejecuciones | `-M card.memc` (capítulo 15) |
| comprobar v32sim contra la consola | las herramientas oráculo (capítulo 17) |

---

← [17. La caja de herramientas y el oráculo](17-the-toolbox-and-the-oracle.es.md) · [Índice](README.es.md)

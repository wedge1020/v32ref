[English](08-changing-the-machine.md) | **Español** | [Français](08-changing-the-machine.fr.md)

# 8. Modificar la máquina

Hasta ahora, los capítulos solo han mirado. Este cambia cosas: un registro, una palabra de RAM, un puerto, una instrucción del cartucho, todo el estado de la máquina de una vez. Se hace para probar una idea sin recompilar ("si esto comparara con 8, ¿desaparecería el error?"), para llevar al programa a un caso que se tarda en alcanzar jugando, para dejar atrás un fallo y ver qué viene después, o para volver atrás en el tiempo y probar otra vez.

Nada de esto cambia ningún archivo. El cartucho en disco se queda tal como lo construiste; cada cambio vive en la sesión y desaparece al salir. La única excepción es `save`, que escribe el estado en un archivo propio.

El programa es `bounce` del [capítulo 5](05-stopping-where-you-want.es.md), todavía con su error de la estela, y `average` del [capítulo 6](06-cpu-errors.es.md). Las sesiones están en [`examples/bounce/sessions/`](examples/bounce/sessions/) y [`examples/crash/sessions/`](examples/crash/sessions/). Las sesiones de `bounce` se ejecutan con `v32sim --fast bin/bounce.v32 < sessions/NAME.cmd` desde `examples/bounce`. Como antes, se omiten de las transcripciones las líneas de instrucción repetidas tras cada orden.

## Contenido

- [Registros, memoria y puertos: set](#registros-memoria-y-puertos-set)
- [Ejecutar una instrucción: asm -x](#ejecutar-una-instrucción-asm--x)
- [Parchear el cartucho: asm](#parchear-el-cartucho-asm)
- [El mismo parche como palabras: replace](#el-mismo-parche-como-palabras-replace)
- [Saltarse una instrucción: ignore](#saltarse-una-instrucción-ignore)
- [Volver atrás: save y restore](#volver-atrás-save-y-restore)
- [Comparar dos estados](#comparar-dos-estados)
- [Cargar y descargar cartuchos y tarjetas](#cargar-y-descargar-cartuchos-y-tarjetas)
- [Resumen](#resumen)

## Registros, memoria y puertos: set

`set` da un valor nuevo a un registro, a una palabra de RAM o a un puerto. [`sessions/set.cmd`](examples/bounce/sessions/set.cmd) ejecuta medio segundo y mueve la pelota:

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> set 0x00000000=500
v32sim> set 0x00000002=-5
v32sim> x/d 0x00000000 4
0x00000000/d: 500
0x00000001/d: 147
0x00000002/d: -5
0x00000003/d: 3
v32sim> run 1
v32sim> x/d 0x00000000 2
0x00000000/d: 495
0x00000001/d: 150
```

Las cuatro palabras son `BALL_X`, `BALL_Y`, `BALL_DX` y `BALL_DY`. La pelota está ahora en x 500 y se mueve hacia la izquierda, y un fotograma después el programa ha seguido desde ahí: x 495, y 150. Es la forma más rápida de llegar a un caso que tardarías mucho en alcanzar jugando: una pelota a un píxel del borde, una puntuación a un punto del récord, un temporizador a punto de agotarse.

El valor se puede escribir en cualquiera de los formatos del [capítulo 4](04-looking-at-the-machine.es.md#un-valor-varios-formatos): decimal con o sin signo, hexadecimal con `0x`, binario con `0b`, o un float como `1.5`, que se guarda como su patrón de bits. **No hay espacios alrededor del `=`.** La dirección sigue la regla de las tres cifras del capítulo 4: `0x00000000` es RAM, un número corto como `0x202` es un puerto.

Los registros funcionan igual:

```text
v32sim> set R4=0x00000007
v32sim> print R4
R4: 0x00000007
```

Los nombres son los de `print`: de `R0` a `R15`, `SP`, `BP`, `CR`, `SR`, `DR`, y también `IP`, `IR` e `IV` (más sobre `IP` al final de esta sección).

### Puertos, y un valor que no dura

Un puerto se fija por su nombre:

```text
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> set GPU_ClearColor=0xFF0000FF
v32sim> print GPU_ClearColor
0x202/X: 0xFF0000FF (GPU_ClearColor)
v32sim> run 1
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
```

El color de borrado fue rojo durante menos de un fotograma. `bounce`, como la mayoría de los programas, escribe él mismo `GPU_ClearColor` antes de cada borrado, así que el fotograma siguiente volvió a poner su propio valor. **Un cambio dura hasta que el programa vuelve a escribir en el mismo sitio.** Eso vale también para los registros y la RAM: fijar una variable que el programa recalcula en cada fotograma no tiene ningún efecto visible. Busca de dónde sale el valor y cambia eso, o parchea el código que lo escribe ([más abajo](#parchear-el-cartucho-asm)).

`set` no obedece las reglas de la máquina: escribe en un puerto que la CPU solo podría leer, y en una palabra de RAM sin ninguna de las comprobaciones del capítulo 6. Un valor que el hardware nunca podría contener puede hacer que el simulador haga algo que la consola nunca haría, así que limítate a valores que el propio programa podría haber puesto ahí.

### set IP es un salto

```text
v32sim> set IP=0x20000000
[20000000] 4E 00 00 00 MOV   R0,              0x00000064
[20000001] 00 00 00 64
```

La siguiente instrucción es ahora la primera del cartucho. La ejecución continúa desde ahí con los registros, la RAM y los puertos tal como están: esto no es un reinicio. El código de arranque del programa vuelve a ejecutarse sobre el estado que dejó atrás, lo que a veces es lo que quieres (volver a ejecutar la inicialización tras cambiar una constante que lee) y a veces no (la pila sigue conteniendo lo que tuviera). Para empezar de verdad desde cero, sal y vuelve a arrancar.

`set` sin argumentos lista los ajustes propios de v32sim (`errorchk`, `source`, `mode` y los demás de `help set`). Se fijan de la misma manera: `set errorchk=true` activa la comprobación `-e` del capítulo 6 en mitad de una sesión.

## Ejecutar una instrucción: asm -x

`asm -x` ensambla una instrucción y la ejecuta una vez, como si fuera la siguiente. La memoria no se toca, e IP no se mueve:

```text
v32sim> asm -x iadd R4, 3
[asm] executed 0x9A800000 0x00000003
v32sim> print/d R4
R4/d: 10
v32sim> asm -x mov R5, [0x00000000]
[asm] executed 0x4EA08000 0x00000000
v32sim> print/d R5
R5/d: 495
```

La instrucción se escribe como en un archivo de ensamblador: registros, números, etiquetas de los archivos de depuración, nombres de puertos y las constantes de la GPU y la SPU, así que `asm -x out GPU_Command, GPUCommand_ClearScreen` borra la pantalla. Lo que va tras `executed` es el código máquina, la palabra de instrucción y su valor inmediato.

`set` es más sencillo para un único valor. `asm -x` es para lo que `set` no puede expresar: un `out` con sus efectos secundarios (un `GPU_Command` dibuja, un `SPU_Command` reproduce), una operación con la aritmética propia de la CPU (`fdiv`, `sqrt`, `cif`) o un `push` que mueve SP como lo haría el programa.

## Parchear el cartucho: asm

El [capítulo 5](05-stopping-where-you-want.es.md#atrapar-la-escritura-incorrecta) encontró el error de `_record_trail`:

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; ¿pasada la última entrada?
```

Debería comparar con 8, y la estela escribe su 9.ª entrada encima del contador de rebotes. La corrección obvia es cambiar 9 por 8 y recompilar. Antes de recompilar, puedes hacer el mismo cambio en el cartucho en marcha y comprobar que esa es toda la historia. Sin dirección, `asm INSTRUCTION` sustituye la instrucción que hay en IP; con `@ADDRESS`, la que hay en esa dirección. [`sessions/fix.cmd`](examples/bounce/sessions/fix.cmd) lo parchea al encender, antes de que el cartucho se haya ejecutado:

```text
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

El cartucho es de solo lectura para el programa (escribir en él es el error 1 de la CPU, capítulo 6), pero no para v32sim. Ahora repite el punto de vigilancia del capítulo 5, que atrapó a la estela sobrescribiendo el contador en los primeros fotogramas:

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x00000001 vs 0x00000000)
[2000008B] 10 00 00 00 RET
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
v32sim> print/d bounces
bounces(0x00000014)/d: 1
v32sim> until "BOUNCES 1$"
[until] "BOUNCES 1$" appeared after 1 frames
v32sim> console

  BOUNCES 1
```

Ahora el contador cambia por primera vez en el fotograma 96, en `_count_bounce` (el `RET` de `0x2000008B` es su última instrucción), cuando la pelota toca de verdad el borde derecho, y pasa a 1. Eso es lo que esperaba el capítulo 5. El parche era toda la corrección, y ahora sí vale la pena cambiar el código fuente.

Para encontrar la dirección de una línea de código fuente, `break FILE:LINE` (o `break LINE` en el archivo actual) la imprime, y también `x/D` alrededor de una etiqueta: aquí `break bounce.asm:68` da `0x2000004D`.

Dos reglas para los parches con `asm`:

- **La instrucción nueva no puede ser más larga que la antigua.** Una instrucción con valor inmediato ocupa dos palabras; una sin él, una. Una instrucción de una palabra no puede convertirse en una de dos: sobrescribiría la instrucción siguiente. Una sustitución más corta se rellena con `MOV R0, R0`, que no hace nada.
- **El parche está solo en memoria.** El archivo en disco no cambia, y el parche desaparece al terminar la sesión. Un parche en la IP actual tiene efecto inmediato: el siguiente `step` ejecuta la instrucción nueva.

## El mismo parche como palabras: replace

`replace` es la forma de bajo nivel de lo mismo: escribe las propias palabras, como hacía un cartucho de trucos de una consola antigua. `IP:` elige la dirección de la instrucción (la IP actual si se omite), `IR:` escribe la palabra de instrucción e `IV:` la palabra inmediata que la sigue. [`sessions/replace.cmd`](examples/bounce/sessions/replace.cmd) cambia solo el inmediato:

```text
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000009
v32sim> replace IP:0x2000004D IV:0x00000008
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

`IP:` es la dirección de la **palabra de instrucción**, `0x2000004D`, aunque solo cambie el inmediato: `IV:` escribe la palabra que la sigue. `replace` no contesta nada, así que compruébalo con `x`. Usa `asm` cuando sepas qué instrucción quieres; usa `replace` cuando ya tengas las palabras, de un listado, de otra compilación o de un parche calculado por un script.

## Saltarse una instrucción: ignore

`ignore` se salta la instrucción que está a punto de ejecutarse y luego continúa, como haría `continue`. Su uso principal es la instrucción ante la que `-e` acaba de detenerse (capítulo 6): sabes que va a fallar y quieres ver qué hace el programa después. [`sessions/ignore.cmd`](examples/crash/sessions/ignore.cmd) ejecuta `average` con `-e`:

```sh
$ cd examples/crash
$ v32sim -e --fast bin/average.v32 < sessions/ignore.cmd
```

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> ignore
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
```

Se saltó el `idiv`, el programa siguió adelante y, la siguiente vez que volvió a `_show_average`, en el fotograma siguiente, se detuvo ante la misma división. `ignore` salta una sola vez. Cuando la instrucción que falla está dentro de un bucle, cambia en su lugar lo que la hace fallar:

```text
v32sim> print/d R1
R1/d: 0
v32sim> set R1=3
v32sim> step
[2000001B] 4E 00 00 00 MOV   R0,              0x00000014
[2000001C] 00 00 00 14
v32sim> print/d R2
R2/d: 0
```

Con un divisor de 3, el `idiv` se ejecuta y el programa sigue. (La marca `[!]DIVISION[!]` se queda en el prompt tras el `set`: se calculó al dibujar el prompt, antes de que cambiara el divisor). R2 vale 0 porque todavía no se había contado ningún fotograma por golpe: 0 entre 3.

Una instrucción saltada deja su trabajo sin hacer. Un `idiv` saltado deja en R2 el dividendo, un `pop` saltado deja la pila una palabra más profunda, un `call` saltado nunca llama. El programa tras un `ignore` es un programa que la consola nunca ejecutaría, así que toma lo que hace como una pista, no como un hecho. (Antes de v32sim `20261203-dev`, `ignore` en una parada de `-e` seguía yendo al manejador de errores; consulta el [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md)).

## Volver atrás: save y restore

`save FILE` escribe todo el estado de la máquina en un archivo: los registros, la RAM, los puertos, la GPU (incluidos el framebuffer y los ajustes de texturas), la SPU, los temporizadores y los mandos. `restore FILE` lo vuelve a poner todo. [`sessions/save.cmd`](examples/bounce/sessions/save.cmd):

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at30.sav
[save] wrote at30.sav
v32sim> run 60
v32sim> x/d 0x00000000 4
0x00000000/d: 545
0x00000001/d: 327
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at90.sav
[save] wrote at90.sav
v32sim> restore at30.sav
[restore] state restored from at30.sav
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> print/d TIM_FrameCounter
0x002/d: 31 (TIM_FrameCounter)
```

Tras `restore`, la pelota vuelve a estar donde estaba en el fotograma 31, y todo lo demás también. Sin nombre, `save` elige uno con la fecha y la hora (`v32sim.DATESTAMP.sav`).

Dos formas de usarlo:

- **Probar, volver atrás, probar otra vez.** Guarda justo antes del momento interesante y luego experimenta: un `set`, un parche, otro botón. Cuando el experimento haya estropeado el estado, haz `restore` y prueba el siguiente, sin tener que ejecutar los minutos que costó llegar ahí.
- **Guardar un momento para más tarde.** Un archivo de estado se puede restaurar en otra sesión, así que un error alcanzado una vez con una ejecución larga o a mano se puede pasar a un script, o a otra persona, como un archivo.

**Restaura un estado con la misma BIOS y el mismo cartucho cargados** que cuando se guardó (y la misma tarjeta de memoria, si la hay). Un estado guardado antes de recompilar no encaja con el cartucho nuevo, porque las direcciones se han movido. Los puntos de ruptura, los puntos de vigilancia, las etiquetas y los ajustes pertenecen a la sesión, no a la máquina, y tampoco están en el archivo.

## Comparar dos estados

El script `tools/v32sim-statediff.py` (instalado con v32sim, consulta el [capítulo 2](02-installing.es.md#opción-b-compilar-desde-el-código-fuente); Python 3) compara dos archivos de estado y lista lo que difiere:

```text
$ python3 v32sim-statediff.py at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
PORT TIM_CurrentTime: 0x0000B8AF != 0x0000B8B0 (47279 != 47280)
PORT TIM_FrameCounter: 0x0000001F != 0x0000005B (31 != 91)
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
RAM 0x003FFFE8..0x003FFFE9 (2 words): 00000032,00000033 != 00000035,00000030
RAM 0x003FFFED: 0x000000E6 != 0x000001F4
FRAMEBUFFER 1321 of 230400 pixels differ
8 difference(s)
```

Sesenta fotogramas cambiaron la posición de la pelota, la estela (de `0x04` a `0x13`), el contador de rebotes y la posición de la estela que lo sigue, un registro, el contador de fotogramas y el reloj, unas pocas palabras de pila en lo alto de la RAM y 1321 píxeles. Las series de palabras de RAM cambiadas se agrupan, con los primeros valores de cada lado.

Las opciones lo acotan:

```text
$ python3 v32sim-statediff.py --ignore framebuffer \
      --ignore-port TIM_CurrentTime,TIM_FrameCounter --ram-range 0-15 at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
3 difference(s)
```

`--ignore` deja fuera secciones enteras (`header`, `reg`, `port`, `ram`, `card`, `gpu-regions`, `framebuffer`, `spu`, `gamepad`, `devhost`), `--ignore-port` puertos sueltos, y `--ram-range LO-HI` (en hexadecimal) compara solo una parte de la RAM. El código de salida es 0 cuando los estados son iguales y 1 cuando difieren, y `--quiet` no imprime nada, así que un script puede usarlo como prueba: dos compilaciones que deberían comportarse igual, ejecutadas hasta el mismo fotograma y guardadas, no deberían dar ninguna diferencia. El capítulo 12 lo pone en práctica.

## Cargar y descargar cartuchos y tarjetas

`load` sustituye por un archivo lo que hay en una de las páginas de memoria, y `unload` la vacía:

```text
load cart:FILE.v32      unload cart
load memc:FILE.memc     unload memc
load bios:FILE.v32      unload bios
```

Los registros y la RAM no se tocan, y la ejecución continúa allí donde esté IP.

**La tarjeta de memoria** es el uso principal: sacar la tarjeta y meter otra con el juego en marcha, para comprobar que se da cuenta, o para darle una tarjeta con una partida guardada de otra ejecución. El [capítulo 15](15-the-memory-card-and-v32dev.es.md#cambiar-la-tarjeta-con-un-juego-en-marcha) lo hace con la puntuación máxima de Snake.

**El cartucho** se puede volver a cargar para deshacer parches. [`sessions/reload.cmd`](examples/bounce/sessions/reload.cmd):

```text
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
v32sim> load cart:bin/bounce.v32
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
```

También es posible cargar un cartucho *distinto* bajo un programa en marcha, después de recompilar por ejemplo, pero el estado del programa pertenece al antiguo. Salvo que la nueva compilación solo haya cambiado código sin mover nada, haz después `set IP=0x20000000`, o mejor, empieza una sesión nueva. La BIOS se puede cambiar de la misma manera; rara vez hay motivo para hacerlo.

## Resumen

| Para cambiar... | Usa |
|---|---|
| un registro | `set R4=7` (también `SP`, `BP`, `CR`, `SR`, `DR`) |
| una palabra de RAM | `set 0x00000014=0` |
| un puerto | `set GPU_ClearColor=0xFF0000FF` (dura hasta que el programa lo escribe) |
| adónde va a continuación el programa | `set IP=ADDRESS` (un salto, no un reinicio) |
| un ajuste de v32sim | `set errorchk=true`; `set` a secas los lista |
| cualquier cosa que pueda hacer una instrucción | `asm -x INSTRUCTION` (la ejecuta una vez, sin cambiar la memoria) |
| una instrucción del cartucho | `asm INSTRUCTION` en IP, `asm @ADDRESS INSTRUCTION` (no más larga que la antigua) |
| palabras de instrucción | `replace IP:ADDRESS IR:WORD IV:WORD` (IP es la dirección de la instrucción) |
| más allá de una instrucción | `ignore` (se la salta una vez y continúa) |
| de vuelta a un momento anterior | `save FILE` y luego `restore FILE` (mismo cartucho, BIOS y tarjeta) |
| en qué difieren dos momentos | `v32sim-statediff.py A.sav B.sav` |
| el cartucho o la tarjeta | `load cart:FILE`, `load memc:FILE`, `unload ...` |

Cada cambio de este capítulo vive en la sesión. Cuando un experimento funcione, haz el mismo cambio en el código fuente y recompila.

---

← [7. Depuración a nivel de código fuente](07-source-level-debugging.es.md) · [Índice](README.es.md) · [9. Scripts y modo por lotes](09-scripts-and-batch-mode.es.md) →

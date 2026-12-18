[English](06-cpu-errors.md) | **Español** | [Français](06-cpu-errors.fr.md)

# 6. Errores de la CPU

Hay errores que la CPU de Vircon32 no deja pasar: dividir entre cero, escribir donde no se puede escribir, sacar la pila por debajo del fondo de la RAM. Detiene el programa y cede el control a la BIOS, que muestra una pantalla de error y se detiene. En la consola, esa pantalla es todo lo que obtienes. En v32sim obtienes además la máquina tal como estaba, un prompt para examinarla, una forma de detenerte *antes* del error y una forma de que los scripts se enteren.

Este capítulo muestra un programa que falla, lee lo que deja atrás la CPU, sigue el error desde la pantalla hasta una línea de código fuente y después cubre las tres opciones que cambian cómo trata v32sim los errores: `-e`, `-x` y `--console`. Los programas están en [`examples/crash/`](examples/crash/), tres cartuchos pequeños con un error cada uno, y sus sesiones en [`examples/crash/sessions/`](examples/crash/sessions/). Construye cada uno como de costumbre:

```sh
$ cd examples/crash
$ v32as -g --build-scripts -o obj/average.vbin average.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

y lo mismo para `deep.asm` y `poke.asm` (cada compilación reescribe `Make.sh` para su propio programa).

## Contenido

- [Los once errores](#los-once-errores)
- [Qué ocurre, paso a paso](#qué-ocurre-paso-a-paso)
- [Una división entre cero](#una-división-entre-cero)
- [Cómo leer R0 a R3](#cómo-leer-r0-a-r3)
- [De vuelta a la línea de código fuente](#de-vuelta-a-la-línea-de-código-fuente)
- [La pantalla de error y la línea V32ERR](#la-pantalla-de-error-y-la-línea-v32err)
- [Verlo venir: -e](#verlo-venir--e)
- [Un desbordamiento de pila: atrápalo pronto](#un-desbordamiento-de-pila-atrápalo-pronto)
- [Una escritura en el cartucho](#una-escritura-en-el-cartucho)
- [En scripts: -x y --console](#en-scripts--x-y---console)
- [Resumen](#resumen)

## Los once errores

La CPU tiene once errores, numerados del 0 al 10. El número es lo primero que verás:

| Código | Nombre | Causa típica |
|---|---|---|
| 0 | lectura de memoria | leer una dirección fuera de la RAM, la BIOS, el cartucho y la tarjeta, o más allá del final de una de ellas; **un salto a una dirección así** (la CPU lee la instrucción que hay ahí) |
| 1 | escritura de memoria | escribir en la BIOS o en el cartucho (ambos de solo lectura), o fuera de la memoria |
| 2 | lectura de puerto | `in` de un puerto que solo se puede escribir (`GPU_Command`, `SPU_Command`, ...) |
| 3 | escritura de puerto | `out` a un puerto que solo se puede leer (`GPU_RemainingPixels`, los puertos `INP_`, ...) |
| 4 | desbordamiento de pila | un `push` o un `call` con la pila ya en el fondo de la RAM: recursión desbocada |
| 5 | subdesbordamiento de pila | un `pop` o un `ret` sin nada en la pila: un `pop` de más, un `ret` desde código al que se llegó con un salto |
| 6 | división | `idiv`, `imod`, `fdiv` o `fmod` entre cero: una división de coma flotante entre cero también es un error, no infinito |
| 7 | arcocoseno | `acos` de un valor fuera de -1 a 1 |
| 8 | arcotangente | `atan2` con los dos operandos a 0 |
| 9 | logaritmo | `log` de 0 o de un número negativo |
| 10 | potencia | `pow` de una base negativa con un exponente no entero |

La [referencia de ensamblador](../asmref.es.md#códigos-de-error-de-la-cpu) da la regla exacta de cada uno. Un programa en C, C++ o Lua falla de la misma manera: la salida de su compilador es código de Vircon32, y un puntero nulo, una división entera entre cero o un desbordamiento de pila en él es uno de estos once.

## Qué ocurre, paso a paso

Cuando una instrucción falla, la CPU:

1. deja la instrucción sin terminar: no se escribe nada de lo que habría escrito;
2. pone el código de error en **R0**, la dirección de la instrucción que sigue a la que falla en **R1**, la palabra de la instrucción que falla en **R2** y el valor inmediato en **R3**;
3. restablece **SP** y **BP** a lo alto de la RAM, `0x003FFFFF`, así que la pila se pierde;
4. salta a la dirección `0x10000000`, el manejador de errores de la BIOS.

El manejador dibuja entonces la pantalla de error y se detiene. De R4 a R13 y toda la RAM (salvo las pocas palabras más altas) quedan tal como los tenía el programa.

## Una división entre cero

[`average.asm`](examples/crash/average.asm) muestra "fotogramas por rebote" de una pelota que todavía no ha rebotado:

```asm
_show_average:
    CLEAR COLOR_DARKBLUE
    mov   R2, [VAR_FRAMES]
    mov   R1, [VAR_HITS]
    idiv  R2, R1                ; fotogramas por golpe
```

`VAR_HITS` empieza en 0. Arranca una sesión y haz `continue` ([`sessions/average.cmd`](examples/crash/sessions/average.cmd); como en el capítulo 4, se omiten las líneas de instrucción repetidas tras la primera parada):

```text
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

No hay ningún mensaje. El programa se detuvo por sí solo, y la siguiente instrucción es el `jmp __error_handler` de la BIOS en `0x10000000`: **esta dirección es la señal de un error de la CPU.** v32sim se detiene ahí para que puedas examinar la máquina antes de que el manejador cambie nada. Un `continue` ejecutaría el manejador, que termina en `HLT`, y con él la sesión.

## Cómo leer R0 a R3

```text
v32sim> print R0
R0: 0x00000006
v32sim> print R1
R1: 0x2000001B
v32sim> print R2
R2: 0xA4420000
v32sim> print/D R2
R2/D: IDIV R2, R1
v32sim> print R3
R3: 0x00000001
v32sim> print SP
R15(SP): 0x003FFFFF
```

- **R0 = 6**: un error de división, según la tabla.
- **R1 = `0x2000001B`**: la dirección de la siguiente instrucción. La que falla está justo antes: una palabra antes si no tiene valor inmediato, dos si lo tiene.
- **R2** es la palabra de instrucción, y `print/D` la decodifica: `IDIV R2, R1`. Así es también como se sabe si tiene inmediato. `IDIV R2, R1` no lo tiene (el `0x00000001` de R3 es un resto de una instrucción anterior), así que la instrucción que falla está en `0x2000001A`.
- **SP** se ha restablecido: lo que hubiera en la pila ha desaparecido. Tras un error no se puede obtener un backtrace. Si necesitas las llamadas que llevaron hasta ahí, detente antes ([más abajo](#un-desbordamiento-de-pila-atrápalo-pronto)).

Los registros que contenían los valores del programa son R4 a R13. Los propios operandos de la división estaban en R1 y R2, que la CPU acaba de sobrescribir. Para verlos, detente *antes* del error con `-e` ([más abajo](#verlo-venir--e)).

## De vuelta a la línea de código fuente

Una dirección no es una línea de código fuente. `break` la traduce. Pone un punto de ruptura, que no hace ningún daño, y dice dónde está:

```text
v32sim> break 0x2000001A
[break] 0x2000001A (average.asm:28 in _show_average)
```

La línea 28 de `average.asm`, en `_show_average`: el `idiv`. Esto funciona con cualquier dirección de cualquier pantalla de error, incluida la de la consola, siempre que v32sim tenga los archivos de depuración del cartucho. (`break ADDRESS` informa de la línea desde v32sim `20261203-dev`. Con una versión anterior, pon el punto de ruptura y lista los puntos de ruptura con `break`).

## La pantalla de error y la línea V32ERR

El resto de la sesión ejecuta el manejador y lee la pantalla:

```text
v32sim> until "V32ERR"
[until] "V32ERR" appeared after 1 frames
[1000027F] 00 00 00 00 HLT
v32sim> console

  ERROR: DIVISION BY ZERO

  Program attempted to perform a division or
  modulus operation where the divisor was zero.

  Fault address       0x2000001A
  Next IP             0x2000001B
  Instruction         0xA4420000
  Immediate value     0x00000001

  R4  0x00000000                  R9  0x00000000
  R5  0x00000000                  R10 0x00000000
  R6  0x00000000                  R11 0x00000000
  R7  0x00000000                  R12 0x00000000
  R8  0x00000000                  R13 0x00000000

  V32ERR 0x00000006 0x2000001A 0xA4420000 0x00000001
```

`until` se detuvo al final del fotograma en el que el manejador dibujó la pantalla, justo antes de su `HLT`. La pantalla es la de StubBios, y tiene este aspecto:

![La pantalla de error de StubBios para la división entre cero](images/ch06-average-error.png)

El título y la descripción son los de la StandardBios de la consola. StubBios añade la **dirección del fallo** (calculada a partir de R1 y de la instrucción, como arriba, para que no tengas que hacerlo tú), R4 a R13 y la última línea, que es para los scripts:

```text
V32ERR <code> <fault address> <instruction> <immediate>
```

También escribe los mismos datos en un registro en lo alto de la RAM, que empieza con la palabra mágica `0x45323356` ("V32E"):

```text
v32sim> x/X 0x003FFFE0 6
0x003FFFE0/X: 0x45323356
0x003FFFE1/X: 0x00000006
0x003FFFE2/X: 0x2000001A
0x003FFFE3/X: 0x2000001B
0x003FFFE4/X: 0xA4420000
0x003FFFE5/X: 0x00000001
```

El registro sigue con R4 a R13, los contadores de fotogramas y de ciclos cuando ocurrió el error y una cuenta de errores (un segundo error dentro del manejador es un *doble fallo*). La disposición está en el [`bios/README.md`](https://github.com/wedge1020/v32sim/blob/main/bios/README.md) de v32sim. Solo se escriben las palabras del registro, de `0x003FFFDF` a `0x003FFFFF`; el resto de la RAM queda como lo dejó el programa.

Con StandardBios (`-B` con su ruta, o instalada donde v32sim la encuentra), el manejador es el de la propia consola: no hay línea `V32ERR` ni registro. Todo lo anterior al manejador (la parada en `0x10000000`, R0 a R3, `-e`, `-x`) pertenece a la CPU y funciona con cualquier BIOS.

## Verlo venir: -e

`-e` (`--errorcheck`, o `set errorchk=true` en una sesión) hace que v32sim compruebe cada instrucción *antes* de ejecutarla y se detenga si fuera a fallar. [`sessions/errorchk.cmd`](examples/crash/sessions/errorchk.cmd), ejecutado como `v32sim -e bin/average.v32`:

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> print/d R1
R1/d: 0
v32sim> step
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

La parada está en el propio `idiv`, con su error marcado `[!]DIVISION[!]` y con todos los registros como estaban: el divisor en R1 es 0. El siguiente `step` o `continue` ejecuta la instrucción, y el error ocurre como antes.

Comprobar cada instrucción cuesta un poco de velocidad. Actívalo mientras persigues un error y déjalo desactivado el resto del tiempo.

> [!NOTE]
> Antes de v32sim `20261203-dev`, `-e` solo se detenía durante una traza de instrucciones con `-v`, y un `continue` normal llegaba al error. Si tienes una versión anterior, actualízala.

## Un desbordamiento de pila: atrápalo pronto

[`deep.asm`](examples/crash/deep.asm) suma 1 + 2 + ... + 10 con una rutina recursiva, y calcula *n - 1* en el registro equivocado:

```asm
_sum:
    push  R0
    mov   R1, R0
    ieq   R1, 0                 ; ¿n == 0?
    jt    R1, _sum_zero
    mov   R1, R0
    isub  R1, 1                 ; ERROR: n - 1 va a R1, pero _sum recibe n en R0
    call  _sum                  ; R1 = suma hasta n - 1
```

Cada llamada vuelve a recibir n = 10, y la recursión continúa hasta que la pila, de 4 millones de palabras, ha llenado la RAM. Ejecútalo y obtendrás el error 4, `STACK OVERFLOW`, con SP restablecido: las pruebas han desaparecido. Un desbordamiento de pila se atrapa mejor cuando empieza, con el punto de vigilancia del [capítulo 5](05-stopping-where-you-want.es.md#vigilar-un-puerto-o-un-registro). Ninguna versión sensata de este programa usa 256 palabras de pila. [`sessions/deep.cmd`](examples/crash/sessions/deep.cmd):

```text
v32sim> watch SP < 0x003FFF00 deep
Watchpoint set: SP < 0x003FFF00 (deep)
v32sim> continue
[wpoint] triggered: deep SP < 0x003FFF00 (current: 0x003FFEFF vs 0x003FFF00)
[20000012] 54 00 00 00 PUSH  R0
v32sim> print/d R0
R0/d: 10
v32sim> print [SP]
[R15(SP)>0x003FFEFF]: 0x2000001D
v32sim> x/X 0x003FFEFF 6
0x003FFEFF/X: 0x2000001D
0x003FFF00/X: 0x0000000A
0x003FFF01/X: 0x2000001D
0x003FFF02/X: 0x0000000A
0x003FFF03/X: 0x2000001D
0x003FFF04/X: 0x0000000A
```

La pila cuenta la historia: las mismas dos palabras una y otra vez. `0x2000001D` es la dirección de retorno del `call _sum` recursivo, y `0x0000000A` es el `R0` que apiló cada nivel, siempre 10. El argumento nunca baja. Sin el punto de vigilancia:

```text
v32sim> unwatch deep
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
v32sim> print/d R0
R0/d: 4
v32sim> print SP
R15(SP): 0x003FFFFF
```

Error 4, un desbordamiento de pila, con una pila vacía como única prueba.

## Una escritura en el cartucho

[`poke.asm`](examples/crash/poke.asm) guarda una puntuación máxima en el cartucho, como constante, e intenta actualizarla:

```asm
    mov   [_best_score], R0      ; ERROR: _best_score está en la ROM del cartucho
...
_best_score:
    integer 1000
```

El cartucho es de solo lectura, así que esto es el error 1, escritura de memoria. `-e` y `-r` juntos ejecutan el programa hasta justo antes del error, sin escribir nada ([`sessions/poke.cmd`](examples/crash/sessions/poke.cmd), `v32sim -e -r bin/poke.v32 < sessions/poke.cmd`):

```text
[errorchk] the next instruction would raise a CPU error
[2000001C] 4E 01 40 00 MOV   [0x2000001F],    R0 [!]MEMORY WRITE[!]
[2000001D] 20 00 00 1F
v32sim> print/d R0
R0/d: 1200
v32sim> print/d _best_score
_best_score(0x2000001F)/d: 1000
v32sim> break 0x2000001C
[break] 0x2000001C (poke.asm:28 in _update_best)
```

La dirección en la que escribe, `0x2000001F`, empieza por `2`: la página del cartucho. Las variables van en la RAM (`0x0...`), o en la tarjeta de memoria si tienen que sobrevivir al apagado (capítulo 15).

## En scripts: -x y --console

Un script que ejecuta un cartucho quiere saber si falló, no mirar un prompt. Hay dos formas:

**`-x`** (`--exit-status`) hace que el **código de salida** diga cómo terminó la ejecución, y se detiene ante un error de la CPU *antes* del manejador de la BIOS, con una línea en stderr:

```text
$ v32sim -q -x -r --fast bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

La línea da el código de error y la dirección de la instrucción que falla. El código de salida 3 significa un error de la CPU; el capítulo 9 tiene la tabla completa (0 para `HLT`, 2 para el límite de fotogramas, etc.).

**`--console`** imprime la pantalla de texto cuando termina la ejecución. Deja que se ejecute el manejador (dos `continue` en modo por lotes: uno hasta la parada del error y otro a través del manejador) y obtendrás la pantalla de error completa en la salida estándar, línea `V32ERR` incluida:

```sh
v32sim -q --fast --max-frames=600 --console bin/average.v32 <<< $'continue\ncontinue'
```

Después, un script puede hacer `grep '^ *V32ERR'` y pasar la dirección del fallo a `v32sim ... <<< 'break 0x2000001A'` para obtener la línea. Con `-x` el manejador nunca se ejecuta, así que no hay pantalla que imprimir; elige una cosa u otra.

## Resumen

| Ves | Significa | Haz |
|---|---|---|
| una parada en `[10000000] JMP __error_handler` | acaba de producirse un error de la CPU | `print R0` (el código), `print/D R2` (la instrucción), `print R1` (la siguiente dirección) |
| una dirección de fallo en una pantalla de error | la instrucción que falla | `break ADDRESS` nombra la línea de código fuente |
| SP = `0x003FFFFF` tras un error | la pila se ha restablecido | detente antes: `-e`, o un punto de vigilancia sobre SP |
| `[errorchk] ...` y `[!]NAME[!]` | `-e` se detuvo antes de un error | mira los operandos y luego haz `step` |
| código de salida 3 con `-x` | un error de la CPU en una ejecución desde script | la línea de stderr tiene el código y la dirección |

---

← [5. Detenerse donde quieras](05-stopping-where-you-want.es.md) · [Índice](README.es.md) · [7. Depuración a nivel de código fuente](07-source-level-debugging.es.md) →

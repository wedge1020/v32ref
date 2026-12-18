[English](07-when-something-breaks.md) | **Español** | [Français](07-when-something-breaks.fr.md)

# 7. Cuando algo se rompe

> **Itinerario:** creador de juegos. Necesitas las herramientas del [capítulo 4](04-the-optimized-twin.es.md), v32sim y `compare.sh` del [capítulo 6](06-is-it-still-my-game.es.md). Un paso muestra unas pocas líneas de ensamblador; el capítulo dice qué buscar en ellas, y puedes seguir el resto sin leerlas.

El [capítulo 6](06-is-it-still-my-game.es.md#una-diferencia-real) terminó con un gemelo que no hace lo que hace el cartucho normal. Este capítulo es lo que hay que hacer a continuación. Estrecha la búsqueda tres veces, cada vez con un interruptor que v32opt ya tiene: del síntoma al **nivel** que lo causa, del nivel a la **pasada** (`-fno-NAME`), y de la pasada al **cambio concreto** (`--trigger-max`, `-d`). Después hace la pregunta que decide lo que viene a continuación: ¿es el optimizador o es mi código? Termina con cómo mantener una pasada desactivada en tu compilación y con un informe de error con el que el proyecto v32opt pueda trabajar.

El ejemplo es una rotura real, construida a propósito para poder mostrar cada paso. También es la que más probablemente te encontrarás en la práctica.

## Contenido

- [Primero: conserva la compilación normal](#primero-conserva-la-compilación-normal)
- [El ejemplo: Bounce](#el-ejemplo-bounce)
- [Una prueba que dice sí o no](#una-prueba-que-dice-sí-o-no)
- [Del síntoma al nivel](#del-síntoma-al-nivel)
- [Del nivel a la pasada](#del-nivel-a-la-pasada)
- [De la pasada al cambio concreto](#de-la-pasada-al-cambio-concreto)
- [¿Mi código o el optimizador?](#mi-código-o-el-optimizador)
- [Mantener una pasada desactivada en tu compilación](#mantener-una-pasada-desactivada-en-tu-compilación)
- [Escribir un informe de error](#escribir-un-informe-de-error)
- [Resumen](#resumen)

## Primero: conserva la compilación normal

Antes de buscar nada, asegúrate de que puedes seguir trabajando: publica o juega `bin/NAME.v32`, el cartucho normal, y compila con `NO_OPT=1 ./Make.sh` si no quieres un gemelo roto en `bin/` mientras buscas. Nada de lo que sigue es urgente. El cartucho normal es el programa que escribiste, y el optimizador siempre es solo un extra.

## El ejemplo: Bounce

[`examples/ch07-breaks/bounce.c`](examples/ch07-breaks/bounce.c) mueve la letra O por la pantalla y la hace bajar lentamente, un paso por fotograma. El paso es un pequeño fragmento de ensamblador escrito a mano dentro del programa en C, el tipo de cosa que podrías copiar de un foro o recibir de un amigo que «lo hizo más rápido»:

```c
// la columna, ajustada a los 640 píxeles de la pantalla
int wrap( int x )
{
    int limit = 640;
    int r = x;
    while( r >= limit )
        r -= limit;
    return r;
}

void main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        print_at( ball_x, ball_y, "O" );

        asm
        {
            "mov R2, {ball_y}"              // la fila, guardada en R2 para después
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R0"
            "call {&wrap}"                  // la nueva columna vuelve en R0
            "iadd SP, 1"
            "mov {ball_x}, R0"
            "iadd R2, 1"                    // la fila, un píxel más abajo...
            "and R2, 255"                   // ...y de vuelta arriba después de 255
            "mov {ball_y}, R2"
        }

        end_frame();
    }
}
```

No necesitas seguir el ensamblador. Sus comentarios dicen lo que importa: pone la fila en un registro, R2, llama a la función de C `wrap()` y espera que la fila siga en R2 después.

Se compila con v32cc y `-O1`, que (como explica el [capítulo 8](08-your-language.es.md)) le cuenta más cosas del programa al optimizador:

```sh
$ cd examples/ch07-breaks
$ v32cc -O1 bounce.c -o obj/bounce.asm --rom-xml obj/bounce.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
```

La comparación del [capítulo 6](06-is-it-still-my-game.es.md) no encuentra nada:

```sh
$ sh ../ch06-compare/compare.sh bin/bounce.v32 bin/bounceOpt.v32 400
a: bin/bounce.v32: 400 frames, 0 out of cycles
b: bin/bounceOpt.v32: 400 frames, 0 out of cycles
frame by frame: the same in all 400 frames
```

Ambas compilaciones dibujan una letra en cada fotograma. Los recuentos no pueden decir *dónde* se dibuja, como [advertía](06-is-it-still-my-game.es.md#comparar-capturas-de-pantalla) el capítulo 6. Las capturas del fotograma 300 sí. En el cartucho normal la O está en la columna 221, fila 49: ha bajado 49 píxeles. En el gemelo está en la columna 221, fila **226**. Juega al gemelo y la O salta por la pantalla, con la fila siguiendo a la columna, en lugar de ir bajando. Ese es el síntoma: un sprite en el lugar equivocado.

(Para ejecutar los scripts de este capítulo, define `V32BIOS` con un `StandardBios.v32` si tu v32sim lo necesita, como con `compare.sh`. Son scripts de `sh`: en Windows, ejecútalos en la shell de MSYS2).

## Una prueba que dice sí o no

Cada paso de los siguientes reconstruye el gemelo con otras opciones y hace una sola pregunta: ¿sigue siendo distinto? Hacerlo a mano es lento, así que la carpeta del capítulo tiene un script para ello, [`try.sh`](examples/ch07-breaks/try.sh). Dale el nombre del juego y las opciones de v32opt que quieres probar. Ejecuta `./Make.sh` con `V32OPT_FLAGS` fijado a esas opciones, ejecuta ambos cartuchos en v32sim con la misma entrada, semilla y reloj, y compara capturas de los fotogramas 100, 200 y 300:

```sh
$ sh try.sh bounce -O3
-O3: DIFFERENT (first at frame 100)
```

El código de salida es 0 si son iguales y 1 si son distintos, así que los otros scripts pueden usarlo. Para tu propio juego, elige los fotogramas con `AT=...` (por ejemplo, un momento de cada nivel) y los botones con `INPUT='...'` (el script de `--input` de v32sim, como en el capítulo 6). Una prueba solo es tan buena como lo que mira: si el problema es un sonido, o una puntuación que solo se equivoca pasado un minuto, compara en un fotograma donde se note.

## Del síntoma al nivel

Cada nivel añade pasadas al anterior ([capítulo 5](05-choosing-a-level.es.md#los-niveles-en-una-tabla)). El nivel más bajo en el que el gemelo falla te dice de qué grupo de pasadas sospechar:

```sh
$ for l in -O1 -O2 -O3 -Os; do sh try.sh bounce $l; done
-O1: same
-O2: DIFFERENT (first at frame 100)
-O3: DIFFERENT (first at frame 100)
-Os: DIFFERENT (first at frame 100)
```

`-O1` está bien y `-O2` no, así que la causa está entre las pasadas que añade `-O2`: el análisis de funciones completas (subexpresiones comunes, funciones muertas, plegado de constantes), la eliminación del puntero de marco y mantener las variables en registros en lugar de en memoria. No es ninguna de las pasadas de bucle ni la expansión en línea (esas empiezan en `-O3`). A partir de aquí, busca con `-O2`, el nivel más bajo que muestra el problema: se ejecutan menos pasadas, así que hay menos que buscar.

Esto ya es una salida: `V32OPT_FLAGS=-O1 ./Make.sh` te da un gemelo que funciona. Aquí no gana nada (864 bytes, el tamaño del programa normal: las pasadas de `-O1` no encontraron nada que mejorar en un juego tan pequeño), y en un juego más grande `-O1` deja por el camino la mayor parte del ahorro ([capítulo 5](05-choosing-a-level.es.md)). Los dos pasos siguientes averiguan cuánto más puedes conservar.

## Del nivel a la pasada

`-fno-NAME` desactiva una pasada y deja el resto del nivel activado. Desactiva cada una por turno: aquella cuyo `-fno-` hace que el gemelo vuelva a ser igual es la pasada culpable. [`findpass.sh`](examples/ch07-breaks/findpass.sh) lo hace. Le pide a v32opt las pasadas del nivel (`-v` las lista) y después ejecuta `try.sh` una vez por pasada:

```sh
$ sh findpass.sh bounce -O2
-O2 -fno-peephole-algebra: DIFFERENT (first at frame 100)
-O2 -fno-peephole-compiler-myopia: DIFFERENT (first at frame 100)
...
-O2 -fno-promote-leaf: DIFFERENT (first at frame 100)
-O2 -fno-promote-loops: DIFFERENT (first at frame 100)
-O2 -fno-promote-regs: DIFFERENT (first at frame 100)
-O2 -fno-peephole-abs: DIFFERENT (first at frame 100)
no single pass; the families of passes that can stand in for each other:
-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops: same
-O2 -fno-peephole-dead-regs -fno-peephole-copies: DIFFERENT (first at frame 100)
```

(Las 24 pasadas de `-O2` tardaron menos de dos segundos para este juego pequeño. Un juego grande cuesta una compilación por pasada).

Ninguna pasada por sí sola es culpable, y eso ya es una lección. Algunas pasadas hacen trabajos que se solapan. `promote-regs`, `promote-leaf` y `promote-loops` mueven todas una variable de la memoria a un registro, cada una para un tipo distinto de función o de bucle. Con una de ellas desactivada, otra hace el mismo movimiento. Solo con las tres desactivadas vuelve a estar bien el gemelo. Así que, cuando no aparece ninguna pasada concreta, el script prueba las familias que se solapan, los mismos grupos que sugiere la propia guía de v32opt. Aquí es la familia **promote**: las pasadas que mantienen variables en registros.

## De la pasada al cambio concreto

Conocer la familia basta para sortear el problema. Para saber *por qué*, necesitas el cambio concreto que rompe el juego. `--trigger-max=N` deja que v32opt haga solo sus N primeros cambios, contados en el orden en que los hace (pasada tras pasada, ronda tras ronda), y no toca nada de lo que viene después. Con N = 0 el gemelo es el programa normal, traducido sin cambios; con N tan grande como el número de cambios, es el gemelo completo. En algún punto intermedio está el primer N que falla. [`findstep.sh`](examples/ch07-breaks/findstep.sh) lo encuentra dividiendo el intervalo a la mitad cada vez, y después muestra ese cambio. Ejecuta v32opt dos veces con `-d`, que escribe un comentario `[DEBUG pass]` en cada cambio, una vez con N−1 cambios y otra con N, e imprime la diferencia:

```sh
$ sh findstep.sh bounce -O2
-O2 makes 12 change(s)
-O2 --trigger-max=6: DIFFERENT (first at frame 100)
-O2 --trigger-max=3: DIFFERENT (first at frame 100)
-O2 --trigger-max=1: DIFFERENT (first at frame 100)
change 1 of 12 is the first that makes a difference:
in __function_wrap:
138a139
> ; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R2 (always written before read: no load)
142c143,144
<   mov [BP-2], R0
---
> ; [DEBUG promote-regs] mov [BP-2], R0
>     mov R2, R0
144c146,147
<   mov R0, [BP-2]
---
> ; [DEBUG promote-regs] mov R0, [BP-2]
>     mov R0, R2
...
(the twin in bin/ was built with --trigger-max: run ./Make.sh again)
```

(Aquí se omiten otros tres pares de líneas del mismo tipo). La búsqueda costó tres compilaciones para doce cambios. En un juego grande con miles de cambios cuesta una docena más o menos, ya que cada compilación divide el intervalo a la mitad.

Esto es lo que hay que leer en la salida, sin saber ensamblador:

- **Dónde:** en `__function_wrap`, la función de C `wrap()`. (v32cc llama `__function_f` en el ensamblador a una función `f`).
- **Qué pasada:** `promote-regs`, la primera de la familia. El cambio 1 es el primer cambio que v32opt hace en todo el programa.
- **Qué:** lo dice su propio comentario: `[BP-2] lives in R2`. Una variable local de `wrap()`, la `r` que va descontando, que el programa normal mantiene en memoria (`[BP-2]`), vive ahora en el registro **R2**. Las líneas con `<` son las lecturas y escrituras en memoria que sustituyó; las líneas con `>` son los movimientos entre registros que las sustituyeron.

R2 es el registro en el que el bloque de ensamblador guarda la fila. Antes del cambio, `wrap()` nunca tocaba R2, así que la fila sobrevivía a la llamada. Después, `wrap()` usa R2 para su propia variable, y cuando la llamada vuelve R2 contiene la nueva columna, no la fila. Ese es exactamente el síntoma: una fila que sigue a la columna.

> [!TIP]
> v32opt puede señalar este tipo de rotura por sí mismo. La línea `;@fn` de v32cc para `wrap()` lista los registros que cambia una llamada a ella (`clobbers=R0-R1`), y tras optimizar, v32opt comprueba cada llamador contra lo que cada función escribe ahora. Con `-v` dice lo que encontró:
>
> ```text
> clobbers: R2 is live across a call of __function_wrap (input line 181), which may now change it
> ```
>
> Después vuelve a optimizar sin fiarse de la lista de `wrap()` ([capítulo 12](12-registers-instead-of-memory.es.md)). Eso mantiene correcto el uso de registros *propio* de v32opt, pero no el bloque de ensamblador, que depende de R2 en contra de la convención diga lo que diga la lista: el gemelo sigue estando mal. Lee la línea como una indicación de dónde mirar.

> [!NOTE]
> Un «cambio» para `--trigger-max` no siempre es una línea. Aquí es una variable movida a un registro, lo que reescribe cada línea que la usa. Cada pasada tiene su propia unidad (una instrucción eliminada, una variable promovida, un bucle reescrito; el archivo `ISSUES` de v32opt las lista). Eso no importa para la búsqueda: el primer N que falla sigue señalando una decisión de una pasada.

## ¿Mi código o el optimizador?

Un optimizador puede cambiar cualquier cosa del programa *excepto lo que hace el programa*, y «lo que hace el programa» tiene reglas. En este caso las reglas son una **convención de llamada**: el acuerdo sobre qué registros puede cambiar una función. La convención de v32cc es que una llamada puede cambiar cualquier registro (solo se promete lo que se devuelve en R0). El código que se compila con `-O1` lo dice en la primera línea de su ensamblador (`;@hints 1 abi=caller-save`), y v32opt lo cree: una función puede usar R2 sin guardarlo, porque ningún llamador puede contar con R2.

El bloque de ensamblador cuenta con él de todos modos. Funcionaba en la compilación normal solo porque el código que v32cc escribió para `wrap()` resulta que no usa R2. Nada lo prometía, y el optimizador tiene razón. La lista de limitaciones conocidas de v32opt dice lo mismo con sus propias palabras: un llamador que mantiene un valor en un registro a través de una llamada, en contra de la convención, no está protegido.

Así que el arreglo va en el ensamblador: guardar el registro alrededor de la llamada, que es lo que la convención le pide al llamador:

```c
            "mov R2, {ball_y}"              // la fila, guardada en R2 para después
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R2"                       // guarda la fila: wrap() puede usar R2
            "push R0"
            "call {&wrap}"                  // la nueva columna vuelve en R0
            "iadd SP, 1"
            "pop R2"                        // otra vez la fila
```

Con esas dos líneas, el gemelo coincidió con el cartucho normal en todos los niveles (`try.sh` dijo `same` para `-O1`, `-O2`, `-O3` y `-Os`). Esto es lo que cuesta cada salida, en bytes del `.vbin` (el programa; el [capítulo 4](04-the-optimized-twin.es.md#pong-de-tres-maneras) explica por qué es la cifra que hay que comparar):

| Compilación | Normal | Gemelo | ¿Gemelo correcto? |
|---|---|---|---|
| tal como está escrito, `-O3` | 864 | 604 | no |
| tal como está escrito, `-O1` | 864 | 864 | sí (el arreglo por nivel) |
| tal como está escrito, `-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` | 864 | 696 | sí |
| tal como está escrito, compilado sin `-O1` (sin cabecera `;@hints`), `-O3` | 864 | 640 | sí |
| ensamblador corregido (`push R2` / `pop R2`), `-O3` | 872 | 620 | sí |

Arreglar el código le cuesta dos instrucciones al cartucho normal y conserva casi todo lo que da el optimizador. Desactivar la familia promote devuelve un tercio del ahorro, para todo el juego, por culpa de un bloque. Compilar sin `-O1` también funciona aquí, pero por una razón que vale la pena conocer: sin la cabecera, v32opt supone la convención del compilador oficial, en la que una función guarda cada registro que cambia, así que guarda cualquier registro que empiece a usar. Eso protege al bloque del *optimizador*. No hace que el bloque sea correcto: sigue dependiendo de que el propio código de v32cc para `wrap()` deje R2 en paz.

La mayoría de las roturas que te encontrarás son de este tipo: el programa dependía de algo que nadie prometió, y la compilación normal funcionaba por suerte. Antes de informar de un error, comprueba si tu programa hace alguna de estas cosas:

- **Ensamblador escrito a mano** (un bloque `asm`, un archivo `.asm` enlazado) que mantiene un valor en un registro a través de una llamada, escribe un registro que la convención dice que una función debe preservar, o salta al medio de una función de C. La búsqueda termina en ese código o junto a él, como pasó aquí.
- **Lee una variable antes de escribirla.** Una variable local que nunca se asigna contiene lo que hubiera antes en la memoria. El optimizador puede mantener esa variable en un registro, que contiene otra cosa, así que el «valor» cambia.
- **Depende de cuánto tarda algo.** Un bucle de espera (`for( i = 0; i < 100000; i++ );` para esperar), o un juego que lee el contador de ciclos para decidir algo. El gemelo es más rápido: para eso existe. Espera por fotogramas (`end_frame()`) en su lugar.
- **Lee memoria fuera de un array**, o a través de un puntero a una variable que ya no existe. Lo que haya allí depende de la disposición del programa y de sus marcos de pila, y el optimizador cambia ambas cosas.
- **Es un cartucho desensamblado.** El optimizador no puede trabajar con uno (el capítulo 8 explica por qué).

Si tu código no hace nada de esto, y la búsqueda termina en código que escribió el compilador, puede que hayas encontrado un error real en v32opt. Mantén la familia desactivada ([sección siguiente](#mantener-una-pasada-desactivada-en-tu-compilación)), e [informa de él](#escribir-un-informe-de-error).

## Mantener una pasada desactivada en tu compilación

Los scripts generados leen `V32OPT_FLAGS` en cada ejecución, y el valor *sustituye* al `-O3` por defecto, así que indica también el nivel ([capítulo 4](04-the-optimized-twin.es.md#los-tres-interruptores)):

```sh
$ V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" ./Make.sh
```

Eso dura un solo comando, y los scripts se reescriben en cada compilación, así que no los edites. Dos formas de que el ajuste se quede:

- **Un script propio de dos líneas**, junto a `Make.sh`, que ejecutas en su lugar. Llámalo `build.sh`, por ejemplo:

  ```sh
  #!/bin/sh
  # promote-* desactivadas hasta que se arregle el bloque asm de main() (ver capítulo 7)
  V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" exec ./Make.sh "$@"
  ```

  En Windows, un `build.bat` con `set V32OPT_FLAGS=...` y después `call Make.bat` hace lo mismo.
- **En un Makefile**, defínelo en la línea de comandos (`make V32OPT_FLAGS="-O3 -fno-..."`, después de un `make clean`: make no se da cuenta de que solo cambiaron las opciones) o, en tu propio Makefile, como valor por defecto: `V32OPT_FLAGS ?= -O3 -fno-promote-regs ...` ([capítulo 4](04-the-optimized-twin.es.md#en-un-makefile)).

Anota *por qué* está desactivada la pasada, como hace el comentario de arriba. Un ajuste sin motivo tiende a quedarse para siempre, mucho después de que se haya arreglado el código que lo necesitaba. Cuando la causa está en tu código, arregla el código y quita el ajuste.

Cuando la pasada culpable es `inline` y solo se ve afectada una función, hay un interruptor más preciso: `-finline-exclude=NAMES` impide que las funciones listadas (sus etiquetas de ensamblador, separadas por comas) se expandan en línea, y deja la expansión en línea activada para el resto.

Recuerda también que `findpass.sh` y `findstep.sh` dejan en `bin/` el último gemelo que probaron. Vuelve a ejecutar `./Make.sh` (o tu `build.sh`) cuando termines.

## Escribir un informe de error

Si la búsqueda termina en código que escribió el compilador, y tu programa no hace ninguna de las cosas de la lista anterior, informa de ello en el [repositorio de v32opt](https://github.com/wedge1020/v32opt). Mira primero su archivo `ISSUES`: allí aparece cada limitación conocida con lo que hay que hacer al respecto. Un informe con el que el proyecto pueda trabajar contiene:

1. **Las versiones**: `v32opt --version`, y la del compilador (`v32cc --version`, o qué `compile`).
2. **La entrada**: el ensamblador normal, `obj/NAME.asm`, que es lo que leyó v32opt. Adjunta el archivo. El código fuente en C también es útil, pero v32opt nunca lo ve.
3. **El comando**: las opciones exactas (`-O2`, `-O3 -fno-...`). Con los scripts, eso es `V32OPT_FLAGS`; `-O3` si no la definiste.
4. **Qué falla**, y cómo verlo: «en el fotograma 300 la O está en la fila 226 en lugar de la 49», con el comando de v32sim (entrada, semilla, reloj) que lo muestra. Una captura de cada compilación ayuda.
5. **Lo que encontraste**: el nivel más bajo, la pasada o la familia cuyo `-fno-` lo arregla, y el número de `--trigger-max` con las líneas que imprimió `findstep.sh`.

Cuanto más pequeño, mejor. Si puedes recortar el programa, conservando solo lo necesario para que el gemelo falle, los mantenedores pueden leerlo entero. `findstep.sh` ya te dice qué función conservar.

## Resumen

- Sigue publicando el cartucho normal hasta que sepas más; `NO_OPT=1` mantiene un gemelo roto fuera de `bin/`.
- Una prueba con respuesta de sí o no facilita cada paso: `try.sh NAME 'OPTIONS'` reconstruye el gemelo y compara capturas. Compara donde se note el problema (`AT`, `INPUT`).
- **Nivel:** el nivel más bajo que falla señala un grupo de pasadas, y el nivel inferior ya es un gemelo que funciona.
- **Pasada:** `-fno-NAME` de una en una (`findpass.sh`). Puede que haya que desactivar juntas las pasadas que se solapan (la familia promote, la pareja de desenrollado).
- **Cambio:** `--trigger-max=N` con `-d` (`findstep.sh`) encuentra el primer cambio que rompe el juego, y su comentario `[DEBUG pass]` dice qué se cambió y dónde.
- **Decide** de quién es la culpa. El ensamblador escrito a mano que incumple la convención de llamada, las variables leídas antes de escribirse, los bucles de espera y las lecturas fuera de límites hacen que una compilación normal funcione por suerte: arregla el código. Un problema en código que escribió el compilador es un error: informa de él.
- Mantén una pasada desactivada con un ajuste de `V32OPT_FLAGS` en un script o un Makefile propios, con un comentario que diga por qué.

| Quieres | Haz |
|---|---|
| un gemelo que funcione ya | `V32OPT_FLAGS=-O1 ./Make.sh` (el nivel más alto que funcione) |
| el nivel | `for l in -O1 -O2 -O3 -Os; do sh try.sh NAME $l; done` |
| la pasada | `sh findpass.sh NAME LEVEL` |
| el cambio concreto | `sh findstep.sh NAME LEVEL`, o a mano: `v32opt obj/NAME.asm LEVEL --trigger-max=N -d` |
| una pasada desactivada para siempre | `V32OPT_FLAGS="-O3 -fno-NAME" exec ./Make.sh` en un `build.sh` propio |
| que una función no se expanda en línea | `-finline-exclude=__function_NAME` |
| informar de ello | `obj/NAME.asm`, las opciones, las versiones, el síntoma, la salida de `findstep.sh` |

Anterior: [¿Sigue siendo mi juego?](06-is-it-still-my-game.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Tu lenguaje y v32opt](08-your-language.es.md)

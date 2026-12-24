[English](09-scripts-and-batch-mode.md) | **Español** | [Français](09-scripts-and-batch-mode.fr.md)

# 9. Scripts y modo por lotes

Todas las sesiones hasta ahora eran un archivo de órdenes que se pasaba al prompt, y la transcripción se leía después. Este capítulo le da la vuelta: el archivo se ejecuta sin ti, imprime solo lo que se le ha pedido, comprueba lo que encuentra y le dice al shell (o a `make`, o a un trabajo de integración continua) si todo estaba bien mediante su **código de salida**. Eso es todo lo que es una prueba, y el capítulo 12 construye con ello una batería de pruebas.

Los programas son `tally` del [capítulo 3](03-first-session.es.md) y uno nuevo, `lucky`, en [`examples/lucky/`](examples/lucky/). Las sesiones están en [`examples/tally/sessions/`](examples/tally/sessions/). Construye `lucky` como los demás:

```sh
$ cd examples/lucky
$ v32as -g --build-scripts -o obj/lucky.vbin lucky.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Contenido

- [De una sesión a un script: -q](#de-una-sesión-a-un-script--q)
- [De dónde vienen las órdenes](#de-dónde-vienen-las-órdenes)
- [stdout y stderr](#stdout-y-stderr)
- [Comprobar: expect](#comprobar-expect)
- [Cuando una comprobación falla](#cuando-una-comprobación-falla)
- [Esperar con un límite: until y timeout](#esperar-con-un-límite-until-y-timeout)
- [Elegir el código de salida: quit N](#elegir-el-código-de-salida-quit-n)
- [Ejecuciones sin interfaz: -r y -x](#ejecuciones-sin-interfaz--r-y--x)
- [Los códigos de salida](#los-códigos-de-salida)
- [Leer la RAM al final: --dump](#leer-la-ram-al-final---dump)
- [¿Llegó ahí el programa?: --expect-reach](#llegó-ahí-el-programa---expect-reach)
- [Ejecuciones que se repiten](#ejecuciones-que-se-repiten)
- [Resumen](#resumen)

## De una sesión a un script: -q

[`sessions/check.cmd`](examples/tally/sessions/check.cmd) ejecuta `tally` durante dos segundos y comprueba su reloj:

```text
# chapter 9: two seconds of tally, checked
label 0x00000001 seconds
run 122
print/d seconds
expect seconds == 2
expect console "TIME    2"
quit
```

`label` da nombre a la palabra de RAM `VAR_SECONDS` (capítulo 4); `run 122` deja pasar 122 fotogramas de consola desde el encendido, algo más que los 120 fotogramas de cartucho de dos segundos; `print` muestra la palabra; las dos líneas `expect` son comprobaciones, que se explican [más abajo](#comprobar-expect). Pasado al prompt como en los capítulos anteriores, da la transcripción de siempre (aquí abreviada):

```text
$ v32sim bin/tally.v32 < sessions/check.cmd
...
v32sim> run 122
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d seconds
seconds(0x00000001)/d: 2
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> expect seconds == 2
[expect] ok: [0x00000001] == 0x00000002
...
SYSTEM HALTED
```

El mismo archivo con `-q` (`--batch`, también `--quiet`):

```text
$ v32sim -q bin/tally.v32 < sessions/check.cmd
seconds(0x00000001)/d: 2
$ echo $?
0
```

Una línea: lo que imprimió `print`. **El modo por lotes imprime solo lo que pide el script**: ni rótulo de bienvenida, ni prompt, ni eco de las órdenes, ni línea de instrucción tras cada parada, ni resumen de registros al final, y una comprobación que se supera no dice nada. El código de salida, 0, dice que se superaron todas las comprobaciones.

El modo por lotes cambia algunas cosas más:

- una línea en blanco se salta (en el prompt, repite el último `step`, `next` o `continue`);
- el final de la entrada termina la ejecución: un script no puede caer en el prompt y quedarse esperándote;
- una orden que no se puede analizar termina la ejecución con el código 4, en lugar de dar un mensaje y otro prompt:

```text
$ printf 'run 10\nbogus\nrun 5\n' | v32sim -q bin/tally.v32
[ERROR] unknown command 'bogus' (try 'help')
$ echo $?
4
```

La ejecución tardó dos segundos de tiempo real, porque v32sim se ciñe a los 60 fotogramas por segundo de la consola salvo que se le diga otra cosa. **Añade `--fast` a todos los scripts**: ejecuta los fotogramas tan deprisa como puede el host, normalmente cientos de veces más rápido, y no cambia nada que el programa pueda ver.

## De dónde vienen las órdenes

Como en el [capítulo 3](03-first-session.es.md#sesiones-desde-un-archivo), un script es o bien la entrada estándar o bien `-C FILE`:

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd
v32sim -q --fast -C sessions/check.cmd bin/tally.v32
```

Los dos dan la misma salida. `-C` deja libre la entrada estándar para otra cosa (el capítulo 10 la usa para la entrada de teclado). En los dos, una línea que empieza por `#` es un comentario, y también lo es el resto de una línea tras ` #`.

Un script también puede venir del propio shell, para una pregunta rápida:

```sh
$ printf 'label 0x00000000 frames\nrun 122\nprint/d frames\nprint/d TIM_FrameCounter\n' | v32sim -q --fast bin/tally.v32
frames(0x00000000)/d: 121
0x002/d: 123 (TIM_FrameCounter)
```

(`frames` vale 121, no 122, porque el primer fotograma del cartucho es el fotograma 2 de la consola y el contador se lee durante el fotograma; el [capítulo 1](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas) explica las dos cuentas de fotogramas).

## stdout y stderr

En modo por lotes, los dos flujos de salida tienen tareas distintas:

- **stdout** contiene lo que pidió el script: `print`, `x`, `console`, `bt`, `locals`, y `--dump` y `--console` al final. Nunca se escribe ahí nada más, así que la stdout de un script se puede comparar con un archivo, pasar por una tubería a otro programa o analizar, sin filtrarla.
- **stderr** contiene todo lo demás: por qué se detuvo la ejecución, las confirmaciones (`[save] wrote ...`), los avisos y los mensajes de las comprobaciones que fallaron.

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd > out.txt     # las respuestas
v32sim -q --fast bin/tally.v32 < sessions/check.cmd 2> log.txt    # las quejas
```

Sin `-q`, los dos van al terminal mezclados, como en las transcripciones de los capítulos anteriores.

## Comprobar: expect

`expect` es un `watch` evaluado una sola vez, ahora: la misma parte izquierda (un registro, un puerto, una palabra de RAM o un nombre), los mismos operadores (`==`, `!=`, `<`, `<=`, `>`, `>=`, y `/d` para comparar con signo), la misma parte derecha. No detiene nada; compara, y recuerda si la comparación fue falsa.

```text
expect seconds == 2
expect R0 != 0
expect/d [score] >= 0
expect TIM_FrameCounter > 100
```

`expect console "TEXT"` comprueba el texto de la pantalla, con las mismas reglas que `until` (capítulo 5): `TEXT` en cualquier parte de una fila, `^` y `$` para anclarlo al principio o al final de una fila, `rows N` para mirar solo las N últimas filas, y `regex:` delante para una expresión regular:

```text
expect console "TIME    2"
expect console "^  PRESSES 0$"
expect console "regex:TIME +[0-9]+$"
```

En el prompt, una comprobación que se supera dice `[expect] ok: ...`. En modo por lotes no dice nada.

## Cuando una comprobación falla

[`sessions/fail.cmd`](examples/tally/sessions/fail.cmd) espera un número de segundos equivocado:

```text
label 0x00000001 seconds
run 122
expect seconds == 3
print/d seconds
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/fail.cmd
[expect] FAILED: [0x00000001] == 0x00000003 (the two sides are 0x00000002 and 0x00000003)
$ echo $?
1
```

El mensaje va a stderr y muestra los dos lados. **En modo por lotes, la primera comprobación que falla termina la ejecución**, con el código de salida 1: el `print` que venía después nunca se ejecutó. Es intencionado. Tras una comprobación fallida, el programa está en un estado que el script no esperaba, y las comprobaciones posteriores solo informarían de las consecuencias del primer fallo. En el prompt, una comprobación fallida no termina la sesión, pero el código de salida sigue siendo 1 cuando termina.

Un `expect console` fallido imprime la pantalla que miró, así que el registro muestra lo que había en su lugar:

```text
$ printf 'run 122\nexpect console "TIME    9"\n' | v32sim -q --fast bin/tally.v32
[expect] FAILED: console does not show "TIME    9"; the screen is:

  TIME    2

  PRESSES 0
```

## Esperar con un límite: until y timeout

`until "TEXT"` (capítulo 5) es la otra comprobación. Espera a que aparezca un texto, y **si nunca aparece, se rinde tras `timeout` fotogramas (3600 por defecto, un minuto) y falla** como un `expect`. Nadie pulsa A en [`sessions/press.cmd`](examples/tally/sessions/press.cmd):

```text
until "PRESSES 1" timeout 300
print/d TIM_FrameCounter
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/press.cmd
[until] FAILED: "PRESSES 1" did not appear within 300 frames
$ echo $?
1
```

`until` es la forma en que un script espera a un programa que se toma su tiempo: una pantalla de título, un menú, una pregunta. Esperar al texto es mejor que un `run N` fijo, que se rompe en cuanto el programa se vuelve más lento o más rápido. Dale a `timeout` un valor generoso pero finito, para que un programa roto falle en segundos en lugar de dejar colgada una tanda de pruebas.

## Elegir el código de salida: quit N

`quit` termina el script. Sin número, el código de salida dice cómo fue la ejecución (0 si se superaron todas las comprobaciones). Con uno, ese número es el código, pase lo que pase antes:

```text
$ printf 'run 10\nquit 7\n' | v32sim -q --fast bin/tally.v32; echo $?
7
```

Un script puede usarlo para informar de algo distinto de aprobado o suspendido, por ejemplo un 77 que el ejecutor de pruebas interpreta como "omitida".

## Ejecuciones sin interfaz: -r y -x

Un script sigue empezando en el prompt, en la primera instrucción. Una **ejecución sin interfaz** no tiene ningún script: `-r` (`--run`) arranca el programa en marcha, y las opciones dicen cuándo detenerse y qué informar.

```text
$ v32sim -r -q -x --fast --max-frames=200 --console bin/tally.v32 < /dev/null

  TIME    3

  PRESSES 0
$ echo $?
2
```

- `-r` ejecuta desde el encendido sin detenerse en la primera instrucción.
- `--max-frames=200` se detiene tras 200 fotogramas de consola.
- `--console` imprime la pantalla de texto al final, en stdout.
- `-x` (`--exit-status`) hace que el código de salida diga cómo terminó la ejecución. 2 significa "el límite de fotogramas": el programa seguía en marcha.
- `< /dev/null`: una ejecución sin interfaz no lee órdenes, pero si la entrada estándar es un terminal, v32sim ofrecería el prompt al detenerse la ejecución. Una entrada vacía hace que el final de la ejecución sea el final de la sesión.

`-r` se puede combinar con un script: `-r -C setup.cmd` arranca el programa en marcha y toma las órdenes del archivo (requiere v32sim 20261213-dev o posterior). Las líneas hasta la primera que deja seguir al programa (`continue`, `run N`, `wait`, `until`, `ignore`, `step`, `next`) se ejecutan antes de la primera instrucción: puntos de ruptura, puntos de vigilancia, preparación de `kbd` y `mouse`. Las demás se leen de una en una cada vez que la ejecución vuelve a parar, así que `run 600`, `break _main`, `continue` pone el punto de ruptura después de 600 fotogramas. Un punto de ruptura o de vigilancia que se dispara cuando no quedan líneas devuelve el prompt o, en modo por lotes, termina la ejecución (con el código 0: una parada no es un fallo).

## Los códigos de salida

| Código | Significado |
|---|---|
| 0 | un final normal: el programa ejecutó `hlt`, o `quit`, o el final del script, y se superaron todas las comprobaciones |
| 1 | falló una comprobación: `expect`, `until` con su límite de tiempo, o `--expect-reach` ([más abajo](#llegó-ahí-el-programa---expect-reach)) |
| 2 | con `-x`: el límite de fotogramas de `--max-frames` |
| 3 | con `-x`: un error de la CPU (la ejecución se detiene antes del manejador de errores de la BIOS, capítulo 6) |
| 4 | modo por lotes: no se pudo analizar una orden |
| 5 | `--dump` no pudo imprimir lo que se le pidió |
| 11, 12, 21 | la BIOS, el cartucho o la tarjeta de memoria no se puede abrir, no se puede leer, no es un archivo V32 |
| N | `quit N` |

Sin `-x`, el límite de fotogramas y un error de la CPU terminan los dos con 0, como si no hubiera pasado nada especial. **Pasa `-x` a todas las ejecuciones desatendidas**: es la diferencia entre "el programa falló en el fotograma 40" y una prueba en verde.

Un programa que se supone que termina, como un cartucho de pruebas que ejecuta sus comprobaciones y luego `hlt`, termina con 0. `--halt-status=N` hace que un `hlt` termine con N, para cartuchos que nunca deberían detenerse, y `--warn-halt` escribe una línea en stderr cuando alguno lo hace.

```text
$ cd ../crash
$ v32sim -r -q -x --fast --max-frames=200 bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

La división entre cero del capítulo 6, tal como la ve una prueba.

## Leer la RAM al final: --dump

`--dump=N` imprime N palabras de RAM desde la dirección 0 cuando termina la ejecución, un número con signo por línea. `tally` guarda sus fotogramas, segundos y pulsaciones en las tres primeras palabras:

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 bin/tally.v32 < /dev/null
199
3
0
```

`--dump=N@ADDRESS` empieza en otro sitio. La dirección es hexadecimal o una etiqueta, y las etiquetas del cartucho también sirven: `--dump=2@_text_time` imprime `84` y `73`, los caracteres `T` e `I` de la cadena. En un programa de v32cc sirve el nombre de una global: `--dump=1@score`.

`--dump` se puede repetir (requiere v32sim 20261213-dev o posterior): cada uno imprime tras la ejecución, en el orden dado.

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 --dump=2@_text_time bin/tally.v32 < /dev/null
199
3
0
84
73
```

`--dump` es la comprobación más barata que existe: ejecuta, vuelca, compara con lo que esperabas. La salida son números sin más, uno por línea, así que un script de shell puede leerla con `read` o compararla con un archivo.

## ¿Llegó ahí el programa?: --expect-reach

Algunas pruebas tratan de adónde va el programa, no de lo que calcula: ¿llega a empezar el juego?, ¿se ejecuta el manejador de errores?, ¿aparece la pantalla de fin de partida? `--expect-reach LABEL` dice qué código debe alcanzar la ejecución. Pong, de la serie de v32as, llama a `_award_point` cuando un jugador marca:

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
$ echo $?
1
```

Sin nadie que pulse START, el juego se queda en su pantalla de título y no se marca ningún punto en 600 fotogramas: `EXPECT MISSED`, código 1. El capítulo 10 pulsa START desde un script:

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point \
      --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
$ echo $?
0
```

En la primera etiqueta alcanzada, v32sim imprime `EXPECT REACHED`, la etiqueta, el fotograma de consola y la dirección, en stdout, y se detiene con el código 0. Se pueden dar varias etiquetas separadas por comas: gana la primera que se alcance. Una etiqueta que no existe es un error al arrancar, así que una errata no puede pasar por una etiqueta no alcanzada. Un fallo de alcance tiene prioridad sobre los códigos 2 y 3 de `-x`: una ejecución que falla antes de llegar ahí cuenta como no alcanzada.

## Ejecuciones que se repiten

Una prueba solo es útil si da la misma respuesta cada vez. Un cartucho lee tres cosas que cambian de una ejecución a otra: el reloj, el generador aleatorio y el contador de ciclos. [`lucky.asm`](examples/lucky/lucky.asm) muestra las tres:

```asm
_main:
    in    R0, RNG_CurrentValue      ; un número, antes de que nada inicialice el generador
    ...
    in    R0, TIM_CurrentTime
    ...
    out   RNG_CurrentValue, R0      ; lo inicializa con el reloj, como hace la mayoría de los juegos
    in    R0, RNG_CurrentValue      ; el dado
    ...
_frame:
    ...                             ; dibuja el texto
    in    R0, TIM_CycleCounter      ; ciclos usados hasta ahora en este fotograma
```

Muestra un número de la suerte del 1 al 100 (tomado antes de inicializar el generador), un dado del 1 al 6 (tras inicializarlo con el reloj), la fecha y la hora en que arrancó, y cuántos ciclos tardó el fotograma anterior en dibujar su texto. `--dump=5` imprime los cinco, en ese orden:

```text
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 4 132776272 48266 807
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 5 132776272 48267 807
```

Un segundo después, otro dado y otra hora. Tres opciones eliminan la variación:

- **`--fixed-clock`** arranca el reloj en un momento fijo, el 1 de enero de 2026 a medianoche por defecto (`--fixed-clock=YEAR,DAY,SECONDS` para otro; el `DAY` 0 es el 1 de enero). La fecha es el año multiplicado por 65536 más el día.
- **`--seed=N`** pone N en el generador aleatorio al encender, como si lo hubiera escrito la BIOS.
- **`--fixed-cycles`** hace que toda lectura de `TIM_CycleCounter` devuelva 0.

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --fixed-cycles --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 0
$ v32sim -r -q --fast --max-frames=60 --seed=7 --dump=5 bin/lucky.v32 | tr '\n' ' '
8 6 132776272 48268 807
```

Tres cosas en las que fijarse:

- **El número de la suerte siempre es 2** sin `--seed`. El generador aleatorio de la consola empieza en el mismo valor en cada encendido, así que un programa que nunca lo inicializa obtiene los mismos números cada vez, también en la consola real. Por eso los juegos lo inicializan con el reloj, con el contador de fotogramas o con el momento en que se pulsa un botón (Pong lo inicializa con el contador de fotogramas al pulsar START). `--seed` le da a un programa así otra secuencia, para comprobar que funciona con otros números; no hace nada en un programa que se inicializa solo.
- **El dado queda fijado por `--fixed-clock`**, porque el programa inicializa el generador con el reloj.
- **El número de ciclos cambió con el reloj**: 807 frente a 751. Dibujar la hora 48266 cuesta más ciclos que dibujar 0, carácter a carácter. Todo lo que dependa del número de ciclos, un indicador del tiempo de fotograma o un programa que se inicializa con `TIM_CycleCounter`, cambia también con los propios datos del programa. `--fixed-cycles` fija la *lectura*, no el tiempo que tarda el fotograma.

A un programa que inicializa el generador con el momento en que se pulsa un botón, o con el reloj, `--seed` no lo deja quieto. **`--fixed-rng[=N]`** (requiere v32sim 20261224-dev o posterior) es `--seed=N` (1 sin número), y toda semilla que el programa escribe en `RNG_CurrentValue` se convierte también en N. El reloj avanza entre estas dos ejecuciones y el dado no cambia:

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60232 807
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60233 807
```

Otra cosa puede cambiar en una consola real: lo que contiene la RAM cuando arranca tu cartucho. v32sim, como la consola recién encendida con StandardBios, entrega ceros, pero una BIOS que guarda variables propias las deja ahí. **`--dirty-ram[=WORD]`** (requiere v32sim 20261224-dev o posterior) llena la RAM por debajo del puntero de pila con WORD (`0xFFFFFFFF` si no se da, `random` para basura que es la misma en cada ejecución) antes de la primera instrucción del cartucho. Un programa que cuenta con que una variable empiece en cero se comporta entonces de otra manera, así que pasa tus pruebas una vez también con esto.

Para las pruebas, usa **`--fixed-clock --seed=1`** (y `--fixed-cycles` cuando el programa lee el contador de ciclos) en todas las ejecuciones. Recuerda que una ejecución en v32sim es entonces una ejecución de la consola en un momento concreto, con una secuencia de números concreta: un error que solo aparece a medianoche, o con una semilla desafortunada, necesita una prueba con ese reloj o con esa semilla.

## Resumen

| Para... | Usa |
|---|---|
| imprimir solo lo que pide el script | `-q` (`--batch`) |
| ejecutar sin esperas de tiempo real | `--fast` |
| ejecutar un script | `< FILE` o `-C FILE` |
| comprobar un valor o la pantalla | `expect LOC OP VALUE`, `expect console "TEXT"` |
| esperar a un texto, con un límite | `until "TEXT" timeout N` |
| terminar con un código elegido | `quit N` |
| ejecutar sin prompt | `-r`, `--max-frames=N`, `< /dev/null` |
| obtener un código que diga cómo terminó | `-x` (0 final, 1 comprobación fallida, 2 límite de fotogramas, 3 error de la CPU) |
| imprimir la RAM o la pantalla al final | `--dump=N[@ADDR]`, `--console` |
| exigir que se ejecute cierto código | `--expect-reach LABEL[,LABEL...]` |
| hacer que las ejecuciones se repitan | `--fixed-clock`, `--seed=N`, `--fixed-rng`, `--fixed-cycles` |
| detectar que se cuenta con la RAM a cero | `--dirty-ram` |

Los programas vistos hasta ahora no tenían entrada. El capítulo 10 pulsa los botones desde el script.

---

← [8. Modificar la máquina](08-changing-the-machine.es.md) · [Índice](README.es.md) · [10. Entrada desde un script](10-input-from-a-script.es.md) →

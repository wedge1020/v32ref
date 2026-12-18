[English](04-looking-at-the-machine.md) | **Español** | [Français](04-looking-at-the-machine.fr.md)

# 4. Observar la máquina

El [capítulo 3](03-first-session.es.md) mostró cómo detener un programa. Este capítulo trata de qué mirar una vez detenido: los registros de la CPU, palabras de memoria, los puertos de E/S, los mandos y la pantalla. También explica cómo dar nombres a palabras de RAM y cómo hacer que se impriman valores en cada parada. Los ejemplos usan el mismo cartucho [`tally`](examples/tally/), y cada sesión es un archivo de [`examples/tally/sessions/`](examples/tally/sessions/).

Para que las transcripciones sean cortas, este capítulo omite la línea de instrucción que v32sim vuelve a imprimir tras cada orden que no mueve la CPU. Una sesión real la muestra tras cada orden, como en el capítulo 3.

## Contenido

- [Los registros](#los-registros)
- [Un valor, varios formatos](#un-valor-varios-formatos)
- [Memoria y puertos: cuál es cuál](#memoria-y-puertos-cuál-es-cuál)
- [Etiquetas y símbolos](#etiquetas-y-símbolos)
- [Varias palabras: x](#varias-palabras-x)
- [Cadenas](#cadenas)
- [Los puertos de E/S](#los-puertos-de-es)
- [Qué hay cargado: inventory](#qué-hay-cargado-inventory)
- [Valores en cada parada: display](#valores-en-cada-parada-display)
- [Pulsar botones a mano](#pulsar-botones-a-mano)
- [El texto de la pantalla](#el-texto-de-la-pantalla)
- [Resumen](#resumen)

## Los registros

La CPU de Vircon32 tiene dieciséis registros de 32 bits, de R0 a R15. Los cinco últimos tienen un segundo nombre por la función que les dan las instrucciones: R11 es el registro contador CR, R12 el de origen SR, R13 el de destino DR (los tres los usan las instrucciones de copia de cadenas), R14 el puntero base BP y R15 el puntero de pila SP. `print reg` los muestra todos. [`sessions/registers.cmd`](examples/tally/sessions/registers.cmd) se detiene en `_count_presses` y mira:

```text
v32sim> break _count_presses
v32sim> run 60
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print reg
R0: 0x00000001
R1: 0x00000000
R2: 0x000000FB
R3: 0x00000000
...
R10: 0x00000000
R11(CR): 0x00000000
R12(SR): 0x00000000
R13(DR): 0x00000000
R14(BP): 0x003FFFFD
R15(SP): 0x003FFFEF
v32sim> print SP
R15(SP): 0x003FFFEF
v32sim> print [SP]
[R15(SP)>0x003FFFEF]: 0x2000000C
```

El `run 60` no ejecutó 60 fotogramas. Se detuvo en el primero, en el punto de ruptura, como advertía el capítulo 3. `R0` vale 1, el número de fotogramas módulo 60 que dejó `_count_time`. `R2` contiene lo que fuera que dejó ahí la BIOS.

La pila crece hacia abajo desde lo alto de la RAM, `0x003FFFFF`. Los corchetes significan "la palabra que hay en": `print [SP]` lee la palabra a la que apunta el puntero de pila. Esa palabra es `0x2000000C`, la dirección de retorno que apiló `call _count_presses`. Es la instrucción que sigue a la llamada, a la que volverá el `ret` del final de `_count_presses`. El `backtrace` del capítulo 7 lee esas direcciones de retorno por ti. De momento basta con saber que `[SP]` en la primera instrucción de una rutina es el sitio desde donde se la llamó.

`IP`, `IR` e `IV` (los tres números de la línea de instrucción) también son registros: `print IP` funciona.

## Un valor, varios formatos

Un registro o una palabra no son más que 32 bits. El formato que va tras la barra decide cómo se muestran:

```text
v32sim> set R6=-5
v32sim> print R6
R6: 0xFFFFFFFB
v32sim> print/d R6
R6/d: -5
v32sim> print/u R6
R6/u: 4294967291
v32sim> set R5=0x3FC00000
v32sim> print/f R5
R5/f: 1.5000
v32sim> print/d R5
R5/d: 1069547520
```

`set R6=-5` mete -5 en un registro (el capítulo 8 trata de cómo modificar la máquina). En hexadecimal es `0xFFFFFFFB`. Como entero con signo es -5, y sin signo es algo más de cuatro mil millones. Los bits de `R5` son el float 1,5, que como entero no significa nada útil. La máquina no sabe qué querías decir, así que eres tú quien elige el formato.

| Formato | Muestra | Ejemplo (`R6` = -5) |
|---|---|---|
| `/X` | hexadecimal en mayúsculas: el formato por defecto para registros y memoria | `0xFFFFFFFB` |
| `/x` | hexadecimal en minúsculas | `0xfffffffb` |
| `/d` | decimal con signo | `-5` |
| `/u` | decimal sin signo | `4294967291` |
| `/o` | octal | `037777777773` |
| `/b` | binario, los 32 bits | `11111111111111111111111111111011` |
| `/f` | los bits como un float de 32 bits | `-nan` para estos bits; `1.5000` para `0x3FC00000` |
| `/B` | booleano: `FALSE` para 0, `TRUE` en otro caso | `TRUE` |
| `/s` | la cadena a la que apunta el valor ([Cadenas](#cadenas)) | |
| `/D` | la palabra decodificada como instrucción ([x](#varias-palabras-x)) | |

No existe `/c`. Un formato desconocido es un error, y en un script ejecutado con `-q` termina la ejecución con el código de salida 4 (capítulo 9).

## Memoria y puertos: cuál es cuál

`print` acepta una dirección de memoria además de un registro. La pega es que Vircon32 tiene dos espacios de direcciones. La memoria se direcciona con números de 32 bits (la RAM desde `0x00000000`, la BIOS desde `0x10000000`, el cartucho desde `0x20000000`). Los puertos de E/S, a través de los cuales la CPU habla con la GPU, el temporizador, los mandos y lo demás, tienen números pequeños, desde `0x000` hasta aproximadamente `0x700`. v32sim los distingue por el **número de cifras hexadecimales**. Hasta tres cifras significa un puerto; más, una dirección de memoria. [`sessions/memory.cmd`](examples/tally/sessions/memory.cmd), tras `run 120`:

```text
v32sim> print 0x1
0x001: 0x0000B1FC (TIM_CurrentTime)
v32sim> print 0x00000001
0x00000001: 0x00000001
v32sim> print ram:0x1
0x00000001: 0x00000001
v32sim> print/d ram:0x1
0x00000001/d: 1
```

`print 0x1` es el puerto 1, `TIM_CurrentTime` (la hora del día en segundos, así que la tuya será distinta), y v32sim añade el nombre del puerto para dejarlo claro. Para leer la palabra 1 de la RAM (el contador de segundos de `tally`), escribe la dirección con suficientes cifras, o pon `ram:` delante, que es más corto y no se presta a confusión. El `print/d ram:0x0` del capítulo 3 lo usaba por eso.

## Etiquetas y símbolos

Escribir `ram:0x1` para decir "segundos" acaba cansando. Un programa en C o con un archivo de símbolos tiene nombres para sus variables, pero `tally` guarda sus contadores en direcciones dadas con `%define`, y esos nombres desaparecen tras el ensamblado (capítulo 3). La orden `label` da un nombre a cualquier dirección durante el resto de la sesión:

```text
v32sim> label 0x00000000 frames
v32sim> label 0x00000001 seconds
v32sim> label 0x00000002 presses
v32sim> print/d seconds
seconds(0x00000001)/d: 1
v32sim> print/d &presses
&presses/d: 2
```

Una etiqueta puede ir en cualquier sitio donde pueda ir una dirección. `print NAME` muestra la palabra que hay en la etiqueta, y `&NAME` es la propia dirección. `label` sin argumentos lista todas las etiquetas, incluidas las de los archivos de depuración, con el número que acepta `unlabel N` para quitar una. Pon las líneas `label` al principio de un archivo de órdenes (el `-C setup.cmd` del capítulo 3) y todas las sesiones empezarán con tus nombres.

Los nombres de los archivos de depuración funcionan igual: cada etiqueta de `.vbin.debug` y `.vbin.sym` (`_main`, `_count_time`, `_text_time`) es un símbolo que aceptan `print`, `x`, `break` y `display`. También lo son las variables globales de un programa en C compilado con `v32cc -g`, cuyo archivo `.asm.sym` se lee de la misma manera; el capítulo 7 trata de eso. `SYMBOL+N` significa la palabra N posiciones después del símbolo, así que `print buf+2` muestra la tercera palabra de un array llamado `buf`.

## Varias palabras: x

`x` ("examine", examinar) muestra varias palabras seguidas, empezando en una dirección o un símbolo. Siguiendo con la misma sesión:

```text
v32sim> x/d frames 3
frames(0x00000000)/d: 119
0x00000001/d: 1
0x00000002/d: 0
v32sim> x/D _count_time 6
0x2000002C/D: MOV R0, [0x00000000]
0x2000002E/D: IADD R0, 0x00000001
0x20000030/D: MOV [0x00000000], R0
0x20000032/D: IMOD R0, 0x0000003C
0x20000034/D: JT R0, _count_time_done
0x20000036/D: MOV R1, [0x00000001]
v32sim> x/X _text_time 4
_text_time(0x2000004C)/X: 0x00000054
0x2000004D/X: 0x00000049
0x2000004E/X: 0x0000004D
0x2000004F/X: 0x00000045
```

Los tres contadores juntos: 119 fotogramas, 1 segundo, 0 pulsaciones. `/D` convierte `x` en un desensamblador. Decodifica seis *instrucciones*, no seis palabras, avanzando de dos en dos palabras donde una instrucción tiene valor inmediato, y muestra `_count_time` tal como lo tiene la máquina. `x/X _text_time` muestra que una cadena de Vircon32 ocupa un carácter por palabra: `0x54` `T`, `0x49` `I`, `0x4D` `M`, `0x45` `E`, terminando con una palabra a cero.

## Cadenas

`/s` muestra una cadena. Trata el valor como la **dirección** de la cadena, que es lo que tienes en un registro mientras el programa trabaja con ella. [`sessions/strings.cmd`](examples/tally/sessions/strings.cmd) se detiene en `_print_string`, que recibe la dirección de la cadena en `R2`:

```text
v32sim> break _print_string
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print R2
R2: 0x2000004C
v32sim> print/s R2
R2/s: "TIME    "
v32sim> print/s _text_time
_text_time(0x2000004C)/s: ""
v32sim> print/s &_text_time
&_text_time/s: "TIME    "
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print/s R2
R2/s: "PRESSES "
```

`R2` contiene `0x2000004C`, la dirección de `_text_time`, y `print/s R2` la sigue hasta el texto. `print/s _text_time` no muestra nada porque `print _text_time` es la palabra *que hay en* la etiqueta, `0x54` (la `T`), y entonces `/s` lee una cadena en la dirección `0x54`, una palabra vacía de RAM. Para ver la cadena de una etiqueta, da su dirección: `print/s &_text_time`. La regla es la del `char *` de C. `/s` quiere un puntero, y una etiqueta nombra el array, no un puntero a él.

(La instrucción `PUSH R2` no tiene valor inmediato, así que su línea es una sola palabra).

## Los puertos de E/S

Los puertos se pueden indicar por nombre además de por número. Todos los puertos de la especificación de Vircon32 tienen su nombre, como en la BIOS y en el `hw.inc` de los ejemplos. [`sessions/ports.cmd`](examples/tally/sessions/ports.cmd), tras `run 60`:

```text
v32sim> print TIM_FrameCounter
0x002/u: 61 (TIM_FrameCounter)
v32sim> print/d 0x002
0x002/d: 61 (TIM_FrameCounter)
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> print/d GPU_SelectedTexture
0x205/d: -1 (GPU_SelectedTexture)
v32sim> print/d INP_GamepadConnected
0x401/d: 0 (INP_GamepadConnected)
```

A diferencia de los registros y la memoria, un puerto tiene un formato por defecto que le sienta bien. El contador de fotogramas se muestra en decimal sin signo, y el color de borrado en hexadecimal, donde es fácil reconocer `0xFF400000` como el `COLOR_DARKBLUE` de `hw.inc`. `TIM_FrameCounter` es el número de fotogramas de la consola: 61 tras `run 60`, porque con StubBios el cartucho arranca en el fotograma 2 ([capítulo 1](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas)). La textura -1 es la textura de la BIOS, que contiene la fuente. `INP_GamepadConnected` vale 0: no hay ningún mando conectado al puerto seleccionado. Eso importa en [Pulsar botones a mano](#pulsar-botones-a-mano).

## Qué hay cargado: inventory

`inventory` lista la memoria que tiene la máquina y lo que hay cargado en ella:

```text
v32sim> inventory
v32sim system inventory
===================================
RAM:     4MiW
BIOS:    2kiW
  > VTEX #0 (480x328) at 0x10000956
CART:  195W
MEMC: NOT LOADED
```

4 mebipalabras de RAM (16 MiB, ya que una palabra son 4 bytes). La BIOS tiene su programa y una textura, la fuente. El cartucho son 195 palabras de programa, sin texturas ni sonidos propios. No hay tarjeta de memoria. Cuando las texturas o los sonidos de un juego no están donde los espera, `inventory` es lo primero que hay que comprobar.

## Valores en cada parada: display

`print` muestra un valor una vez. `display` lo añade a la **lista de visualización**, que v32sim imprime tras cada parada, para que puedas ver cómo cambian los valores mientras avanzas o continúas. Acepta los mismos argumentos y formatos que `print`, y `undisplay N` quita el elemento N. [`sessions/display.cmd`](examples/tally/sessions/display.cmd) vigila el contador de pulsaciones y el botón A:

```text
v32sim> label 0x00000002 presses
v32sim> display/d presses
[ 0] 0x00000002/d: 0 "presses"
v32sim> display/d INP_GamepadButtonA
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> break _count_presses
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

La lista va después de la línea de instrucción, numerada desde 0. Los elementos de visualización, a diferencia de las etiquetas y los puntos de ruptura, también se imprimen al hacer `quit`.

`INP_GamepadButtonA` da -3600. En Vircon32 el puerto de un botón no guarda "arriba" o "abajo", sino una cuenta de fotogramas. Un valor positivo es cuántos fotogramas lleva pulsado el botón; uno negativo, cuántos fotogramas han pasado desde que se soltó. -3600 es el mínimo, "sin tocar desde hace un minuto o más", que es lo que da un botón que nunca se ha pulsado.

## Pulsar botones a mano

La orden `gamepad` hace de mando. `gamepad 0 a` conmuta el botón A del mando 0: lo pulsa si está suelto y lo suelta si está pulsado. La sesión continúa:

```text
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

No ha pasado nada. Como mostraba `INP_GamepadConnected`, **el mando 0 no está conectado** cuando arranca v32sim, y un mando desconectado ignora sus botones, igual que una consola real ignora un puerto vacío. Conéctalo primero:

```text
v32sim> gamepad 0 connect
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: 1 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 2 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 3 (INP_GamepadButtonA)
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -1 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -2 (INP_GamepadButtonA)
```

(Cada `continue` volvió a detenerse en `_count_presses`; se omiten las líneas del punto de ruptura).

Pulsado, el botón da 1, "pulsado durante un fotograma". `_count_presses` cuenta una pulsación cuando el valor es exactamente 1, que es lo que comprueba la macro `PRESSED`, así que el contador pasó a 1 durante ese fotograma. Los fotogramas siguientes dan 2 y 3, y el contador se queda en 1 porque un botón mantenido es una sola pulsación. Al soltarlo da -1, y luego -2.

`gamepad` sin argumentos muestra todos los puertos de entrada del mando seleccionado, desde `INP_GamepadConnected` hasta `INP_GamepadButtonR`. `gamepad 0 up`, `left`, `b`, `start` y los demás funcionan como `a`. El capítulo 10 maneja los mandos desde un script, fotograma a fotograma, sin detenerse.

## El texto de la pantalla

Las últimas órdenes de la sesión quitan el botón de la lista de visualización y piden el texto de la pantalla:

```text
v32sim> undisplay 1
[ 0] 0x00000002/d: 1 "presses"
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
v32sim> console

  TIME    0

  PRESSES 1
```

`console` devuelve como texto lo que se dibujó con la fuente de la BIOS. No es reconocimiento de caracteres: v32sim se fija en cada vez que la GPU dibuja una región de la textura de la fuente de la BIOS y anota qué carácter es esa región. Una línea de texto mide 20 píxeles, así que las dos líneas en y = 20 e y = 60 salen con una línea en blanco entre ellas. Es la forma más rápida de comprobar qué imprimió un programa sin sacar una captura de pantalla, y el capítulo 11 muestra cómo los scripts la esperan y la comprueban. Aquí dice una pulsación y 0 segundos: la sesión solo ejecutó unos pocos fotogramas.

## Resumen

| Orden | Qué hace |
|---|---|
| `print reg` | los dieciséis registros |
| `print[/F] X` | un registro, una palabra de memoria, un puerto o un símbolo, en el formato F |
| `print [X]` | la palabra cuya dirección está en X |
| `print &NAME` | la dirección de un símbolo |
| `x[/F] X N` | N palabras (o, con `/D`, N instrucciones) desde X |
| `label ADDR NAME` | da nombre a una dirección; `label` lista, `unlabel N` quita |
| `display[/F] X` | imprime X en cada parada; `undisplay N` lo quita |
| `inventory` | RAM, BIOS, cartucho y tarjeta, y sus texturas y sonidos |
| `gamepad N connect`, `gamepad N BUTTON` | conecta un mando; conmuta un botón |
| `console` | el texto con la fuente de la BIOS que hay en la pantalla |

Direcciones: hasta 3 cifras hexadecimales es un puerto, más es memoria, `ram:0x..` es una palabra de RAM. `set` (visto aquí para registros) cambia valores; ese es el tema del capítulo 8.

El capítulo 5 trata de detenerse cuando ocurre algo, en lugar de en un sitio: puntos de vigilancia sobre registros, puertos y memoria, `until`, y cómo interactúan las paradas.

---

← [3. Una primera sesión](03-first-session.es.md) · [Índice](README.es.md) · [5. Detenerse donde quieras](05-stopping-where-you-want.es.md) →

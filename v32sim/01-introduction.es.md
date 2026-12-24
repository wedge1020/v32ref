[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo explica qué es v32sim, qué modela de la consola y qué deja fuera, hasta qué punto puedes fiarte de él, las tres formas en que lo usarás y dos detalles en los que se apoyan todos los capítulos posteriores: qué BIOS se ejecuta antes de tu cartucho y las dos formas de contar fotogramas. Hay una sola orden que escribir, al final; el capítulo [3](03-first-session.es.md) es donde empieza el trabajo de verdad. Si ya sabes qué es un simulador y quieres ponerte en marcha, salta a [Instalación](02-installing.es.md).

## Contenido

- [Qué es v32sim](#qué-es-v32sim)
- [Un simulador, no un emulador](#un-simulador-no-un-emulador)
- [Qué modela](#qué-modela)
- [Hasta qué punto puedes fiarte de él](#hasta-qué-punto-puedes-fiarte-de-él)
- [Tres formas de usarlo](#tres-formas-de-usarlo)
- [La BIOS y los dos recuentos de fotogramas](#la-bios-y-los-dos-recuentos-de-fotogramas)
- [Dónde se sitúa v32sim en la cadena de herramientas](#dónde-se-sitúa-v32sim-en-la-cadena-de-herramientas)
- [Qué no hace v32sim](#qué-no-hace-v32sim)

## Qué es v32sim

Vircon32 es una consola de fantasía: una máquina definida por una especificación, con una CPU de 32 bits, una GPU que dibuja regiones de texturas, un chip de sonido de 16 canales, cuatro mandos y una tarjeta de memoria ([el sistema en cifras](../asmref.es.md#referencia-rápida-del-sistema)). Su emulador oficial sirve para jugar. Te muestra la pantalla y reproduce el sonido, y eso es todo lo que te muestra: cuando un juego se porta mal, el emulador no puede decirte *por qué*.

**v32sim** es la otra mitad. Ejecuta los mismos cartuchos sobre un modelo de la misma máquina, pero en lugar de una ventana te da las entrañas de la máquina:

- un **depurador**: detente en cualquier instrucción, etiqueta o línea de código fuente; avanza una instrucción o una línea de C o de Lua cada vez; lee y cambia cualquier registro, palabra de memoria o puerto de E/S; detente cuando cambie un valor;
- un **banco de pruebas**: controla la máquina desde un script, pulsa botones del mando en fotogramas elegidos, comprueba valores y la pantalla, y termina con un estado de salida que un Makefile o un trabajo de integración continua puede usar;
- un **instrumento de medida**: cuántos de los 250.000 ciclos de un fotograma usa tu programa, cuántos píxeles le pide dibujar a la GPU, qué función es la más caliente, fotograma a fotograma.

Funciona igual para cualquier lenguaje que produzca un cartucho de Vircon32, porque todos acaban convertidos en el mismo código máquina. Lo que cambia con el lenguaje es cuánto puede decirte v32sim sobre *tu* código fuente: con solo el cartucho muestra instrucciones; con los archivos de depuración que escriben `v32as -g`, `v32cc -g`, `v32lua -g` o `v32c++ -g`, muestra tus etiquetas, funciones, líneas de código fuente y variables locales.

## Un simulador, no un emulador

A menudo se usan las dos palabras para lo mismo. En esta serie significan cosas distintas, y la diferencia explica la mayor parte de lo que v32sim hace y no hace.

Un **emulador** es para *jugar*. Tiene que verse y sonar bien y seguir el ritmo del tiempo real; cómo lo consigue es asunto suyo. El emulador oficial de Vircon32 dibuja con OpenGL, reproduce el sonido con OpenAL y lee tu teclado y tus mandos.

Un **simulador** es para *estudiar*. Tiene que calcular lo mismo que calcula la máquina, paso a paso, y dejarte mirar cada paso; no necesita ser rápido ni bonito. v32sim no tiene ventana ni altavoz. Calcula la imagen por software, para que una captura de pantalla muestre lo que mostraría la consola, y hace avanzar el estado del chip de sonido (qué sonido, qué canal, qué posición). También mezcla el sonido, pero solo hacia un archivo: `--audio=FILE` escribe un WAV (requiere v32sim 20261224-dev o posterior, capítulo [16](16-language-aids-and-traces.es.md#el-sonido-en-un-archivo-wav---audio)).

La consecuencia para ti: v32sim es donde *encuentras* un error, y el emulador es donde *disfrutas* del juego. Un cartucho que se ejecuta correctamente en v32sim se ejecuta correctamente en la consola, en lo que respecta a la CPU, la memoria y los puertos; si además *se ve* y *suena* bien sigue mereciendo la pena comprobarlo en el emulador.

## Qué modela

| Parte de la consola | En v32sim |
|---|---|
| **CPU** | las 64 instrucciones, los 16 registros y los tres internos (`IP`, `IR`, `IV`), la pila, los errores de hardware y el salto al manejador de errores de la BIOS, 15 millones de ciclos por segundo, la instrucción `wait` |
| **Memoria** | las cuatro páginas: RAM (4M palabras), BIOS, cartucho y tarjeta de memoria, con sus reglas de lectura y escritura |
| **Temporizador y RNG** | los contadores de fecha, hora, fotogramas y ciclos, y el generador de números aleatorios, tal como los calcula la consola |
| **GPU** | un renderizador por software de la pantalla de 640 x 360: borrado, dibujo de regiones con zoom, rotación y mezcla, el color de multiplicación y el **presupuesto de píxeles** por fotograma |
| **SPU** | los 16 canales y la tabla de sonidos: qué suena, dónde, a qué volumen y a qué velocidad; **sin audio en directo**, un archivo WAV con `--audio` |
| **Mandos** | cuatro, controlados por órdenes o por un script (no por tu teclado) |
| **Cartucho** | el programa, las texturas y los sonidos de un archivo `.v32`, comprobados como los comprueba la consola |
| **Tarjeta de memoria** | un archivo de tarjeta que se mantiene sincronizado con el programa, fotograma a fotograma, como hace el emulador |
| **Dispositivos de v32io** | el teclado y el ratón de la comunidad que se conectan a un puerto de mando, y los dispositivos del anfitrión de v32dev que se comunican a través de la tarjeta de memoria |

Dos partes de una sesión del depurador no forman parte de la consola: la **consola de texto**, que lee los caracteres de la fuente de la BIOS que dibuja un programa y los devuelve como texto (para que un script pueda comprobar lo que dice la pantalla), y los **estados guardados**, que congelan la máquina entera en un archivo.

## Hasta qué punto puedes fiarte de él

Un depurador que se equivoca sobre la máquina es peor que no tener ninguno. v32sim se comprueba frente a la **lógica oficial de la consola**: el código fuente `ConsoleLogic` del emulador oficial, compilado sin cambios en un conjunto de herramientas sin interfaz que el proyecto de v32sim llama el *oráculo*. Los mismos cartuchos se ejecutan en ambos y se comparan sus resultados, instrucción a instrucción y palabra de RAM a palabra de RAM: la CPU con secuencias de instrucciones aleatorias (*fuzzing*), el reloj, la temporización de los errores, la tarjeta de memoria, el temporizador y el RNG, la validación de cartuchos. El documento [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) del proyecto enumera cada caso.

Lo que difiere, según ese registro, es poco y conocido:

- el comportamiento que la consola deja en manos del ordenador anfitrión: `INT_MIN / -1`, y desplazamientos de 32 o más en anfitriones que no son x86-64;
- los píxeles exactos de la pantalla renderizada (el renderizador de v32sim es propio; el presupuesto, la mezcla y las posiciones coinciden, pero un píxel en el borde de un sprite rotado puede no coincidir).

Las instrucciones de coma flotante y la rotación de las regiones dibujadas salen iguales en cualquier ordenador anfitrión (requiere v32sim 20261224-dev o posterior); `--host-math` las deja en manos de la biblioteca de C y la CPU de tu ordenador, como haría una compilación de la lógica de la consola en él.

El capítulo 17 muestra cómo ejecutar tú mismo un cartucho en el oráculo, para el día en que sospeches de v32sim y no de tu programa.

> [!IMPORTANT]
> «Coincide con la consola» no es «coincide con lo que querías decir». La sorpresa más común en una primera sesión es que v32sim haga exactamente lo que dice el programa: un mando que no está conectado ignora sus botones, la RAM no es lo que suponías al arrancar (`--dirty-ram`, capítulo [9](09-scripts-and-batch-mode.es.md#ejecuciones-que-se-repiten), lo pone a prueba), una instrucción de coma flotante suma tan tranquila dos enteros. El capítulo [4](04-looking-at-the-machine.es.md) se encuentra con la primera de estas.

## Tres formas de usarlo

**1. Una sesión del depurador.** Inicia v32sim con un cartucho y ninguna otra opción, y se detiene en la primera instrucción que ejecutaría la consola y muestra un indicador `v32sim>`. Desde ahí pones puntos de ruptura, ejecutas, avanzas paso a paso y echas un vistazo. Son los capítulos 3 a 8.

```sh
v32sim bin/tally.v32
```

**2. Un script.** Las mismas órdenes, una por línea, en un archivo o en la entrada estándar, ejecutadas sin ti. Con `-q`, la salida es solo lo que pediste mostrar, y `expect` convierte una impresión en una comprobación que fija el estado de salida. Es el capítulo 9 en adelante.

```sh
v32sim -q bin/tally.v32 < sessions/first.cmd
```

**3. Una ejecución sin interfaz.** Sin ningún indicador: `-r` ejecuta el cartucho, `--fast` lo ejecuta tan rápido como permite el anfitrión en lugar de a 60 fotogramas por segundo, `--max-frames` lo detiene y otras opciones dicen qué informar al final. Esta es una ejecución completa del programa de los capítulos 3 y 4, con el botón A pulsado en dos tramos de fotogramas, mostrando el texto que dejó en la pantalla:

```sh
$ v32sim -q -r -x --fast --max-frames=200 --input='A@10-12,A@40-41' --console bin/tally.v32
  TIME    3

  PRESSES 2
$ echo $?
2
```

Doscientos fotogramas, más de tres segundos de tiempo de consola, tardaron una fracción de segundo; el programa contó dos pulsaciones de A y tres segundos; el estado de salida 2 dice que la ejecución terminó en el límite de fotogramas, no en un `hlt` (0) ni en un error de CPU (3). Cada una de esas opciones tiene su capítulo.

Las tres son un mismo programa. Una sesión puede hacer todo lo que hace un script, un script es una sesión escrita de antemano y una ejecución sin interfaz es un script sin nada que escribir.

## La BIOS y los dos recuentos de fotogramas

Cuando se enciende una consola Vircon32, la CPU no empieza en tu cartucho. Empieza en la **BIOS**, un pequeño programa en su propia página de memoria en `0x10000000`, que prepara la máquina y después salta a la primera palabra del cartucho, `0x20000000`. La BIOS contiene además la fuente y el manejador de errores de los que depende todo cartucho.

Hay dos programas de BIOS con los que te encontrarás:

| BIOS | De dónde sale | Antes de tu cartucho | Ante un error de CPU |
|---|---|---|---|
| **StandardBios** | el paquete del emulador oficial | muestra el logotipo de Vircon32 y reproduce un sonido durante unos 250 fotogramas (cuatro segundos) | un mensaje a pantalla completa con el error y tres números |
| **StubBios** | incluida con v32sim | nada: tu cartucho empieza en el fotograma 2 | el mismo mensaje, dispuesto sobre la cuadrícula de la fuente para que la consola de texto de v32sim pueda leerlo, más una línea `V32ERR` para los scripts |

StubBios se escribió para v32sim: deja la máquina exactamente en el estado en que la deja StandardBios cuando salta al cartucho (registros, puertos, regiones de la GPU, sonido, RAM; las pruebas de v32sim comparan ambas palabra a palabra), solo que antes. Los temporizadores son la única diferencia, así que un programa que inicializa sus números aleatorios a partir del contador de fotogramas o del reloj obtiene números distintos. Todo lo de esta serie se ejecuta con StubBios; el capítulo [2](02-installing.es.md#qué-bios) muestra cómo elige v32sim.

Como la BIOS se ejecuta primero, hay **dos formas de contar fotogramas**, y v32sim usa ambas:

- **Los fotogramas de consola** cuentan desde el encendido, BIOS incluida. El puerto `TIM_FrameCounter` cuenta así, y también `--max-frames`, `run N` y los números de fotograma de `--frame-stats`.
- **Los fotogramas de cartucho** cuentan desde el primer fotograma que ejecuta tu programa: el fotograma 0 es aquel en el que la BIOS cedió el control. La entrada programada (`--input`) y las capturas en fotogramas elegidos (`--screenshot-at`) cuentan así, para que un script de prueba no cambie cuando cambia la BIOS.

Con StubBios, los dos difieren en dos; con StandardBios, en unos 250. Cuando un número de fotograma de esta serie pueda ser cualquiera de los dos, se dice cuál.

## Dónde se sitúa v32sim en la cadena de herramientas

Toda herramienta de lenguaje para Vircon32 termina en el mismo sitio: un cartucho `.v32` y, si los pediste, los archivos de depuración a su lado.

```mermaid
flowchart LR
    lua[".lua"] -->|"v32lua -g"| asm[".asm"]
    c[".c"] -->|"v32cc -g"| asm
    cpp[".cpp"] -->|"v32c++ -g"| c
    asm -->|"v32opt (opcional)"| asm
    asm -->|"v32as -g"| vbin[".vbin"]
    vbin --> packrom
    packrom --> v32["cartucho .v32"]
    asm -.->|"v32as -g"| dbg["archivos de depuración<br/>.vbin.debug .vbin.sym .vbin.vars"]
    v32 --> emu["emulador de Vircon32<br/>(jugar)"]
    v32 --> sim["v32sim<br/>(depurar, probar, medir)"]
    dbg -.-> sim
```

| Archivo de depuración | Lo escribe | Le da a v32sim |
|---|---|---|
| `NAME.vbin.debug` | `v32as -g` (también el `assemble -g` oficial) | un mapa de direcciones a líneas de código fuente con etiquetas y nombres de función: `break _main`, `break game.c:40`, las líneas de código fuente en cada parada, `bt` |
| `NAME.vbin.sym` | `v32as -g` | los símbolos con sus direcciones y tamaños |
| `NAME.vbin.vars` | `v32as -g`, a partir de lo que `v32cc -g` y `v32lua -g` ponen en el ensamblador | las variables locales, sus tipos y dónde viven |
| `NAME.asm.sym` | `v32cc -g` | las variables globales de C con sus tamaños |

v32sim los encuentra por sí solo: junto al cartucho, en una carpeta `obj/` a su lado o por encima, o en la carpeta actual. Un cartucho compilado sin ellos se sigue ejecutando; simplemente ves direcciones en lugar de nombres. El capítulo 7 repasa cada lenguaje.

La consola que hay dentro de v32sim es también una biblioteca (`libv32core`, donde una palabra de la consola ocupa cuatro bytes de la memoria de tu ordenador), y el emulador v32emu está construido sobre ella.

## Qué no hace v32sim

- **No es un reproductor.** Ni ventana, ni sonido en directo, ni tu teclado o tu joystick. Usa el emulador para jugar.
- **No compila cartuchos.** Lee archivos `.v32`; los crean tu compilador, tu ensamblador y `packrom`.
- **No sustituye las reglas del hardware real por otras más amables.** Un cartucho que escribe en la ROM recibe el mismo error que le da la consola; el trabajo de v32sim es detenerse y mostrarte dónde.
- **No adivina lo que quería decir tu programa.** Sin archivos de depuración conoce direcciones e instrucciones, no variables. Una palabra de RAM es un número hasta que un archivo de depuración o una orden `label` le pone nombre (capítulo [4](04-looking-at-the-machine.es.md#etiquetas-y-símbolos)).

Siguiente: [instalar v32sim](02-installing.es.md).

---

[Índice](README.es.md) · [2. Instalación](02-installing.es.md) →

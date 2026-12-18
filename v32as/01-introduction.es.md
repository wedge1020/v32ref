[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo explica para qué máquina vas a programar, qué es `v32as` y en qué se diferencia del ensamblador que viene con Vircon32, por qué querrías escribir un juego en lenguaje ensamblador y qué programas intervienen entre tu archivo `.asm` y un cartucho ejecutándose en un emulador. Todavía no hay casi código que escribir; en el capítulo [3](03-hello-world.es.md) es donde construyes algo. Si ya conoces Vircon32 y quieres empezar cuanto antes, salta a [Instalación](02-installing.es.md).

No necesitas saber lenguaje ensamblador, ni Vircon32, ni cómo funciona una CPU. Sí necesitas saber programar en algún lenguaje: esta serie explica la máquina y el ensamblador, no qué es un bucle o una función. El capítulo [4](04-assembly-essentials.es.md) enseña el ensamblador que realmente vas a usar, y todo lo demás está en la [referencia del ensamblador](../asmref.es.md).

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es v32as](#qué-es-v32as)
- [Por qué escribir en ensamblador](#por-qué-escribir-en-ensamblador)
- [Las piezas en movimiento](#las-piezas-en-movimiento)
- [El modelo mental de un cartucho](#el-modelo-mental-de-un-cartucho)
- [Lo que v32as no hace](#lo-que-v32as-no-hace)

## Qué es Vircon32

Vircon32 es una *consola de fantasía*: una consola de videojuegos que nunca se fabricó como producto, definida en cambio por una especificación, con emuladores que la implementan. Como la máquina es pequeña, sencilla y está completamente especificada, puedes entenderla entera, lo cual es buena parte de su atractivo, y es la razón por la que escribir un juego completo en lenguaje ensamblador es algo razonable de intentar. La referencia completa del hardware está en la [referencia del ensamblador](../asmref.es.md) de este repositorio; las cifras que importan para programar juegos son estas (consulta su [Referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)):

| | |
|---|---|
| CPU | 32 bits, 15 millones de ciclos por segundo; a 60 fotogramas por segundo eso son **250,000 ciclos por fotograma** |
| Pantalla | **640 x 360** píxeles, **60 fotogramas por segundo** |
| Memoria | RAM de 4M palabras (16 MB); una ROM de cartucho de hasta 128M palabras (512 MB) |
| GPU | dibuja *regiones* rectangulares de *texturas* (cada una de hasta 1024 x 1024 píxeles, hasta 256 por cartucho, 4096 regiones por textura); un presupuesto de píxeles por fotograma de nueve pantallas completas |
| SPU | el chip de sonido: **16 canales**, 44,100 Hz, hasta 1024 sonidos por cartucho |
| Entrada | **4 mandos**, digitales: cruceta, A, B, X, Y, L, R y Start |
| Almacenamiento | una **tarjeta de memoria** de 256k palabras (1 MB) para partidas guardadas |

Cinco propiedades dan forma a todo lo que hay en esta serie.

**Está direccionada por palabras.** No hay bytes. Cada dirección, cada tamaño y cada celda de memoria es una *palabra* de 32 bits. Una instrucción ocupa una o dos palabras; un carácter de una cadena ocupa una palabra entera. Siempre que esta serie dé una dirección o un tamaño sin unidad, se refiere a palabras. Los únicos bytes que encontrarás están en los formatos de archivo (un archivo `.vbin` o `.v32` es una lista de palabras de 32 bits guardadas en cuatro bytes cada una).

**Un registro no tiene tipo.** La CPU tiene 16 registros generales, cada uno de 32 bits. Que esos 32 bits sean un entero, un flotante, un color o una dirección lo decide la *instrucción* que los usa: `iadd` los suma como enteros, `fadd` como flotantes. El ensamblador no puede comprobar que hayas usado la correcta; el capítulo [4](04-assembly-essentials.es.md#enteros-y-flotantes) muestra qué pasa cuando no lo haces.

**No hay sistema operativo.** La consola arranca un pequeño programa llamado *BIOS*, que muestra un logotipo y luego cede el control a tu cartucho. A partir de ese momento tu código es el dueño de la máquina. Se comunica con la GPU, la SPU y los mandos leyendo y escribiendo *puertos de E/S* numerados con las instrucciones `in` y `out`, y es responsable de llevar el control del tiempo.

**El fotograma es la unidad de tiempo.** Un juego es un bucle. Cada pasada lee la entrada, actualiza el juego, dibuja y luego ejecuta la instrucción `wait`, que detiene la CPU hasta que empieza el siguiente fotograma. Si el trabajo lleva más de 250,000 ciclos, el fotograma llega tarde y el juego se ralentiza. La referencia del hardware lo describe con precisión en [Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma); el capítulo [7](07-game-loop-and-timing.es.md) lo trata desde el punto de vista del programador.

**La memoria está dividida en cuatro lugares.** La RAM (lectura y escritura, donde residen tus variables y la pila), la BIOS (solo lectura), tu cartucho (solo lectura: el programa *y* sus datos constantes) y la tarjeta de memoria. Cada uno tiene su propio rango de direcciones, que se muestra en el [mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32). Que el cartucho sea de solo lectura tiene una consecuencia que verás en el capítulo [4](04-assembly-essentials.es.md#memoria-ram-rom-y-variables): una variable no puede ser un valor etiquetado dentro de tu programa; tiene que residir en la RAM.

Un programa de Vircon32 se distribuye como un **cartucho**, un archivo `.v32` que contiene el programa ensamblado, las texturas (`.vtex`) y los sonidos (`.vsnd`). El formato de archivo se describe en [ROM V32 empaquetada](../asmref.es.md#rom-v32-empaquetada), y el capítulo [3](03-hello-world.es.md#el-archivo-del-cartucho) abre uno.

## Qué es v32as

**v32as** es un ensamblador: lee lenguaje ensamblador, un archivo de texto en el que cada línea es una instrucción de máquina (o un dato), y escribe el programa binario, un archivo **VBIN**. La cadena de herramientas propia de Vircon32 tiene un ensamblador llamado `assemble`. `v32as` es un sustituto directo de él, escrito de forma independiente: **para el mismo código fuente escribe los mismos bytes**, y todo lo que acepta el ensamblador oficial, lo acepta. Eso está comprobado: el conjunto de pruebas de v32as compara su salida con la del ensamblador oficial, y `--standard` desactiva todas las extensiones para que puedas preguntarte "¿aceptaría esto la herramienta oficial?".

Además, añade cosas que hacen mucho más llevadero escribir un juego entero a mano:

| Añadido | Qué te aporta | Capítulo |
|---|---|---|
| un **preprocesador de macros** de verdad | `%macro` con operandos comprobados, `%if`, `%eval`, bucles `%rep`, `%define` de tipo función, `%include <...>` con una ruta de bibliotecas; el ensamblador oficial solo tiene `%define`, `%ifdef` y `%include` | [6](06-preprocessor-and-macros.es.md) |
| **directivas de cartucho** | `%title`, `%version`, `%texture`, `%sound` en el código fuente escriben el XML que necesita `packrom`, y `Make.sh` / `Make.bat` para ejecutar toda la compilación | [5](05-build-pipeline.es.md) |
| un lenguaje más amable | números `0b1010` y `2Ah`, literales de carácter (`'A'`), etiquetas `.local`, operandos `label+N`, mnemónicos sin distinción de mayúsculas | [4](04-assembly-essentials.es.md), [6](06-preprocessor-and-macros.es.md) |
| diagnósticos que señalan **tu** línea | un error dentro de una macro o de un archivo incluido apunta a la línea que escribiste, con la cadena de inclusiones y expansiones | [15](15-debugging.es.md) |
| **listados** y un modo interactivo | `-T` imprime la codificación de cada instrucción, `-i` ensambla lo que escribes | [3](03-hello-world.es.md), [15](15-debugging.es.md) |
| **archivos de depuración** para el simulador | `-g` escribe el mapa de direcciones a código fuente que lee `v32sim` | [15](15-debugging.es.md) |
| **objetos y un enlazador** | `-C` y `v32asld` para el ensamblado por separado | [16](16-advanced-features.es.md) |
| acceso a los registros internos de la CPU | `IP`, `IR`, `IV` mediante `mov`, para código que se modifica a sí mismo | [16](16-advanced-features.es.md) |

Todo lo de esa lista es una *extensión*: es a lo que recurres cuando escribes un juego. Un programa que no usa nada de ello se ensambla igual con `assemble`, y los programas de los capítulos 3 y 4 son en su mayoría de ese tipo.

Todo v32as está documentado en su [README](https://github.com/wedge1020/v32as/blob/main/README.md) y en la [guía de uso](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md), orientada a tareas. Esta serie es el *tutorial*: usa v32as para hacer juegos y explica por qué cada modismo es como es.

> [!NOTE]
> Algunas pequeñas cosas difieren incluso sin activar las extensiones. La más importante: un número con un cero a la izquierda (`0100`) es **octal** en v32as y **decimal** en el ensamblador oficial. v32as avisa de cada literal de ese tipo; no escribas ceros a la izquierda. La lista está en el README, en [`--standard`](https://github.com/wedge1020/v32as/blob/main/README.md#--standard-the-official-assembler-exactly).

## Por qué escribir en ensamblador

Vircon32 se puede programar de otras formas. Hay un compilador de C oficial, y la comunidad ha añadido [v32cc](../v32cc/README.es.md) (un compilador de C más completo), [v32cxx](../v32cxx/README.es.md) (C++) y **v32lua** (Lua, con una [serie de tutoriales](../v32lua/01-introduction.es.md) como esta). Todos producen ensamblador al final y a partir de ahí usan las mismas herramientas. Así que la pregunta honesta es: ¿por qué no usar uno de ellos?

Razones para escribir en ensamblador:

- **Lo ves todo.** No hay entorno de ejecución, ni bibliotecas que no hayas escrito tú, ni reservas de memoria ocultas. Cada instrucción es tuya, y lo que cuesta es una consulta en una tabla de la referencia. En una máquina con un presupuesto estricto de 250,000 ciclos por fotograma y un presupuesto de píxeles en la GPU, saber exactamente lo que cuesta un fotograma tiene valor.
- **Es pequeño.** Un juego completo cabe en unos pocos miles de palabras. Un programa compilado lleva consigo su entorno de ejecución (el tutorial de v32lua señala que un programa de Lua de tres líneas produce unas 12,000 líneas de ensamblador).
- **Te enseña la máquina.** Uses el lenguaje que uses después, entenderás lo que está haciendo, y podrás leer la salida del compilador, depurar a nivel de instrucción y escribir esa única rutina de un juego que tiene que ser rápida.
- **Es la base común.** Todos los lenguajes de Vircon32 acaban aquí, así que lo que aprendas se aplica a todos ellos; el capítulo [16](16-advanced-features.es.md#mezclar-con-la-salida-de-un-compilador) muestra ensamblador y código compilado en un mismo programa.

Razones para no hacerlo:

- **Es lento de escribir.** No hay expresiones (`x = a * b + c` son tres instrucciones y una decisión sobre registros), ni tipos, ni estructuras, ni variables locales con nombre. El preprocesador del capítulo [6](06-preprocessor-and-macros.es.md) cierra parte de esa brecha; no la cierra entera.
- **Los errores son silenciosos.** Usar una instrucción flotante con un entero produce un número, no un error. Olvidarte de guardar un registro cambia una variable en otro sitio. La primera mitad del capítulo [15](15-debugging.es.md) trata de cómo encontrar estos errores.
- **Un juego grande son muchas líneas.** Los capítulos posteriores construyen Pong, Snake y un scroller; cada uno tiene unos cientos de líneas. Eso es manejable. Diez veces eso no es divertido sin disciplina.

Si quieres un juego rápidamente, la [serie de Lua](../v32lua/01-introduction.es.md) es el camino más rápido. Si quieres saber *cómo funciona*, o te gusta este tipo de programación por sí misma, estás en el lugar adecuado. Esta serie construye los mismos tres juegos que la serie de Lua ([Pong](11-tutorial-pong.es.md), [Snake](12-tutorial-snake.es.md) y un [scroller](13-tutorial-scroller.es.md)), para que puedas compararlos.

## Las piezas en movimiento

Ensamblar es un paso de una cadena corta. Esto es todo lo que interviene desde el código fuente hasta la pantalla, con `v32as` haciendo el trabajo del `assemble` oficial y, opcionalmente, el del XML y el del script de compilación:

```mermaid
flowchart TD
    ASM["game.asm<br/>(con %title %texture %sound dentro)"]
    INC["archivos incluidos<br/>(.inc, lib/*.asm)"]
    PNG["imágenes PNG"]
    WAV["sonidos WAV"]
    V32AS["v32as"]
    VBIN["game.vbin<br/>(el programa)"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX["archivos .vtex"]
    VSND["archivos .vsnd"]
    PACK["packrom"]
    V32["game.v32<br/>(el cartucho)"]
    EMU["emulador de Vircon32"]
    SIM["v32sim<br/>(depurador / sin ventana)"]
    OPT["v32opt<br/>(opcional)"]
    OASM["gameOpt.asm"]

    ASM --> V32AS
    INC --> V32AS
    PNG -. "nombradas por %texture" .-> V32AS
    WAV -. "nombrados por %sound" .-> V32AS
    V32AS --> VBIN
    V32AS -- "--rom-xml" --> XML
    V32AS -- "--build-scripts" --> MAKE
    ASM -.-> OPT --> OASM -.-> V32AS
    PNG --> P2V --> VTEX
    WAV --> W2V --> VSND
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Paso a paso:

1. **Escribes `game.asm`** (y los archivos que incluye). Además de instrucciones, puede llevar directivas que describen el cartucho: su título, sus texturas y sus sonidos. (El [capítulo 5](05-build-pipeline.es.md#las-directivas-de-cartucho) las trata).
2. **`v32as` lo ensambla.** Primero se ejecuta el preprocesador (que expande macros, inclusiones y condicionales), luego se codifica cada línea y se escribe `game.vbin`: el programa, con una pequeña cabecera, como palabras de 32 bits. Con `--rom-xml` también escribe `game.xml`, la definición del cartucho que lee `packrom`, y con `--build-scripts` escribe `Make.sh` y `Make.bat`, que repiten toda la cadena con un solo comando.
3. **`png2vircon` y `wav2vircon`** convierten tus imágenes y sonidos a los formatos propios de la consola, `.vtex` y `.vsnd`. Las texturas y los sonidos *no están en el programa*: el programa solo los selecciona por número.
4. **`packrom`** lee el XML, que nombra el `.vbin`, los archivos `.vtex` y los archivos `.vsnd`, y los empaqueta en un único `game.v32`.
5. **El emulador** (o `v32sim`) ejecuta el archivo `.v32`: primero la BIOS y luego tu cartucho.
6. **Opcionalmente, `v32opt`** lee el ensamblador (preprocesado), escribe un `gameOpt.asm` más pequeño o más rápido, y los mismos pasos de ensamblado y empaquetado producen `gameOpt.v32`. El [capítulo 5](05-build-pipeline.es.md#la-compilación-optimizada-opt) explica cuándo fiarse de ello.

Quién proporciona cada programa:

| Programa | Origen | ¿Necesario? |
|---|---|---|
| `v32as` (y `v32asld`) | el ensamblador de esta serie | sí |
| `packrom`, `png2vircon`, `wav2vircon` | las **Dev Tools** oficiales | sí (los dos últimos solo si tienes texturas o sonidos) |
| un emulador | el **Emulator** oficial | sí, para jugar |
| `v32sim` | comunidad: simulador y depurador en modo texto | opcional, útil |
| `v32opt` | comunidad: optimizador de ensamblador | opcional |

Las herramientas oficiales se describen en la sección [Cadena de herramientas](../asmref.es.md#cadena-de-herramientas) de la referencia del hardware. El capítulo [2](02-installing.es.md) muestra cómo conseguir cada una.

> [!NOTE]
> Rara vez ejecutarás todos estos pasos a mano. `Make.sh` lo hace todo, y el capítulo [5](05-build-pipeline.es.md#scripts-de-compilación-generados) explica cómo hacerte cargo del script o sustituirlo por un Makefile. El capítulo [3](03-hello-world.es.md) hace la primera compilación a mano *a propósito*, una vez, para que veas qué hace cada herramienta y qué contiene cada archivo.

## El modelo mental de un cartucho

Ten esta imagen en la cabeza y te resultará fácil situar casi todo el resto de la serie.

```mermaid
flowchart LR
    subgraph ROM ["Cartucho (solo lectura)"]
        CODE["tu código y tus datos constantes"]
        TEX["texturas .vtex"]
        SND["sonidos .vsnd"]
    end
    subgraph CONSOLE ["Consola"]
        CPU["CPU + RAM (16 MB)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["mandos x4"]
        CARD["tarjeta de memoria (1 MB)"]
    end
    CODE --> CPU
    CPU -- "puertos out / in" --> GPU
    CPU -- "puertos out / in" --> SPU
    PAD -- "puertos in" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- **El cartucho es de solo lectura, y tu programa empieza en su primera palabra.** La CPU empieza a ejecutar en la primera palabra del programa, la dirección `0x20000000`. Por eso un programa empieza con su código de arranque (por convención, la etiqueta `_main`) y las rutinas van después. Las cadenas y tablas que escribes con `string` o `integer` pasan a formar parte de este programa de solo lectura.

- **Las variables residen en la RAM**, en direcciones que eliges tú. La RAM se pone a cero cuando la consola se reinicia. La pila reside en la parte alta de la RAM y crece hacia abajo, así que las variables en direcciones bajas están a salvo. El capítulo [4](04-assembly-essentials.es.md#memoria-ram-rom-y-variables) muestra cómo darles nombre.

- **Las texturas y los sonidos están numerados** en el orden de sus líneas `%texture` y `%sound`: la primera textura es la número 0, la segunda la número 1, y así sucesivamente. El nombre que das en la directiva se convierte en una constante que contiene ese número.

- **Dibujar es seleccionar y dar órdenes.** Para dibujar, seleccionas una textura y una *región* de ella (un rectángulo), fijas una posición y escribes un comando en el puerto de la GPU. Las regiones las defines tú, una vez, al arrancar ([capítulo 8](08-graphics.es.md)). No hay ninguna instrucción "dibujar sprite", solo puertos. Escribir un valor en un puerto con `out` *es* la forma de hacer casi todo: borrar la pantalla, reproducir un sonido, pedir un número aleatorio.

- **El tiempo son fotogramas.** Haces tu trabajo, dibujas y esperas con `wait` al siguiente fotograma ([capítulo 7](07-game-loop-and-timing.es.md)). La entrada se lee al principio del fotograma y no cambia durante él.

- **Guardar partida es la tarjeta de memoria**, un almacén aparte de 1 MB que lees y escribes como la RAM en otra dirección ([capítulo 14](14-data-tilemaps-and-saves.es.md#la-tarjeta-de-memoria)).

Para concretarlo, este es un programa completo: llena la pantalla de azul oscuro, en cada fotograma, para siempre (el capítulo [3](03-hello-world.es.md) lo compila y lo ejecuta).

```asm
_main:
    mov   R0, 0xFF400000            ; un color, 0xAABBGGRR: opaco, azul = 0x40
    out   GPU_ClearColor, R0        ; dice a la GPU qué color significa "borrar"

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; llena la pantalla con él
    wait                            ; se detiene hasta que empieza el siguiente fotograma
    jmp   _frame                    ; y empieza el siguiente
```

Seis líneas de instrucciones, de las cuales `mov` es la única que no tiene que ver con el hardware: todo lo demás es escribir en un puerto (`out`), esperar al fotograma (`wait`) o volver atrás (`jmp`). Fíjate en lo que *no* está: ninguna biblioteca, ninguna preparación, ningún `main` al que algo llame. La BIOS saltó a la primera instrucción, y eso fue todo.

## Lo que v32as no hace

Para ajustar las expectativas desde el principio:

- **No ejecuta tu programa.** Produce un binario. Ejecutarlo es tarea del emulador (o de `v32sim`); los capítulos de compilación muestran cómo hacer ambas cosas.
- **No admite expresiones en los operandos.** No puedes escribir `mov R0, WIDTH / 2 + 4` y que el ensamblador lo calcule por la CPU. El preprocesador puede calcular una constante en tiempo de ensamblado con `%eval` (capítulo [6](06-preprocessor-and-macros.es.md#definiciones-y-expresiones)); lo demás son instrucciones.
- **No comprueba tipos.** Un entero en una instrucción flotante es solo un número. El simulador y los hábitos de depuración del capítulo [15](15-debugging.es.md) son tu comprobador de tipos.
- **No reserva memoria por ti.** No hay ninguna directiva para "reservar una variable". Tú decides que `0x00` es la X del jugador y `0x01` la Y, y lo escribes en un bloque de líneas `%define`.
- **No sustituye a las demás herramientas.** `packrom`, `png2vircon` y `wav2vircon` son las oficiales, y se usan tal cual.

Siguiente: [instalar las herramientas](02-installing.es.md).

---

[Índice](README.es.md) · [2. Instalación](02-installing.es.md) →

[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo explica para qué estás programando, qué es `v32cc` y qué relación tiene con la herramienta `compile` que viene con Vircon32, cómo un archivo C se convierte en un cartucho, qué añade v32cc, por qué C es un buen lenguaje para una consola tan pequeña, y qué programa hace qué trabajo entre tu archivo `.c` y la pantalla. Todavía casi no hay código que escribir; el capítulo [3](03-hello-world.es.md) es donde construyes algo. Si ya conoces Vircon32 y quieres empezar cuanto antes, salta a [Instalación](02-installing.es.md).

No necesitas conocer Vircon32, su CPU ni el lenguaje ensamblador. Sí necesitas saber leer y escribir C sencillo: variables, funciones, `if` y bucles, arrays, structs y punteros. Esta serie enseña *C con v32cc en Vircon32*, no C desde cero. Dedica su tiempo a lo que es distinto aquí: qué hace la máquina con tus tipos, en qué convierte el compilador tu código y qué hacen las herramientas que lo rodean.

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es v32cc](#qué-es-v32cc)
  - [Su relación con el compile oficial](#su-relación-con-el-compile-oficial)
- [De un archivo .c a un cartucho](#de-un-archivo-c-a-un-cartucho)
- [Qué añade v32cc](#qué-añade-v32cc)
- [Por qué C en esta máquina](#por-qué-c-en-esta-máquina)
- [Las piezas](#las-piezas)
- [En qué se convierte una función de C](#en-qué-se-convierte-una-función-de-c)
- [Qué no hace v32cc](#qué-no-hace-v32cc)

## Qué es Vircon32

Vircon32 es una *consola de fantasía*: una consola de videojuegos que nunca se fabricó como producto, definida en cambio por una especificación, con emuladores que la implementan. La máquina es pequeña, sencilla y está completamente especificada, así que puedes entenderla entera. La [serie de ensamblador](../v32as/01-introduction.es.md#qué-es-vircon32) la describe con detalle y la [referencia de ensamblador](../asmref.es.md) es la referencia completa del hardware. Estas son las cifras que necesita un programador de C (consulta la [referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)):

| | |
|---|---|
| CPU | 32 bits, 15 millones de ciclos por segundo; a 60 fotogramas por segundo son **250.000 ciclos por fotograma** |
| Pantalla | **640 x 360** píxeles, **60 fotogramas por segundo** |
| Memoria | RAM de 4M palabras (16 MB); una ROM de cartucho de hasta 128M palabras (512 MB); la BIOS (de solo lectura) |
| GPU | dibuja *regiones* rectangulares de *texturas* (hasta 256 texturas por cartucho, cada una de hasta 1024 x 1024 píxeles); un presupuesto de píxeles por fotograma de nueve pantallas completas ([la GPU](../asmref.es.md#gpu)) |
| SPU | el chip de sonido: **16 canales**, 44.100 Hz, hasta 1024 sonidos por cartucho ([la SPU](../asmref.es.md#spu)) |
| Mandos | **4 mandos**, digitales: cruceta, A, B, X, Y, L, R y Start ([entrada](../asmref.es.md#input)) |
| Tarjeta de memoria | **256k palabras** (1 MB) para partidas guardadas ([la tarjeta](../asmref.es.md#memcard)) |
| Cartucho | un archivo `.v32`: el programa, las texturas (`.vtex`) y los sonidos (`.vsnd`) ([Packed V32 ROM](../asmref.es.md#rom-v32-empaquetada)) |

Cinco propiedades dan forma a un programa en C para ella.

**Todo es una palabra de 32 bits.** No hay bytes. Una dirección de la máquina nombra una palabra, y todos los tamaños se cuentan en palabras. En C eso significa que `char`, `short`, `int`, `long long`, `float`, `double` y cualquier puntero ocupan **una palabra**, y `sizeof` lo dice. Una cadena ocupa una palabra por carácter. El programa de abajo, `examples/intro/sizes.c`, dibuja una tabla de tamaños, para que no tengas que creértelo sin más:

![Los tamaños de los tipos escalares, un array y algunos structs, todos contados en palabras](images/ch01-sizes.png)

Un struct son sus miembros dispuestos en orden, una palabra cada uno (`struct Flags`: 2, `struct Sprite`: 4), y un struct que contiene otro los suma (`struct Enemy` es un `struct Sprite` más una palabra: 5). El capítulo [5](05-c-on-vircon32.es.md) parte de aquí.

**Solo hay enteros y números de coma flotante.** La CPU hace aritmética entera de 32 bits y aritmética de coma flotante de 32 bits en hardware. No hay enteros de 64 bits ni números de coma flotante de 64 bits: v32cc lee `long long` como un entero de 32 bits (con un aviso, que puedes ver al compilar `sizes.c`) y `double` como un `float`.

**No hay sistema operativo.** La consola arranca un pequeño programa llamado *BIOS*, que muestra un logotipo y cede el control a tu cartucho. A partir de ahí, tu código es dueño de la máquina. Habla con la GPU, la SPU y los mandos mediante funciones de las cabeceras oficiales (`video.h`, `input.h`, ...), que leen y escriben los puertos de E/S del hardware, y lleva el tiempo por su cuenta.

**El fotograma es la unidad de tiempo.** Un juego es un bucle. Cada pasada lee la entrada, actualiza el juego, dibuja y luego llama a `end_frame()`, que se detiene hasta que empieza el siguiente fotograma. Si el trabajo lleva más de 250.000 ciclos, el fotograma llega tarde y el juego se ralentiza. [Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma) lo describe con precisión, y el capítulo [6](06-game-loop-and-timing.es.md) lo trata desde el lado de C.

**La memoria está en cuatro sitios.** La RAM (lectura y escritura: tus variables y la pila), la BIOS (solo lectura), tu cartucho (solo lectura: el programa *y* sus datos constantes) y la tarjeta de memoria. Cada uno tiene su propio rango de direcciones, que se muestra en el [mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32). Que el cartucho sea de solo lectura le importa a un programador de C: un array global que modificas debe vivir en la RAM, y el compilador lo pone ahí, mientras que una tabla que nunca cambia puede quedarse en la ROM (capítulo [13](13-data-tilemaps-and-saves.es.md)).

## Qué es v32cc

**v32cc** es un compilador de C para Vircon32. Lee C y escribe lenguaje ensamblador para la CPU de la consola, y además es su propio enlazador: dale varios fuentes, objetos y archivos de biblioteca y los enlaza en un único programa. Es un solo programa pequeño escrito en C, sin dependencias, que se compila en unos segundos en Linux, macOS, Windows y los BSD.

Es el segundo compilador de C de la plataforma. El primero es el **`compile` oficial** de las DevTools oficiales de Vircon32, que lee el *dialecto Vircon32* de C: una buena parte de C con algunas diferencias deliberadas (no tiene `?:`, los arrays se declaran `int[4] table;`, etc.). v32cc se escribió para ocupar su lugar:

- Lee ese dialecto, con las cabeceras oficiales, sin cambios. Un programa que compila con `compile` compila con v32cc.
- Lee mucho C estándar más allá de él: `static`, `unsigned`, `?:`, tablas de saltos para `switch`, structs pasados y devueltos por valor, inicializadores designados, literales compuestos, funciones variádicas, `_Static_assert`, `_Generic` y más. `docs/CONFORMANCE.md` en el proyecto dice exactamente qué se cubre, de C89 a C23.
- Escribe ensamblador de la misma forma, con la misma convención de llamada y el mismo código de arranque, así que lo que produce se ejecuta en la misma consola y se enlaza con ensamblador escrito a mano ([la convención de llamada](../asmref.es.md#convención-de-llamada)).
- Alrededor del lenguaje, hace las tareas de una compilación que las herramientas oficiales te dejan a ti: escribe la definición del cartucho y los scripts de compilación a partir de indicaciones en tu código fuente, y compila varios archivos por separado.

Todo lo que escribe es texto que puedes leer. El lenguaje de toda esta serie es C normal, y la salida de v32cc es el tipo de ensamblador que la [serie de v32as](../v32as/README.es.md) te enseña a escribir a mano.

### Su relación con el compile oficial

La relación tiene dos caras, y vale la pena mantenerlas separadas.

**Con su propio nombre**, v32cc es un compilador de C. `v32cc game.c -o game.asm` compila C estándar con las cabeceras oficiales en la ruta de inclusión, escribe ensamblador en la sintaxis *mejorada* que lee `v32as` (etiquetas `.local`, operandos `label+N`) y trata las rarezas del dialecto oficial como lo hace C. Así es como esta serie compila todo.

**Como `compile`** es un sustituto directo. Ejecutado con ese nombre (un enlace o una copia llamada `compile`), o con `--stock-mode`, acepta la línea de órdenes del compilador oficial, escribe la sintaxis que lee el `assemble` oficial y sigue la interpretación del compilador oficial en los puntos donde el dialecto difiere de C: `Texture* a, b;` declara dos punteros, `==` compara structs, una variable global puede tener un inicializador en tiempo de ejecución, `>>` es lógico. Así, los scripts de compilación existentes funcionan sin cambios, y el `compile` oficial deja de hacer falta:

```sh
$ ln -s "$(command -v v32cc)" ~/bin/compile      # basta con un enlace: v32cc encuentra sus propias cabeceras
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
$ compile game.c -o game.asm                      # exactamente como antes
$ assemble game.asm -o game.vbin
```

Esto es solo un adelanto. El capítulo [16](16-replacing-the-stock-compiler.es.md) trata este modo a fondo: la tabla de todo lo que cambia, qué comprobar al portar un proyecto y cómo hacer crecer un proyecto oficial más allá del dialecto oficial sin salir de este modo.

> [!NOTE]
> v32cc es una herramienta de la comunidad, no forma parte de las DevTools oficiales. El proyecto está en [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). Se contrasta con el compilador oficial usando los propios programas de prueba del compilador oficial y los programas de los repositorios oficiales y de la comunidad (el `make realcheck` del proyecto). Esta serie describe **v32cc `20270101-release`**; cuando este texto y la herramienta no coincidan, fíate de la herramienta e infórmalo.

## De un archivo .c a un cartucho

Una compilación es una cadena de herramientas pequeñas, cada una con un trabajo. Esto es todo lo que interviene entre tu código fuente y la pantalla:

```mermaid
flowchart TD
    SRC["game.c<br/>indicaciones #title #texture #sound"]
    HDR["cabeceras oficiales<br/>video.h input.h audio.h ..."]
    PNG["imágenes PNG"]
    WAV["sonidos WAV"]
    CC["v32cc<br/>(compila y enlaza)"]
    ASM["obj/game.asm"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    OPT["v32opt<br/>(opcional)"]
    OASM["obj/gameOpt.asm"]
    AS["v32as<br/>(o assemble --standard)"]
    VBIN["obj/game.vbin<br/>(el programa)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX[".vtex"]
    VSND[".vsnd"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(el cartucho)"]
    EMU["emulador Vircon32"]
    SIM["v32sim<br/>(depurador / sin interfaz)"]

    SRC --> CC
    HDR -. "#include" .-> CC
    CC --> ASM
    CC --> XML
    CC --> MAKE
    ASM -.-> OPT --> OASM
    ASM --> AS
    OASM -.-> AS
    AS --> VBIN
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

1. **Escribes `game.c`.** Además de código, puede llevar *indicaciones de cartucho*: líneas `#title`, `#version`, `#texture` y `#sound` que dicen qué va en el cartucho ([capítulo 4](04-the-build-pipeline.es.md)).
2. **`v32cc` lo compila** a `obj/game.asm`. Cuando le das `--rom-xml obj/game.xml` también escribe la definición del cartucho que lee `packrom`, una segunda definición para la compilación optimizada (`gameOpt.xml`) y los scripts `Make.sh` y `Make.bat`, que repiten toda la cadena con una sola orden.
3. **`v32opt`**, si está instalado, lee el ensamblador y escribe un `gameOpt.asm` más pequeño y rápido: se construye un *gemelo* optimizado del cartucho junto al normal. v32cc en sí no optimiza; solo puede contarle a `v32opt` lo que sabe ([capítulo 18](18-advanced-features.es.md)).
4. **`v32as`** convierte el ensamblador en un `.vbin`, el código máquina. (El `assemble` oficial hace el mismo trabajo si se le pidió a v32cc una salida `--standard`.)
5. **`png2vircon` y `wav2vircon`** convierten tus imágenes y sonidos a los formatos de la consola. El programa no los contiene: los selecciona por número.
6. **`packrom`** lee el XML, que nombra los archivos `.vbin`, `.vtex` y `.vsnd`, y empaqueta un único `game.v32`.
7. **El emulador** (o `v32sim`) ejecuta el `.v32`: primero la BIOS y luego tu cartucho.

Quién proporciona cada programa:

| Programa | De dónde | ¿Hace falta? |
|---|---|---|
| `v32cc` | **la herramienta de esta serie** | sí |
| `assemble`, `packrom`, `png2vircon`, `wav2vircon`, `compile` | las **DevTools** oficiales | `packrom` sí; los conversores para texturas y sonidos; `assemble` solo sin v32as; `compile` nunca |
| un emulador | el **Emulator** oficial | para jugar |
| `v32as` | comunidad: el ensamblador, el destino por defecto de v32cc | sí (o `assemble`) |
| `v32sim` | comunidad: simulador en modo texto, depurador y ejecutor sin interfaz | opcional, muy útil |
| `v32opt` | comunidad: optimizador de ensamblador | opcional |

El capítulo [2](02-installing.es.md) muestra cómo conseguir cada uno.

> [!NOTE]
> Rara vez ejecutarás los pasos a mano. `Make.sh` lo hace todo, y el capítulo [4](04-the-build-pipeline.es.md) lo lee línea a línea. El capítulo [3](03-hello-world.es.md) hace la primera compilación a mano *a propósito*, una vez, para que veas qué hace cada herramienta y qué contiene cada archivo.

## Qué añade v32cc

Comparado con el compilador oficial, todo en un mismo sitio. La columna *oficial* es lo que hace el `compile` oficial v26.11.05; los ejemplos son mensajes de error reales obtenidos al ejecutarlo.

| | El `compile` oficial | v32cc |
|---|---|---|
| **Lenguaje** | el dialecto Vircon32: sin `?:` (`character '?' is not a valid identifier start`), sin `static`, `unsigned`, `inline`, sin funciones variádicas ni inicializadores designados, arrays solo como `int[4] table;` (`arrays need to be declared as 'type[n] name'`), sin exponente en las constantes de coma flotante | acepta todo eso, **y** el propio dialecto: tanto `int[4] table;` como `int table[4];` funcionan. Structs por valor, literales compuestos, `_Static_assert`, `_Generic`, extensiones de GNU |
| **`main`** | no debe devolver ningún valor (`function "main" cannot return any value`) | `int main( void )` o `void main( void )` |
| **Archivos** | un fuente por ejecución | varios fuentes en una orden, o compilación separada en objetos `.v32o` y bibliotecas `.v32a`, con archivos de dependencias (`-MD`); el enlazado elimina el código muerto e informa de los símbolos no definidos y duplicados con archivo y línea ([capítulo 14](14-multi-file-projects.es.md)) |
| **El cartucho** | escribes a mano el XML y el script de compilación | `#title`, `#version`, `#texture`, `#sound` en el código fuente; `--rom-xml` escribe la definición, y `Make.sh` / `Make.bat` (o un Makefile) la compilación ([capítulo 4](04-the-build-pipeline.es.md)) |
| **Calidad del código** | conserva todas las variables globales, se usen o no, y algunas funciones de cabecera que nada llama | enlaza el programa entero y descarta lo que nada alcanza; tablas de saltos para sentencias `switch` densas; volcado de registros a memoria para expresiones profundas |
| **Optimización** | ninguna | ninguna por sí mismo, pero `-O1` y superiores anotan el ensamblador con indicaciones para `v32opt`, y el código fuente puede pedir `#pragma unroll`, `inline` y `__attribute__((always_inline, hot, cold))` ([capítulo 18](18-advanced-features.es.md)) |
| **Biblioteca de C** | solo las cabeceras oficiales (`print_at`, `malloc`, `itoa`, ...) | las cabeceras oficiales y, con `--hosted`, una biblioteca de C de verdad: `printf`, `malloc`, `<string.h>`, `<stdlib.h>`, `<math.h>`, un terminal de texto, curses, archivos en la tarjeta de memoria ([capítulo 15](15-the-c-library.es.md)) |
| **Depuración** | `-g` escribe un mapa de líneas | `-g` escribe marcadores para `v32sim`, que entonces depura a nivel de C: puntos de ruptura en líneas de C, variables por nombre ([capítulo 17](17-debugging.es.md)) |
| **Diagnósticos** | un error detiene la compilación | avisos con *tipos* que puedes activar y desactivar o convertir en errores (`-Wall`, `-Wno-long-long`, `--warn-error=...`) |
| **Ensamblador** | la sintaxis del `assemble` oficial | dos dialectos: el predeterminado (mejorado, para `v32as`) y `--standard` (el que lee el `assemble` oficial); ambos se ensamblan en un programa idéntico |
| **Línea de órdenes** | `compile` | la misma, como `compile` o con `--stock-mode`; muchas más opciones con su propio nombre |

Lo que v32cc conserva es igual de importante: las cabeceras oficiales, sin modificar y en la ruta de inclusión por defecto; los bloques `asm { "..." }`; los archivos de datos `embedded`; la convención de llamada y el código de arranque oficiales; y la interpretación oficial de `NULL`, que vale **-1**, de modo que un puntero es verdadero cuando es distinto de `NULL` (`--null 0` lo cambia). Un programa oficial compila tal cual.

Una forma rápida de ver la diferencia es darle a ambos compiladores el mismo archivo pequeño:

```c
static int count;

int pick( int a, int b )
{
    return a > b ? a : b;
}

int main( void )
{
    unsigned n = 3;
    count = pick( 1, 2 ) + n;
    return count;
}
```

```sh
$ compile ex.c -o ex.asm                  # el compilador oficial
ex.c:5:19: fatal error: character '?' is not a valid identifier start
compile: error: compilation terminated
$ v32cc ex.c -o ex.asm                    # v32cc
$
```

El compilador oficial se detiene en lo primero que no conoce. v32cc no dice nada, porque no hay nada que decir.

## Por qué C en esta máquina

El SDK oficial de Vircon32 es una biblioteca de C con funciones para la GPU, la SPU, la entrada, la tarjeta de memoria y el tiempo, y el compilador oficial lee C, así que C es el lenguaje nativo de la plataforma. Además encaja con la máquina, por varias razones.

- **Está cerca del metal, y puedes ver lo cerca que está.** `a + b` con `int` es un solo `iadd`; una llamada a función es apilar los argumentos y un `call`. No hay sistema en tiempo de ejecución, ni recolector de basura, ni reservas de memoria ocultas tras una sentencia, así que el coste de una línea es el coste de las instrucciones que puedes leer en el archivo `.asm`.
- **El hardware es predecible.** La CPU no tiene caché ni segmentación (*pipeline*): cada instrucción tiene un coste fijo que figura en la referencia, así que «¿cuánto cuesta esto?» tiene una respuesta que puedes medir frente al presupuesto de 250.000 ciclos por fotograma.
- **Los juegos son datos más funciones.** Un array de structs para las entidades, una tabla para el mapa de tiles o las regiones de los sprites, una función por tarea, una variable de estado en el bucle principal: esa es la forma de la mayoría de los juegos en esta consola, y es la forma de los juegos de esta serie (Pong, Snake y un scroller, capítulos [10](10-tutorial-pong.es.md) a [12](12-tutorial-scroller.es.md)). Están diseñados como mejor le sienta al C normal, y no son ports de las versiones en ensamblador, Lua o C++ de las series hermanas.
- **Las herramientas se encuentran en C.** El SDK es C, los programas de Vircon32 de otras personas son C, y los demás lenguajes para la consola se apoyan en él: v32cxx escribe C que v32cc puede compilar.

Elegir entre los lenguajes de la comunidad es, sobre todo, elegir cuánta maquinaria quieres entre tú y la máquina:

| Serie | Lenguaje | Qué es | Lo eliges cuando |
|---|---|---|---|
| [v32as](../v32as/README.es.md) | ensamblador | el propio ensamblador; cada instrucción es tuya | quieres saber exactamente qué se ejecuta, o afinar a mano |
| **v32cc** | **C** | un compilador a ensamblador: structs, arrays, funciones, nada oculto | quieres un lenguaje pequeño, rápido y predecible con todo el SDK |
| [v32cxx](../v32cxx/README.es.md) | subconjunto de C++ | un transpilador a C: clases, funciones virtuales, constructores, contenedores | piensas en objetos y quieres RAII |
| [v32lua](../v32lua/README.es.md) | subconjunto de Lua | un compilador a ensamblador: valores dinámicos, tablas, cadenas | quieres scripting rápido, o traer un cartucho de PICO-8 o TIC-80 |

Los cuatro terminan igual, en ensamblador ensamblado por las mismas herramientas y empaquetado por el mismo `packrom`, así que puedes combinar lo que aprendas: la salida de v32cc es lo que enseña la serie de ensamblador, y el C que escribe v32cxx lo compila v32cc ([capítulo 4 de v32cxx](../v32cxx/04-the-build-pipeline.es.md)).

## Las piezas

Esta es cada pieza, en el orden en que la atraviesan los datos, con para qué sirve y por qué es un programa aparte.

**El compilador: `v32cc`.** Entra C y sale ensamblador (y, opcionalmente, el XML del cartucho y los scripts de compilación). Hace el preprocesado, el análisis sintáctico, la comprobación de tipos con avisos, la generación de código y el enlazado. Su salida es un único archivo `.asm` para todo el programa, tras eliminar todas las funciones y variables globales que nada alcanza.

**El ensamblador: `v32as`, o el `assemble` oficial.** El ensamblador es texto; la consola ejecuta binario. El ensamblador convierte cada instrucción en una o dos palabras de 32 bits y escribe un archivo `.vbin`: el programa. La salida predeterminada de v32cc usa etiquetas `.local` y operandos `label+N` que solo lee v32as; `--standard` da la sintaxis oficial para el `assemble` oficial. Una vez ensamblados, los dos programas son idénticos.

**Los conversores: `png2vircon` y `wav2vircon`.** La GPU no lee archivos PNG, y la SPU no lee archivos WAV. Los conversores escriben los formatos propios de la consola: una textura `.vtex` (un mapa de bits de hasta 1024 x 1024 píxeles) y un sonido `.vsnd` (muestras). Son herramientas oficiales.

**La definición de la ROM (XML).** Un cartucho es más que un programa: es el programa, hasta 256 texturas y hasta 1024 sonidos, un título y una versión. Un pequeño archivo XML enumera qué archivos `.vbin`, `.vtex` y `.vsnd` lo forman, en orden, y *el orden es la numeración*: la primera `<texture>` es la textura 0, que es la que selecciona `select_texture( 0 )`. Por eso existe la indicación `#texture NAME "file.png"`: convierte `NAME` en una macro para el índice y escribe el XML de forma que los dos no puedan discrepar.

**El empaquetador: `packrom`.** Lee el XML y escribe el cartucho, un archivo `.v32` con una cabecera y los tres tipos de datos ([Packed V32 ROM](../asmref.es.md#rom-v32-empaquetada)). Comprueba los tamaños y las cantidades frente a los límites de la consola.

**La BIOS.** Un programa fijo en la memoria de solo lectura de la consola. Al encenderla se ejecuta primero: muestra el logotipo (durante unos 250 fotogramas en la BIOS estándar) y luego salta al inicio de tu cartucho. También proporciona una **textura de fuente** (la textura número -1) con la que dibuja `print_at`, para que puedas imprimir texto sin una textura propia ([texto de la BIOS](../asmref.es.md#texto-de-la-bios)). No tienes que compilar la BIOS (`-b` crea una si alguna vez la quieres); el emulador trae la estándar.

**Código de arranque y `main`.** v32cc empieza cada programa con `call __function_main` y `hlt`: llamar a `main` y detener la CPU si retorna. Si el programa tiene variables globales, unas pocas instrucciones antes de la llamada ponen a cero sus palabras (requiere v32cc `20261218-dev` o posterior). No hay nada más: ni `argc` ni `argv`, ni constructores estáticos, ni manejadores de `exit`. Así, las variables globales sin inicializador empiezan valiendo cero. El `main` de un juego es un bucle que nunca retorna.

**Las cabeceras oficiales: la API de la consola.** `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h` y `string.h` son cabeceras de C normales, y las funciones que contienen son funciones de C normales cuyo cuerpo son una o dos líneas de ensamblador en línea. `select_texture( n )` es `out GPU_SelectedTexture, R0`; `end_frame()` es `wait`. Por eso la API es tan fácil de entender: detrás de ella no hay nada más que los puertos del hardware. Las cabeceras vienen con v32cc, sin modificar, en la ruta de inclusión por defecto:

| Cabecera | Qué te da | Capítulo |
|---|---|---|
| `video.h` | texturas, regiones, dibujo, colores, `print_at`, `clear_screen` | [7](07-graphics.es.md) |
| `input.h` | los mandos: `gamepad_left()`, `gamepad_button_a()`, ... | [8](08-input.es.md) |
| `audio.h` | sonidos y los 16 canales: `play_sound`, volumen, bucles | [9](09-sound.es.md) |
| `time.h` | `end_frame()`, los contadores de fotogramas y de ciclos, la fecha y la hora, `sleep` | [6](06-game-loop-and-timing.es.md) |
| `memcard.h` | la tarjeta de memoria: firma, `card_read_data`, `card_write_data` | [13](13-data-tilemaps-and-saves.es.md) |
| `misc.h` | `memcpy`, `memset`, `malloc`, `free`, `rand`, `srand` | [5](05-c-on-vircon32.es.md) |
| `math.h` | `sin`, `cos`, `sqrt`, `pow`, `floor`, `min`, `max`, `abs`, ... | [5](05-c-on-vircon32.es.md) |
| `string.h` | `strlen`, `strcpy`, `itoa`, `ftoa`, `isalpha`, ... | [5](05-c-on-vircon32.es.md) |

> [!NOTE]
> Estas cabeceras *no* son C ISO. `strcpy` no devuelve nada, las cadenas son `int*`, `memset` no devuelve nada y `exit()` no recibe argumentos. Un programa que quiera la biblioteca ISO la pide con `--hosted` ([capítulo 15](15-the-c-library.es.md)); las cabeceras de la consola siguen disponibles en ambos casos.

## En qué se convierte una función de C

Ten esta imagen en la cabeza y el resto de la serie será fácil de situar. Esta es una función pequeña y un `main` que la llama (`examples/intro/clamp.c`):

```c
// Mantiene value dentro del rango lo..hi.
int clamp( int value, int lo, int hi )
{
    if( value < lo )
        return lo;
    if( value > hi )
        return hi;
    return value;
}
```

y esto es lo que `v32cc` escribe para ella, tal como aparece en `obj/clamp.asm` (comentarios añadidos):

```asm
__function_clamp:
  push BP                  ; el prólogo estándar: guarda el puntero de marco del llamante
  mov BP, SP               ;   y crea el marco de esta función
  mov R0, [BP+2]           ; value es el argumento 0, en [BP+2]
  mov R1, [BP+3]           ; lo es el argumento 1
  ilt R0, R1               ; R0 = value < lo   (menor que entero)
  jf R0, .if_9_end         ; salta si es falso: se salta el return
  mov R0, [BP+3]           ; return lo: el resultado va en R0
  jmp .return
.if_9_end:
  mov R0, [BP+2]
  mov R1, [BP+4]           ; hi es el argumento 2
  igt R0, R1               ; R0 = value > hi
  jf R0, .if_10_end
  mov R0, [BP+4]           ; return hi
  jmp .return
.if_10_end:
  mov R0, [BP+2]           ; return value
.return:
  mov SP, BP               ; el epílogo: descarta el marco,
  pop BP                   ;   restaura el puntero de marco del llamante
  ret                      ;   y vuelve al llamante
```

El llamante, en `main`, construye los argumentos en la pila y la llama:

```asm
  mov R0, [BP-1]           ; x es una variable local, en [BP-1]
  iadd R0, 3
  mov [SP], R0             ; argumento 0 en [SP]
  mov R0, 0
  mov [SP+1], R0           ; argumento 1 en [SP+1]
  mov R0, 600
  mov [SP+2], R0           ; argumento 2 en [SP+2]
  call __function_clamp
  mov [BP-1], R0           ; el resultado vuelve en R0
```

Hay tres cosas que ver. Una función de C es una **etiqueta** (`__function_NAME`) con un marco alrededor del código. Los argumentos viajan **en la pila**, no en registros, y ningún registro sobrevive a una llamada, que es por lo que incluso esta función diminuta vuelve a cargar `value` desde la pila: [la convención de llamada](../asmref.es.md#convención-de-llamada) es la oficial, y es lo que permite enlazar el código de v32cc con el del compilador oficial y con ensamblador escrito a mano. Y cada sentencia es un puñado de cargas, una operación y un almacenamiento. No es código ajustado: v32cc genera ensamblador sencillo y predecible y deja el ajuste a `v32opt`. Para todo este programa, el `.vbin` del gemelo optimizado ocupa 692 bytes frente a 888, y entre otras cosas convierte cada `return` de un parámetro en un movimiento entre registros:

```asm
  jf R0, .if_9_end
    MOV R0, R1             ; v32opt: R1 ya contiene lo
  jmp .return
```

El capítulo [3](03-hello-world.es.md#leer-el-ensamblador-generado) lee un programa generado completo, línea a línea.

## Qué no hace v32cc

Para ajustar las expectativas desde el principio. El README del proyecto y [NOTES.md](https://github.com/wedge1020/v32cc/blob/main/NOTES.md) son la referencia; estos son los puntos que importan para los juegos.

- **No optimiza.** Con `-O0` o con `-O3` el código es el mismo; `-O1` y superiores solo añaden comentarios para `v32opt`. Si un fotograma es demasiado lento, las soluciones están primero en tu algoritmo y después en `v32opt` (capítulo [18](18-advanced-features.es.md)).
- **No tiene bytes.** Todos los tipos son una palabra de 32 bits: `sizeof( char ) == sizeof( int ) == sizeof( long long ) == sizeof( double ) == 1`. Un `char` normal es una palabra entera y no da la vuelta; `signed char`, `unsigned char`, `short`, `unsigned short` e `int8_t` a `uint16_t` sí dan la vuelta a 8 y 16 bits, pero siguen ocupando una palabra cada uno. Un array de 1.000 `char` son 1.000 palabras, así que empaqueta los datos de otra forma si la memoria importa.
- **`long long` es de 32 bits y `double` es un número de coma flotante de 32 bits.** Cada uso de `long long` da un aviso (`-Wlong-long`), pero `int64_t` y `uint64_t` son typedefs silenciosos de 32 bits, así que el código que espera 64 bits compila y se comporta mal.
- **El código de arranque solo pone a cero las globales**; el resto de la RAM queda como lo dejó la BIOS, y **la división entre cero provoca una excepción** en la CPU.
- **Rechaza parte de C, con un diagnóstico:** `asm` a nivel de archivo, `goto` calculado y direcciones de etiquetas (`&&label`), arrays de longitud variable y `_Complex`. `_Alignas` se comprueba y se ignora, ya que todo objeto ocupa un número entero de palabras.
- **No hay biblioteca de C salvo que la pidas.** Sin `--hosted` tienes las cabeceras oficiales y nada más: no hay `printf`, y `malloc` es el oficial de `misc.h`. Con ella obtienes una biblioteca *hosted* hecha para una consola sin terminal ni sistema de archivos, así que `stdout` pasa por un gancho y los archivos viven en memoria o en la tarjeta.
- **No es el compilador oficial.** Está escrito para leer lo que lee el oficial, pero no copia sus diagnósticos y acepta más. Un programa que compila con v32cc puede no compilar con `compile` si usa `static`, `?:`, `int main`, etc. Cíñete al dialecto si necesitas compilar con ambos.
- **Es un trabajo en curso.** `NOTES.md` tiene la lista de pendientes: un `long long` de 64 bits de verdad, `goto` calculado, `asm` a nivel de archivo.

Lo siguiente: [instalar las herramientas](02-installing.es.md).

---

[Índice](README.es.md) · [2. Instalación](02-installing.es.md) →

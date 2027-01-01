[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos de Vircon32 con v32cc

Una serie de tutoriales y referencia para escribir juegos para la consola de fantasía [Vircon32](http://www.vircon32.com/) en **C**, usando **v32cc**, un compilador de C escrito para la consola que ocupa el lugar de la herramienta oficial `compile`. Lee el dialecto de C de Vircon32 que lee el compilador oficial, sin cambios y con las cabeceras oficiales, y mucho C estándar más allá de él: `static`, `unsigned`, `?:`, tablas de salto de `switch`, structs pasados y devueltos por valor, inicializadores designados, literales compuestos, funciones variádicas, `_Static_assert`, `_Generic` y más. Alrededor del lenguaje añade lo que necesita un proyecto de juego: **pistas de cartucho** en el código fuente (`#title`, `#texture`, `#sound`) a partir de las cuales te escribe el **XML de definición de la ROM** y los **scripts de compilación**, **compilación separada** con objetos, archivos de biblioteca y archivos de dependencias, una **biblioteca de C** opcional (`printf`, `malloc`, archivos en la tarjeta de memoria), **información de depuración** para v32sim y **pistas para el optimizador v32opt**.

La serie enseña todo el camino: obtener e instalar las herramientas, compilar un primer cartucho a mano y luego de forma automática, el proceso de compilación, el C tal como lo ofrece v32cc en una máquina de palabras de 32 bits, el bucle de juego, los gráficos, la entrada y el sonido, tres juegos completos, los datos y la tarjeta de memoria, los proyectos de varios archivos, la biblioteca de C, el uso de v32cc como sustituto directo de `compile`, la depuración y la optimización.

Esta serie forma parte de **v32ref**, una colección más amplia de documentación y tutoriales para las v32tools: consulta la [visión general](../README.es.md). El hardware y el conjunto de instrucciones se documentan una sola vez, en la [referencia del lenguaje ensamblador](../asmref.es.md), y los capítulos enlazan con ella.

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar, y sabes leer y escribir C sencillo: variables, funciones, `if` y bucles, arrays, structs y punteros. No necesitas conocer Vircon32, su CPU ni sus chips de gráficos y sonido. El objetivo es que pongas un cartucho en marcha rápido *y* que entiendas las piezas: qué hace la consola en cada fotograma, qué hace cada herramienta de la compilación y por qué, en qué se convierte tu C, y qué tiene que hacer tu programa por sí mismo porque nadie más lo hará. Cuando algo vaya mal, deberías saber dónde mirar.

No es un curso de C. Enseña *C con v32cc en Vircon32*: el C que necesita un juego, explicado donde la máquina lo hace distinto (cada tipo ocupa una palabra de 32 bits, `NULL` es -1, no hay `malloc` a menos que pidas la biblioteca), las cabeceras propias de la consola y las herramientas que rodean al compilador. Si ya haces juegos con el `compile` oficial, la serie muestra qué cambia cuando v32cc ocupa su lugar, y qué ganas.

Los tres juegos (Pong, Snake y un juego de desplazamiento lateral) están diseñados de la forma que mejor encaja con el C sencillo: structs y arrays de structs, funciones que trabajan sobre ellos, tablas y una máquina de estados en el bucle principal. No son adaptaciones de las versiones en ensamblador, Lua o C++; las series hermanas construyen las suyas: [v32as](../v32as/README.es.md) (ensamblador), [v32lua](../v32lua/README.es.md) (Lua) y [v32cxx](../v32cxx/README.es.md) (C++). La salida de v32cc es el tipo de ensamblador que la serie de v32as te enseña a escribir a mano, y el C que genera v32cxx también se puede compilar con v32cc.

## Orden de lectura

Lee los cuatro primeros capítulos en orden. Después, los capítulos 5 y 6 son el lenguaje y el fotograma, del 7 al 9 la caja de herramientas del juego, del 10 al 12 proyectos completos, y el resto profundiza.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Vircon32 en pocas palabras, qué es v32cc y cómo se relaciona con el `compile` oficial, la cadena de herramientas de `.c` a `.v32`, lo que añade, las piezas |
| 2 | [Instalación](02-installing.es.md) | Las herramientas oficiales y el emulador, v32cc desde un zip de versión o desde el código fuente (make, CMake, MSYS2), dónde encuentra sus cabeceras y bibliotecas, la elección del ensamblador, las herramientas opcionales, una lista de comprobación, solución de problemas |
| 3 | [Hola, mundo](03-hello-world.es.md) | Un primer cartucho construido a mano (compilar, ensamblar, escribir el XML, empaquetar), luego con el XML y el script de compilación generados; leer el ensamblador generado; texto que se mueve |
| 4 | [El proceso de compilación](04-the-build-pipeline.es.md) | Las pistas de cartucho, la definición de ROM generada, `Make.sh` / `Make.bat` paso a paso, el gemelo optimizado, v32as o el `assemble` oficial (`--standard`), reglas de rutas, estructuras de proyecto, otros formatos multimedia (MEDIAtoVIRCON), un Makefile generado o escrito a mano |
| 5 | [C en Vircon32](05-c-on-vircon32.es.md) | La máquina de palabras: tipos y `sizeof`, `char` y cadenas, `NULL`, enteros, floats y conversiones, structs y arrays, `const` y la ROM, lo que acepta v32cc más allá del dialecto oficial, avisos, las cabeceras oficiales |
| 6 | [Bucle de juego y temporización](06-game-loop-and-timing.es.md) | El modelo de fotogramas, `end_frame`, el presupuesto de ciclos, contadores de fotogramas y temporizadores, números aleatorios, una máquina de estados para título, partida y fin de partida |
| 7 | [Gráficos](07-graphics.es.md) | Texturas, regiones y puntos de anclaje, tablas de regiones, dibujar con zoom y rotación, tinte y mezcla, texto y la fuente de la BIOS, el presupuesto de píxeles |
| 8 | [Entrada](08-input.es.md) | El modelo del mando, qué devuelve una lectura, pulsado y mantenido, flancos, dos jugadores |
| 9 | [Sonido](09-sound.es.md) | El modelo de la SPU, sonidos y canales, efectos, música y bucles, volumen |
| 10 | [Tutorial: Pong](10-tutorial-pong.es.md) | Un Pong completo en C |
| 11 | [Tutorial: Snake](11-tutorial-snake.es.md) | Un Snake completo en C, con récord en la tarjeta de memoria |
| 12 | [Tutorial: un scroller](12-tutorial-scroller.es.md) | Un shooter de desplazamiento lateral: tablas de entidades, un mapa de tiles, paralaje, colisiones y sonido |
| 13 | [Datos, mapas de tiles y la tarjeta de memoria](13-data-tilemaps-and-saves.es.md) | Datos constantes en la ROM, `embedded` y `#embed`, mapas de tiles, la tarjeta de memoria con `memcard.h` y con archivos de `<v32card.h>` |
| 14 | [Proyectos de varios archivos y bibliotecas](14-multi-file-projects.es.md) | Varios archivos fuente, compilación separada a `.v32o`, archivos de biblioteca (`.v32a`), archivos de dependencias, el enlazado y la eliminación de código muerto, un Makefile de proyecto, una pequeña biblioteca de juego |
| 15 | [La biblioteca de C](15-the-c-library.es.md) | `--hosted`: `printf` en el terminal de texto, `malloc`, cadenas y matemáticas, `<v32term.h>`, curses, archivos en la tarjeta de memoria, `<v32arena.h>`, lo que cuesta |
| 16 | [Sustituir el compilador oficial](16-replacing-the-stock-compiler.es.md) | El modo de sustitución directa (`compile` y `--stock-mode`), dónde difieren el dialecto oficial y el C, adaptar un proyecto oficial, llevarlo más allá del dialecto oficial |
| 17 | [Depuración](17-debugging.es.md) | Leer diagnósticos, tipos de aviso, `-g` y los archivos de depuración, v32sim a nivel de C, ejecuciones sin interfaz, fallos comunes |
| 18 | [Optimización y funciones avanzadas](18-advanced-features.es.md) | v32opt y las pistas (`-O1`, `inline`, atributos, `#pragma unroll`), `asm` en línea, compilaciones de BIOS, `--yield-points`, el compilador como proceso por etapas, rendimiento |
| | [examples/](examples/) | El código fuente completo y compilable de cada programa de los capítulos, con los recursos y los scripts que los generan |

```mermaid
flowchart LR
    c1[1 Introducción] --> c2[2 Instalación] --> c3[3 Hola, mundo] --> c4[4 Proceso de compilación]
    c4 --> base
    subgraph base [el lenguaje y el fotograma]
        c5[5 C en Vircon32] --> c6[6 Bucle de juego]
    end
    base --> toolbox
    subgraph toolbox [la caja de herramientas del juego: lee lo que necesites]
        c7[7 Gráficos]
        c8[8 Entrada]
        c9[9 Sonido]
    end
    toolbox --> games
    subgraph games [proyectos completos]
        c10[10 Pong] --> c11[11 Snake] --> c12[12 Scroller]
    end
    games --> deeper
    subgraph deeper [profundizando]
        c13[13 Datos y partidas guardadas]
        c14[14 Proyectos de varios archivos]
        c15[15 La biblioteca de C]
        c16[16 Sustituir compile]
        c17[17 Depuración]
        c18[18 Avanzado]
    end
```

## Cómo leer los bloques de código

- **Los bloques `c`** son C tal como lo acepta v32cc. Un bloque que contiene `main` suele ser un *programa completo* que compila tal cual, y los capítulos guardan esos programas en [examples/](examples/). Un bloque sin `main` es un *fragmento*: necesita un programa a su alrededor.
- **Los bloques `asm`** son ensamblador de Vircon32, normalmente lo que escribió `v32cc`; la [referencia del ensamblador](../asmref.es.md) explica cada instrucción.
- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en Windows). Una línea que empieza por `$ ` es un comando que escribes, y el texto que le sigue es su salida; donde no hay `$`, el bloque es un script o una lista de comandos.
- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.
- **Los bloques `xml`** son archivos que escriben las herramientas, copiados de una salida real.
- **Los bloques `text`** son otras salidas: listados, árboles de archivos, sesiones del depurador.
- **Los bloques `make`** son Makefiles; **los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

Las notas van en recuadros: *Nota* para algo que vale la pena saber, *Consejo* para una forma mejor de hacer algo, *Importante* para algo que puede causar problemas, *Atención* para algo que puede hacerte perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice, capítulo siguiente.

## Convenciones

- **Versiones.** La serie describe **v32cc `20270101-release`** y las herramientas de desarrollo oficiales **v26.11.05**, con v32as `20270101-release`, v32opt `20270101-release` y v32sim `20270101-release`. Ejecuta `v32cc --version` para ver qué tienes. Lo que cambió entre versiones está en el archivo [CHANGES](https://github.com/wedge1020/v32cc/blob/main/CHANGES.md) del proyecto.
- **Fuente de verdad.** Estos capítulos enseñan; los documentos propios del proyecto son la referencia: el [README](https://github.com/wedge1020/v32cc/blob/main/README.md) de v32cc, la guía de usuario [USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), la [página de manual](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) con todas las opciones, y [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md), que enumera lo que cubren el lenguaje y la biblioteca y en qué difieren de los estándares de C y de las herramientas oficiales. Cuando un detalle de aquí parezca no coincidir con la herramienta, fíate de la herramienta e infórmanos.
- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: cada dirección y cada tamaño se cuentan en **palabras** de 32 bits, y `char`, `short`, `int`, `long long`, `float`, `double` y los punteros ocupan una palabra cada uno (`sizeof` lo dice: [capítulo 5](05-c-on-vircon32.es.md)).
- **Pantalla.** 640 x 360 píxeles, origen arriba a la izquierda, x hacia la derecha, y hacia abajo, 60 fotogramas por segundo. Los colores son `0xAABBGGRR`.
- **Estilo de C.** Sangría de 4 espacios, llaves en su propia línea como en las cabeceras y ejemplos oficiales (`int main( void )` y luego `{`), espacios dentro de los paréntesis de las llamadas (`print_at( 10, 20, "text" )`). Funciones y variables en `snake_case`, tipos en `PascalCase` o `snake_case_t` según diga el capítulo, constantes y macros en `UPPER_CASE`. Cada función y cada struct tienen un breve comentario que dice para qué sirven.
- **Estructura de la compilación.** Los subproductos van a `obj/` y los cartuchos a `bin/`, así que limpiar es `rm -rf bin obj`; `Make.sh` y `Make.bat` se generan y no se suben al repositorio. Cada programa se compila con `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.
- **Compilado y ejecutado.** Cada programa de ejemplo se compiló con v32cc, se ensambló con v32as, se empaquetó con el `packrom` oficial y se ejecutó sin interfaz sobre la lógica de la consola oficial (el ejecutor de v32sim) con entrada de mando guionizada; las capturas de pantalla salen de esas ejecuciones.

## Las herramientas de un vistazo

| Herramienta | Función | ¿Necesaria? | Dónde |
|---|---|---|---|
| **v32cc** | el compilador de C: de C a ensamblador de Vircon32, más el XML del cartucho y los scripts de compilación | sí | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32as** | el ensamblador de la comunidad (el destino por defecto de v32cc) | sí (o `assemble`) | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `assemble` | el ensamblador oficial (con `v32cc --standard`) | en lugar de v32as | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG a `.vtex`, WAV a `.vsnd` (oficiales) | para texturas y sonidos | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | otros formatos de imagen y sonido a `.vtex` / `.vsnd` (de la comunidad) | solo para formatos distintos de PNG y WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` al cartucho `.v32` (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Emulador de Vircon32 | ejecuta cartuchos `.v32` (oficial) | para jugar | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulador y depurador en modo texto: puntos de ruptura por línea de C, ejecuciones sin interfaz, capturas de pantalla | recomendado | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizador: `Make.sh` compila un gemelo optimizado de tu cartucho cuando está instalado | opcional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| `compile` | el compilador de C oficial, al que sustituye v32cc | no | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |

## Contribuciones y correcciones

Si encuentras aquí un programa que no compila, o una explicación que no coincide con lo que hacen las herramientas, abre una incidencia o una pull request en el repositorio de [v32ref](https://github.com/wedge1020/v32ref). Si es un fallo del compilador, lo más útil que puedes enviar a las [incidencias de v32cc](https://github.com/wedge1020/v32cc/issues) es una reproducción mínima. Cada programa completo de los capítulos está en [examples/](examples/); mantenerlos compilando con el v32cc actual es la mejor comprobación del texto.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [visión general de v32ref](../README.es.md)

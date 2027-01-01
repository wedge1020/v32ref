[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos para Vircon32 con v32cxx

Una serie de tutoriales y de referencia para escribir juegos para la consola de fantasía [Vircon32](http://www.vircon32.com/) en **C++** (y en C), usando **v32cxx**, un transpilador que convierte un subconjunto práctico de C++ en el C que la propia cadena de herramientas de Vircon32 ya sabe compilar. La serie trata de la **programación orientada a objetos** que v32cxx hace posible: clases, constructores, destructores y RAII, referencias, sobrecarga de operadores, herencia y `virtual`, espacios de nombres, cadenas y contenedores, `new` y `delete` y los asignadores. Explica lo que cuesta cada característica en una máquina de palabras de 32 bits, muestra el C en que se convierte y dice cuándo debería usarla un juego. También muestra que **el C estándar normal funciona igualmente**: v32cxx acepta C, y el código C++ puede mezclarlo libremente.

Enseña el camino completo: conseguir e instalar las herramientas, compilar un primer cartucho a mano y después de forma automática, el lenguaje tal como lo ofrece v32cxx, clases y herencia para juegos, memoria, el bucle de juego y las escenas, gráficos, entrada y sonido, tres juegos completos, contenedores y genéricos, depuración y las funciones avanzadas.

Esta serie forma parte de **v32ref**, una colección más amplia de documentación y tutoriales para las v32tools: consulta la [visión general](../README.es.md). El hardware y el juego de instrucciones se documentan una sola vez, en la [referencia del lenguaje ensamblador](../asmref.es.md), y los capítulos enlazan a ella.

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar y conoces las clases de C++. No necesitas conocer Vircon32, su CPU ni sus chips de gráficos y sonido. El objetivo es que pongas un cartucho en marcha rápido *y* que entiendas las piezas: qué hace la consola en cada fotograma, qué hace cada herramienta de la compilación, en qué se convierte una clase en C, y qué tiene que hacer tu programa por sí mismo porque nadie más lo hará. Cuando algo vaya mal, deberías saber dónde mirar.

No es un curso de C++ en general. Enseña *C++ con v32cxx en Vircon32*: el subconjunto que admite la herramienta (sin plantillas, excepciones, RTTI ni herencia múltiple, y con algunas carencias menores, todas enumeradas con franqueza), los modismos que necesita un juego, la máquina en la que se ejecutan y las herramientas que los rodean. Vircon32 es un destino amable para esto: una CPU de 32 bits sin bytes (todo es una palabra de 32 bits), aritmética entera *y* de coma flotante en hardware, y una GPU y un chip de sonido que manejas a través de una pequeña biblioteca de C.

Los tres juegos (Pong, Snake y un juego de desplazamiento lateral) están diseñados de la forma que mejor encaja con C++: jerarquías de clases, tipos valor, RAII y escenas. No son adaptaciones de las versiones en ensamblador o Lua; las series hermanas construyen las suyas: [v32as](../v32as/README.es.md) (ensamblador), [v32lua](../v32lua/README.es.md) (Lua) y [v32csharp](../v32csharp/README.es.md) (C#). La salida del compilador de C++ es C, que el compilador de C de Vircon32 convierte en el tipo de ensamblador que la serie de v32as te enseña a escribir a mano.

## Orden de lectura

Lee los cuatro primeros capítulos en orden. Después, del 5 al 8 son el lenguaje y su maquinaria, del 9 al 12 la caja de herramientas del juego, del 13 al 15 proyectos completos, y el resto profundiza.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Vircon32 en pocas palabras, qué es v32cxx (de C++ a C y de C a cartucho), por qué programación orientada a objetos en una máquina de palabras, el subconjunto, C normal, las piezas |
| 2 | [Instalación](02-installing.es.md) | Las herramientas oficiales y el emulador, v32cxx desde un zip de versión o desde el código fuente (make, CMake, MSYS2), dónde encuentra sus cabeceras, la elección del compilador de C, las herramientas opcionales, una lista de comprobación, solución de problemas |
| 3 | [Hola, mundo](03-hello-world.es.md) | Primero un programa en C, luego lo mismo como clase de C++; compilado a mano y después con el script de compilación generado; leer el C generado; un cartel que se mueve |
| 4 | [El proceso de compilación](04-the-build-pipeline.es.md) | Las directivas del cartucho, el XML, `Make.sh` / `Make.bat` paso a paso, la compilación optimizada, la elección del compilador de C, `-I` y `-D`, estructuras de proyecto, varios archivos fuente, otros formatos multimedia (MEDIAtoVIRCON), un Makefile generado o el tuyo propio, `--target=standard` |
| 5 | [C++ en Vircon32](05-cpp-on-vircon32.es.md) | Los tipos y la máquina de palabras, referencias, sobrecarga, espacios de nombres, `const`, cadenas y arrays, qué se traduce a qué, C y C++ juntos, las peculiaridades y los límites |
| 6 | [Clases y objetos](06-classes-and-objects.es.md) | Encapsulación, constructores, destructores y RAII, tipos valor con sobrecarga de operadores, operadores de conversión, miembros `static`, el coste de `this` |
| 7 | [Herencia y funciones virtuales](07-inheritance-and-virtual.es.md) | Herencia simple, `virtual`, virtual pura, `override`, `final`, las vtables y lo que cuesta una llamada, una jerarquía de entidades |
| 8 | [Memoria](08-memory.es.md) | Dónde viven los objetos, `new` y `delete`, los asignadores (`malloc`, arena, recolector de basura), pools de objetos |
| 9 | [Bucle de juego y escenas](09-game-loop-and-scenes.es.md) | El modelo de fotogramas, un diseño con `Game` / `Scene`, el cambio de escena, el presupuesto de ciclos, números aleatorios |
| 10 | [Gráficos](10-graphics.es.md) | Texturas, regiones y puntos de anclaje, una clase de sprite, dibujar (zoom, rotación), tinte, mezcla, texto, el presupuesto de píxeles |
| 11 | [Entrada](11-input.es.md) | El modelo del mando, qué devuelve una lectura, una clase de mando, dos jugadores |
| 12 | [Sonido](12-sound.es.md) | El modelo de la SPU, una clase de sonido, efectos, música y bucles |
| 13 | [Tutorial: Pong](13-tutorial-pong.es.md) | Un Pong completo en C++ |
| 14 | [Tutorial: Snake](14-tutorial-snake.es.md) | Un Snake completo en C++, con un récord en la tarjeta de memoria |
| 15 | [Tutorial: un scroller](15-tutorial-scroller.es.md) | Un juego de disparos de desplazamiento lateral con entidades, pools, un mapa de tiles, paralaje y sonido |
| 16 | [Contenedores, cadenas y genéricos](16-containers-strings-and-generics.es.md) | `std::string`, `std::array`, `std::vector` y los contenedores genéricos que ofrece v32cxx en lugar de plantillas, sus costes, cuándo usar arrays fijos |
| 17 | [Depuración](17-debugging.es.md) | Leer los diagnósticos, `-vv` y `-vvv`, mapas de depuración, v32sim con cartuchos de C++, errores habituales |
| 18 | [Funciones avanzadas](18-advanced-features.es.md) | Entrada en C y mezcla de C y C++, bibliotecas, tipos `native`, ensamblador en línea, puntos de cesión (*yield points*), compilar una BIOS, teclado y ratón, el backend v32cc, rendimiento |
| | [examples/](examples/) | El código fuente completo y compilable de todos los programas de los capítulos, con los recursos y los scripts que los generan; [examples/lib/](examples/lib/README.es.md) contiene la pequeña biblioteca de juego que comparten los programas |

```mermaid
flowchart LR
    c1[1 Introducción] --> c2[2 Instalación] --> c3[3 Hola, mundo] --> c4[4 Proceso de compilación]
    c4 --> language
    subgraph language [el lenguaje: léelo en orden]
        c5[5 C++ en Vircon32] --> c6[6 Clases] --> c7[7 Herencia] --> c8[8 Memoria]
    end
    language --> toolbox
    subgraph toolbox [la caja de herramientas del juego: lee lo que necesites]
        c9[9 Bucle y escenas]
        c10[10 Gráficos]
        c11[11 Entrada]
        c12[12 Sonido]
    end
    toolbox --> games
    subgraph games [proyectos completos]
        c13[13 Pong] --> c14[14 Snake] --> c15[15 Scroller]
    end
    games --> deeper
    subgraph deeper [profundizando]
        c16[16 Contenedores]
        c17[17 Depuración]
        c18[18 Avanzado]
    end
```

## Cómo leer los bloques de código

- **Los bloques `cpp`** son C++ del subconjunto que acepta v32cxx. Un bloque que contiene `main` suele ser un *programa completo* que compila tal cual, y los capítulos guardan esos programas en [examples/](examples/). Un bloque sin `main` es un *fragmento*: necesita un programa a su alrededor.
- **Los bloques `c`** son o bien C normal que escribes tú (v32cxx lo lee) o bien el **C generado** que escribió `v32c++`; el texto dice cuál.
- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en Windows). Una línea que empieza por `$ ` es un comando que escribes, y el texto que le sigue es su salida; donde no hay `$`, el bloque es un script o una lista de comandos.
- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.
- **Los bloques `xml`** son archivos que escriben las herramientas, copiados de una salida real.
- **Los bloques `text`** son otras salidas: listados, árboles de archivos, sesiones del depurador.
- **Los bloques `make`** son Makefiles; **los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

Las notas van en recuadros: *Nota* para algo que vale la pena saber, *Consejo* para una forma mejor de hacer algo, *Importante* para algo que puede causar problemas, *Atención* para algo que puede hacerte perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice, capítulo siguiente.

## Convenciones

- **Versiones.** La serie describe **v32cxx `20270101-release`** y las herramientas de desarrollo oficiales **v26.11.05**, con v32cc, v32as y v32sim en `20261224-dev` y v32opt en `20261219-dev`. Ejecuta `v32c++ --version` para ver qué tienes. Lo que cambió entre versiones está en el archivo [CHANGES](https://github.com/wedge1020/v32cxx/blob/main/CHANGES.md) del proyecto.
- **Fuente de verdad.** Estos capítulos enseñan; los documentos propios del proyecto son la referencia: el [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) de v32cxx enumera todas las opciones y, con franqueza, las limitaciones conocidas; la [página de manual](https://github.com/wedge1020/v32cxx/blob/main/man/man1/v32c++.1) describe cada opción por completo; y [VIRCON32_QUIRKS](https://github.com/wedge1020/v32cxx/blob/main/docs/VIRCON32_QUIRKS.md) enumera cada diferencia entre el C de Vircon32 y el C estándar y cómo se gestiona cada una. Cuando un detalle de aquí parezca no coincidir con la herramienta, fíate de la herramienta e infórmanos.
- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: cada dirección y cada tamaño se cuentan en **palabras** de 32 bits, y `char`, `bool`, `int`, `float` y los punteros ocupan una palabra cada uno (`sizeof` lo dice: [capítulo 1](01-introduction.es.md#qué-es-vircon32)).
- **Pantalla.** 640 x 360 píxeles, origen arriba a la izquierda, x hacia la derecha, y hacia abajo, 60 fotogramas por segundo. Los colores son `0xAABBGGRR`.
- **Estilo de C++.** Sangría de 4 espacios, llaves al estilo K&R (`void f() {`). Clases en `PascalCase`, métodos y variables en `camelCase`; las funciones propias del SDK conservan sus nombres en `snake_case` (`print_at`, `end_frame`). Los miembros de clase **no llevan prefijo ni sufijo** (`x`, no `x_` ni `mX`), y `this->` solo aparece donde un parámetro se llama igual que un miembro. Las constantes son `const int kName` (o `#define NAME` donde hace falta una macro). Cada clase tiene un breve comentario que dice para qué sirve.
- **Estructura de la compilación.** Los subproductos van a `obj/` y los cartuchos a `bin/`, así que limpiar es `rm -rf bin obj`; `Make.sh` y `Make.bat` se generan y no se suben al repositorio. Cada programa se compila con `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.
- **Compilado y ejecutado.** Cada programa de ejemplo se transpiló con v32cxx, se compiló con los `compile`, `assemble` y `packrom` oficiales y se ejecutó en el simulador [v32sim](https://github.com/wedge1020/v32sim) con entrada de mando guionizada; las capturas de pantalla salen de esas ejecuciones.

## Las herramientas de un vistazo

| Herramienta | Función | ¿Necesaria? | Dónde |
|---|---|---|---|
| **v32c++** / **v32c** | el transpilador: de C++ (o C) a C de Vircon32, más el XML del cartucho y los scripts de compilación | sí | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |
| `compile` | el compilador de C oficial: de C de Vircon32 a ensamblador | sí (o v32cc) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | el ensamblador oficial | sí (o v32as) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG a `.vtex`, WAV a `.vsnd` (oficiales) | para texturas y sonidos | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | otros formatos de imagen y sonido a `.vtex` / `.vsnd` (de la comunidad) | solo para formatos distintos de PNG y WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` al cartucho `.v32` (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Emulador de Vircon32 | ejecuta cartuchos `.v32` (oficial) | para jugar | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulador y depurador en modo texto: puntos de ruptura, ejecuciones sin interfaz, capturas de pantalla | recomendado | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizador: `Make.sh` compila un gemelo optimizado de tu cartucho cuando está instalado | opcional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32cc**, **v32as** | el compilador de C y el ensamblador de la comunidad, que se pueden usar en lugar de `compile` y `assemble` | opcional | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc), [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |

## Contribuciones y correcciones

Si encuentras aquí un programa que no compila, o una explicación que no coincide con lo que hacen las herramientas, abre una incidencia o una pull request en el repositorio de [v32ref](https://github.com/wedge1020/v32ref). Si es un fallo del transpilador, lo más útil que puedes enviar a las [incidencias de v32cxx](https://github.com/wedge1020/v32cxx/issues) es una reproducción mínima. Cada programa completo de los capítulos está en [examples/](examples/); mantenerlos compilando con el v32cxx actual es la mejor comprobación del texto.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [visión general de v32ref](../README.es.md)

[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos de Vircon32 en C# con v32csharp

Una serie de tutoriales y referencias para escribir juegos para la consola imaginaria (*fantasy console*) [Vircon32](http://www.vircon32.com/) en C#, con **v32csharp**, un traductor que convierte un programa en C# a C para **v32cc**, que a su vez lo convierte en lenguaje ensamblador de Vircon32. Enseña todo el camino: instalar las herramientas, compilar un primer cartucho, entender la compilación, C# tal como funciona en esta máquina, clases, colecciones y memoria, el bucle de juego, gráficos, entrada y sonido, tres juegos completos, guardado y errores, y depuración y velocidad.

Esta serie forma parte de **v32ref**, una referencia más amplia de documentación y tutoriales para las v32tools, de las que **v32csharp** es un componente.

Te invitamos a ver los demás documentos en el [README principal](../README.es.md).

> [!TIP]
> **Pruébala en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32csharp](https://wedge1020.github.io/v32ref/v32csharp/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar, y puede que conozcas algo de C# por Unity, MonoGame o los estudios. No necesitas saber nada de Vircon32, C, lenguaje ensamblador ni de cómo funcionan los compiladores. El objetivo es que tengas un cartucho funcionando pronto *y* que entiendas las piezas, para que cuando algo vaya mal sepas dónde mirar.

No es un curso de C#: enseña *C# en Vircon32*, es decir, qué es igual que en .NET y qué cambia. `double` es un número en coma flotante de 32 bits, no hay recolector de basura a menos que lo pidas, las excepciones están desactivadas a menos que las pidas, un juego dibuja una imagen completa en cada fotograma y la termina con `Time.EndFrame()`, y los gráficos, los mandos, el sonido y las partidas guardadas vienen del espacio de nombres `Vircon32` (`Video`, `Gamepad`, `Audio`, `MemoryCard` y compañía).

Los tres juegos son los mismos que construyen las series de [v32cc](../v32cc/README.es.md), [v32c++](../v32cxx/README.es.md), [v32lua](../v32lua/README.es.md) y [V32BASIC](../V32BASIC/README.es.md): Pong, Snake y Starfall. Puedes leer los capítulos en paralelo con los de esas series.

## Orden de lectura

Lee los cuatro primeros capítulos en orden. Después, los capítulos 5 a 11 son la caja de herramientas y puedes leerlos según los necesites, del 12 al 14 son proyectos desarrollados, y el 15 y el 16 profundizan.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Qué son Vircon32 y v32csharp, por qué se traduce C# a C, qué cambia respecto a .NET, las piezas de una compilación, el modelo mental de un cartucho |
| 2 | [Instalación](02-installing.es.md) | Las herramientas que necesita v32csharp, compilarlo o descomprimirlo, `PATH`, una lista de comprobación, solución de problemas |
| 3 | [Hello, world](03-hello-world.es.md) | Un primer cartucho, de una carpeta vacía a la ejecución, el C que escribe v32csharp, y un segundo programa que se mueve |
| 4 | [El proceso de compilación](04-the-build-pipeline.es.md) | Líneas de cartucho, `--rom-xml`, los `Make.sh` / `Make.bat` generados, varios archivos fuente, tu propio Makefile, el optimizador, las opciones |
| 5 | [C# en Vircon32](05-csharp-on-vircon32.es.md) | Tipos, cadenas, enumeraciones, structs, propiedades, expresiones switch y patrones, métodos, arrays, el preprocesador, lo que se deja fuera |
| 6 | [Clases y colecciones](06-classes-and-collections.es.md) | Clases, interfaces, genéricos, delegados y eventos, iteradores, `List`, `Dictionary`, `Queue`, `Stack`, `StringBuilder`, reservas de objetos |
| 7 | [Memoria](07-memory.es.md) | `--alloc=malloc`, `arena` y `gc`, `v32.Delete`, qué reserva memoria, qué modo para qué juego |
| 8 | [Bucle de juego y escenas](08-game-loop-and-scenes.es.md) | `Time.EndFrame`, el presupuesto de ciclos, una máquina de estados, escenas tras una interfaz, guiones con `yield` |
| 9 | [Gráficos](09-graphics.es.md) | Texturas, regiones y puntos de anclaje, zoom y rotación, colores y mezcla, texto, mapas de baldosas, una cámara |
| 10 | [Entrada](10-input.es.md) | Cuatro mandos, pulsado, mantenido y soltado, repetición de tecla, el teclado |
| 11 | [Sonido](11-sound.es.md) | `#sound`, canales, volumen y velocidad, música en bucle, `#tone` y `Synth` |
| 12 | [Tutorial: Pong](12-tutorial-pong.es.md) | Un Pong completo |
| 13 | [Tutorial: Snake](13-tutorial-snake.es.md) | Un Snake completo |
| 14 | [Tutorial: un scroller](14-tutorial-scroller.es.md) | Starfall, un matamarcianos de desplazamiento lateral |
| 15 | [Guardado y errores](15-saves-and-errors.es.md) | La tarjeta de memoria, `throw`, las comprobaciones en ejecución, `--exceptions`, `using` e `IDisposable` |
| 16 | [Depuración y rendimiento](16-debugging-and-performance.es.md) | El depurador de v32sim sobre las líneas `.cs`, leer el C, perfilar, el optimizador, `[Native]`, `v32.Peek` y `v32.Poke` |
| | **Referencia** | |
| | Lenguaje y uso de v32csharp (`docs/SUBSET.md`, `docs/USAGE.md` y `man v32csharp` en el paquete de v32csharp) | Qué C# funciona, qué cambia, qué se deja fuera, y todas las opciones |
| | [examples/](examples/) | El código fuente completo de todos los programas de los capítulos, con sus recursos |

## Cómo leer los bloques de código

- **Los bloques `csharp`** son C#. Un bloque con una línea `#title` es normalmente un *programa completo* que compila tal como se muestra, y los capítulos guardan esos programas en [examples/](examples/). Un bloque sin ella es un *fragmento*: solo usa llamadas reales de la biblioteca, pero necesita un programa alrededor.

- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en Windows). Una línea que empieza por `$ ` es una orden que escribes, con el texto que la sigue como salida; donde no hay `$`, el bloque es un script o una lista de órdenes.

- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.

- **Los bloques `c` y `xml`** son archivos que escriben las herramientas. Son salida real, acortada donde se marca con `...`.

- **Los bloques `text`** son otras salidas, árboles de archivos y diagramas.

- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

## Las versiones que describe esta serie

v32csharp 20270101-release, con v32cc, v32as y v32sim de la misma serie. Los programas de [examples/](examples/) se compilaron y ejecutaron con ellos, y las imágenes de [images/](images/) son capturas de pantalla de esas ejecuciones.

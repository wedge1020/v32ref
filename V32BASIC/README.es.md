[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos para Vircon32 con V32BASIC

Una serie de tutoriales y referencia para escribir juegos para la consola de fantasía [Vircon32](http://www.vircon32.com/) en BASIC, usando **V32BASIC**, un traductor que convierte programas al estilo de QBasic en C para **v32cc**, que a su vez los convierte en lenguaje ensamblador de Vircon32. Enseña todo el camino: instalar las herramientas, compilar un primer cartucho, entender la compilación, el dialecto de BASIC tal como funciona en esta máquina, gráficos, entrada y sonido, tres juegos completos, datos y la tarjeta de memoria, y el camino hacia abajo hasta la memoria y el ensamblador.

Esta serie forma parte de **v32ref**, una referencia más amplia de documentación y tutoriales para las v32tools, de las que **V32BASIC** es un componente.

Te invitamos a consultar los demás documentos desde el [README principal](../README.es.md).

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/V32BASIC](https://wedge1020.github.io/v32ref/V32BASIC/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar, en cualquier lenguaje, y quizá recuerdes algo de QBasic o GW-BASIC. No necesitas conocer Vircon32, C, el lenguaje ensamblador ni cómo funcionan los compiladores. El objetivo es que tengas un cartucho funcionando pronto *y* que entiendas las piezas, para que cuando algo falle sepas dónde mirar.

No es un curso de BASIC: enseña *BASIC en Vircon32*, es decir, qué es igual que en QBasic 1.1 y qué cambia. INTEGER es de 32 bits, DOUBLE es un número de coma flotante de 32 bits, no hay recolector de basura, un juego dibuja una imagen completa en cada fotograma y la termina con `VSYNC`, y los gráficos, los mandos, el sonido y el guardado son sentencias añadidas para la consola (`SPRITE`, `PAD`, `PLAYSOUND`, `SAVEDATA` y compañía).

Los tres juegos son los mismos tres que construyen las series de [v32cc](../v32cc/README.es.md), [v32c++](../v32cxx/README.es.md) y [v32lua](../v32lua/README.es.md): Pong, Snake y Starfall. Las versiones en BASIC se juegan igual, y el scroller coincide píxel a píxel con la compilación en C, así que puedes leer los capítulos en paralelo.

## Orden de lectura

Lee los cuatro primeros capítulos en orden. Después, los capítulos 5 a 9 son la caja de herramientas y se pueden leer según los necesites, del 10 al 12 son proyectos completos, y el 13 y el 14 profundizan más.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Qué son Vircon32 y V32BASIC, por qué el BASIC se traduce a C, las piezas de una compilación, el modelo mental de un cartucho |
| 2 | [Instalación](02-installing.es.md) | Las herramientas que necesita V32BASIC, compilarlo o desempaquetarlo en Linux, macOS, Windows y BSD, `PATH`, una lista de comprobación, solución de problemas |
| 3 | [Hola, mundo](03-hello-world.es.md) | Un primer cartucho desde una carpeta vacía hasta que se ejecuta, el C que escribe V32BASIC, y un segundo programa que se mueve |
| 4 | [El proceso de compilación](04-the-build-pipeline.es.md) | Metacomandos, `--rom-xml`, los `Make.sh` / `Make.bat` generados, texturas y sonidos, `--no-build-scripts`, tu propio Makefile, las opciones |
| 5 | [BASIC en Vircon32](05-basic-on-vircon32.es.md) | Tipos, enteros de 32 bits, `\` y el redondeo, cadenas sin recolector de basura, registros, procedimientos, y qué cambia respecto a QBasic |
| 6 | [Bucle de juego y temporización](06-game-loop-and-timing.es.md) | `VSYNC`, fotogramas, `FRAMES`, el presupuesto de ciclos, una máquina de estados, medir con `v32sim` |
| 7 | [Gráficos](07-graphics.es.md) | Texturas, `SPRITEDEF` y puntos de anclaje, `SPRITE` con escala, espejo, rotación y tinte, colores, `LINE`/`CIRCLE`, texto con `DRAWTEXT` |
| 8 | [Entrada](08-input.es.md) | `PAD`, `PADPRESSED` y `PADHELD`, cuatro mandos, repetición de teclas, el teclado |
| 9 | [Sonido](09-sound.es.md) | `SOUNDFILE`, `PLAYSOUND`, canales, música y efectos, pausa y volumen, `SOUNDSTATE` |
| 10 | [Tutorial: Pong](10-tutorial-pong.es.md) | Un Pong completo para uno o dos jugadores, con un rival controlado por el ordenador |
| 11 | [Tutorial: Snake](11-tutorial-snake.es.md) | Un Snake completo: un búfer circular, comida, un jugador controlado por el ordenador y puntuaciones máximas en la tarjeta de memoria |
| 12 | [Tutorial: un scroller](12-tutorial-scroller.es.md) | Starfall, un shooter de desplazamiento lateral: una cámara, parallax, mapas de tiles desde `DATA`, reservas de registros, enemigos que apuntan, música y pantallas |
| 13 | [Datos, inclusiones y guardado](13-data-includes-and-saves.es.md) | `DATA`, `READ` y `RESTORE`, `'$INCLUDE`, mapas de Tiled con `TILEMAP`, la tarjeta de memoria a fondo |
| 14 | [Memoria y ensamblador](14-memory-and-assembly.es.md) | `VARPTR`, `PEEK`, `POKE`, `SADD`, puertos de E/S, `ASM`, una `FUNCTION` escrita en ensamblador, depuración |
| | **Referencia** | |
| | Uso y dialecto de V32BASIC (`docs/USAGE.md` y `man V32BASIC` en el paquete de V32BASIC) | Cada sentencia, función, opción y diferencia con QBasic, en una sola página |
| | [examples/](examples/) | El código fuente completo de cada programa de los capítulos, con sus recursos y los scripts que los generan |

## Cómo leer los bloques de código

- **Los bloques `basic`** son V32BASIC. Un bloque con una línea `'$TITLE` suele ser un *programa completo* que se compila tal cual, y los capítulos guardan esos programas en [examples/](examples/). Un bloque sin ella es un *fragmento*: solo usa sentencias reales, pero necesita un programa a su alrededor.

- **Los bloques `sh`** son para Linux y macOS (y el shell de MSYS2 en Windows). Una línea que empieza por `$ ` es una orden que escribes tú, y el texto que la sigue es la salida; donde no hay `$`, el bloque es un script o una lista de órdenes.

- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.

- **Los bloques `c` y `xml`** son archivos que escriben las herramientas. Son salida real, acortada donde se marca con `...`.

- **Los bloques `text`** son otras salidas, árboles de archivos y diagramas.

- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

## Las versiones que describe esta serie

V32BASIC 20270101-release, con v32cc, v32as y v32sim de la misma serie. Cada programa de [examples/](examples/) se compiló y ejecutó con ellas, y las imágenes de [images/](images/) son capturas de esas ejecuciones.

[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos de Vircon32 con v32lua

Una serie de tutoriales y referencia para escribir juegos para la consola de fantasía
[Vircon32](http://www.vircon32.com/) en Lua, usando
**v32lua**, un compilador que convierte programas de Lua en lenguaje ensamblador
de Vircon32. Enseña todo el camino: instalar las herramientas, construir un
primer cartucho, entender la compilación, el lenguaje tal como funciona en
esta máquina, gráficos, entrada y sonido, tres juegos completos y las
funciones avanzadas.

Esta serie forma parte de **v32ref**, una referencia más amplia de documentación y tutoriales
para las v32tools, de las que **v32lua** es un componente.

Te invitamos a echar un vistazo a los demás documentos consultando (el [README
principal](../README.es.md)).

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar, en cualquier lenguaje, y puede que sepas un poco de Lua.
No necesitas conocer Vircon32, el lenguaje ensamblador ni cómo funcionan los
compiladores. El objetivo es que tengas un cartucho funcionando rápido *y* que
entiendas las piezas en juego, para que cuando algo falle sepas
dónde mirar. No es un curso de Lua: enseña *Lua en Vircon32*,
es decir, qué es igual que en el Lua normal y qué cambia (los números son
floats de 32 bits por defecto, el recolector de basura es opcional, el acceso al hardware
se hace mediante funciones intrínsecas, no hay `pcall` ni corrutinas, etcétera).

## Orden de lectura

Lee los cuatro primeros capítulos en orden. Después, los capítulos 5 a 9 son
la caja de herramientas y se pueden leer según los necesites, del 10 al 12 son
proyectos completos, y el resto profundizan más.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Qué son Vircon32 y v32lua, por qué un compilador, el NaN boxing en términos sencillos, las piezas de una compilación, las tres capas de la API, el modelo mental de un cartucho |
| 2 | [Instalación](02-installing.es.md) | Conseguir las herramientas oficiales, compilar o desempaquetar v32lua en Linux, macOS, Windows y BSD, las herramientas opcionales, `PATH`, una lista de comprobación, solución de problemas |
| 3 | [Hola, mundo](03-hello-world.es.md) | Un primer cartucho, de la carpeta vacía a funcionando: `main()`, `game_loop()`, una textura; cada archivo generado explicado |
| 4 | [El proceso de compilación](04-build-pipeline.es.md) | Cada indicación `--#`, el XML del cartucho y sus reglas de rutas, los `Make.sh` / `Make.bat` / `Makefile` generados, otros formatos multimedia (MEDIAtoVIRCON), estructuras de proyecto, tu propio Makefile, opciones frente a indicaciones |
| 5 | [Lua en Vircon32](05-lua-on-vircon32.es.md) | El Lua que necesitas y lo que cambia en esta máquina |
| 6 | [Bucle de juego y temporización](06-game-loop-and-timing.es.md) | `main()` frente a `init()` / `game_loop()`, fotogramas, `WAIT`, presupuestos de ciclos y de píxeles, `system.*` |
| 7 | [Gráficos](07-graphics.es.md) | Texturas, regiones, puntos de anclaje (hotspots), `spr()`, modos de dibujo, colores, mezcla, texto, rectángulos |
| 8 | [Entrada](08-input.es.md) | Mandos con `btn()` / `btnp()` e `ioports.inp`, varios jugadores, teclado y ratón mediante v32io |
| 9 | [Sonido](09-sound.es.md) | `--#sound`, preparar archivos WAV, música y efectos, canales, bucles, la SPU en bruto |
| 10 | [Tutorial: Pong](10-tutorial-pong.es.md) | Un Pong completo para dos jugadores |
| 11 | [Tutorial: Snake](11-tutorial-snake.es.md) | Un Snake completo |
| 12 | [Tutorial: un scroller](12-tutorial-scroller.es.md) | Starfall, un shooter de desplazamiento lateral: cámara, parallax, mapas de tiles, *pools*, enemigos que apuntan, música, pantallas y arenas |
| 13 | [Memoria, arenas y el recolector de basura](13-memory-and-arenas.es.md) | El modelo del montón, el asignador por incremento, `--gc arena`, patrones de marcar y liberar, `--gc-check`, `--gc marksweep` y lo que cuesta una recolección |
| 14 | [Mapas de tiles y guardado](14-tilemaps-and-saves.es.md) | `--#tilemap` (`.csv`, `.tmx` de Tiled o `.vmap`) y `tilemap.*`, la tarjeta de memoria y `memcard.*` |
| 15 | [Bibliotecas y estructura del proyecto](15-libraries-and-structure.es.md) | `--#include`, la biblioteca `lib/*.lua`, proyectos de varios archivos, patrones de metatablas y objetos |
| 16 | [Funciones avanzadas](16-advanced-features.es.md) | Ensamblador en línea, depuración con `-g` y `v32sim`, `v32opt`, modo entero (`--int`), compilaciones de BIOS, `--skip-fn` y `--hook-fn`, interoperabilidad con C, rendimiento, NaN boxing, límites |
| | **Referencia** | |
| A | [API nativa](api/native-api.es.md) | La API nativa de Vircon32, función a función |
| B | [API de PICO-8](api/pico8-api.es.md) | La capa de compatibilidad con PICO-8 y una guía para portar |
| C | [API de TIC-80](api/tic80-api.es.md) | La capa de compatibilidad con TIC-80 y una guía para portar |
| | [examples/](examples/) | El código fuente completo, y que compila, de cada programa de los capítulos, con los recursos y los scripts que los generan |

## Cómo leer los bloques de código

- **Los bloques `lua`** son Lua. Un bloque que define `main()` o
  `game_loop()` suele ser un *programa completo* que compila tal cual,
  y los capítulos guardan esos programas en [examples/](examples/). Un
  bloque sin ninguna de las dos es un *fragmento*: solo usa API real, pero necesita
  un programa a su alrededor.

- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en
  Windows). Una línea que empieza por `$  ` es un comando que escribes, y el
  texto que le sigue es su salida; donde no hay `$`, el bloque es un script
  o una lista de comandos.

- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.

- **Los bloques `xml`** son archivos que escribe el compilador. Son salida real
  del compilador, acortada donde se marca con `...`.

- **Los bloques `text`** son otras salidas, árboles de archivos y diagramas.

- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la
  página.

Las notas van en recuadros: *Nota* para algo que vale la pena saber, *Consejo* para una
forma mejor de hacer algo, *Importante* para algo que puede causar problemas, *Atención*
para algo que puede hacerte perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice,
capítulo siguiente.

## Convenciones

- **Versión.** La serie describe **v32lua `20270101-release`**.
  Donde es probable que el comportamiento cambie, dice «en el momento
  de escribir esto». Ejecuta `v32lua --version` para ver cuál tienes;
  las diferencias entre versiones del proyecto se pueden encontrar en su
  [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md)

- **Fuente de verdad.** Estos capítulos enseñan; los documentos propios del
  proyecto son la referencia. Cuando un detalle de aquí parezca no coincidir
  con [API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md)
  o con [USAGE](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md),
  comprueba el comportamiento del compilador e informa de ello.

- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: cada dirección de memoria
  y cada tamaño se cuenta en **palabras** de 32 bits (la RAM tiene 4M palabras, es decir,
  16 MB). Cuando un capítulo da una dirección o un tamaño sin unidad, se
  refiere a palabras.

- **Pantalla.** 640 x 360 píxeles, origen arriba a la izquierda, x hacia la derecha, y
  hacia abajo, 60 fotogramas por segundo.

- **Salida real.** La salida del compilador que se muestra en el texto está copiada de ejecuciones
  reales; lo que hace un programa en pantalla se describe a partir de la documentación
  de la consola y del compilador.

- **Estilo.** Los programas usan el estilo normal de Lua: `local` para las variables y
  sangrías de cuatro espacios.

## Las herramientas de un vistazo

Un cartucho se construye con una cadena de programas. v32lua es un eslabón; el resto
son o bien las herramientas oficiales de Vircon32 o bien herramientas de la comunidad que encajan
a su alrededor.

| Herramienta | Función | ¿Necesaria? | Dónde |
|---|---|---|---|
| **v32lua** | Lua a ensamblador de Vircon32, más el XML del cartucho y los scripts de compilación | sí | [github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua) |
| `assemble` | ensamblador a `.vbin` (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32as** | ensamblador, sustituto directo de `assemble` con macros y salida de depuración | opcional | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | PNG a textura `.vtex` (oficial) | para texturas | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | WAV a sonido `.vsnd` (oficial) | para sonidos | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | otros formatos de imagen y sonido a `.vtex` / `.vsnd` (comunidad) | solo para formatos distintos de PNG y WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` al cartucho `.v32` (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Emulador de Vircon32 | ejecuta cartuchos `.v32` (oficial) | para jugar | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32opt** | optimiza el ensamblador: un gemelo más rápido de tu cartucho | opcional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32sim** | simulador y depurador en modo texto; ejecuta cartuchos sin interfaz, hace capturas de pantalla | opcional | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32cc** | compilador de C, sustituto directo de `compile`, la contrapartida en C de v32lua | no para Lua | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32cxx** | transpilador de C++ a C para el compilador de C oficial | no para Lua | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |

Las páginas propias del proyecto Vircon32 están en
[vircon32.com](http://www.vircon32.com/). La referencia del hardware y del
ensamblador sobre la que se apoya esta serie es la [referencia del ensamblador](../asmref.es.md),
con su propia [visión general de la cadena de herramientas](../asmref.es.md#cadena-de-herramientas).

> [!NOTE]
> Esta serie cubre v32lua. Hay series complementarias previstas para las otras herramientas
> (v32opt, v32sim, v32as, v32cc y v32cxx), que estarán
> junto a ella en este repositorio.

## Contribuciones y correcciones

Si encuentras aquí un programa que no compila, o una explicación que
no coincide con lo que hacen las herramientas, abre una incidencia o una pull request
en el repositorio de v32ref. Cada programa completo de los capítulos está en
[examples/](examples/); mantenerlos compilando con la versión actual de
v32lua es la mejor comprobación del texto.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [visión general de v32ref](../README.es.md)

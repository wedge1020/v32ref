[English](README.md) | **Español** | [Français](README.fr.md)

# Crear juegos para Vircon32 con v32as

Una serie de tutoriales y referencia para escribir juegos para la consola de fantasía
[Vircon32](http://www.vircon32.com/) en **lenguaje ensamblador**, usando **v32as**, un sustituto
directo del ensamblador oficial que añade un preprocesador de macros, definiciones de cartucho y
scripts de compilación generados, enlazado, listados y salida de depuración. Enseña todo el camino:
conseguir e instalar las herramientas, compilar un primer cartucho a mano y luego de forma automática,
el ensamblador justo para ser productivo, el proceso de compilación, gráficos, entrada y sonido, tres
juegos completos, datos y partidas guardadas, depuración y las funciones avanzadas.

Esta serie forma parte de **v32ref**, una colección más amplia de documentación y tutoriales para las
v32tools: consulta la [presentación general](../README.es.md). El hardware y el juego de instrucciones se
documentan una sola vez, en la [referencia del lenguaje ensamblador](../asmref.es.md), y los capítulos
enlazan a ella.

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) muestra esta serie junto a un editor, las herramientas y el emulador, con su primer programa listo para ejecutar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Sabes programar, en cualquier lenguaje. Puede que hayas visto algo de lenguaje ensamblador, pero no
necesitas conocer Vircon32, su CPU ni sus chips de gráficos y sonido. El objetivo es que tengas un
cartucho funcionando rápidamente *y* que entiendas las piezas: qué hace la consola en cada fotograma,
qué hace cada herramienta de la compilación y por qué, y qué tiene que hacer tu programa por sí mismo
porque nada más lo hará. Cuando algo vaya mal, deberías saber dónde mirar.

No es un curso de lenguaje ensamblador en general. Enseña *ensamblador en Vircon32 con v32as*: las
instrucciones, los modismos y las convenciones que necesita un juego, la máquina en la que se ejecutan
y las herramientas que los rodean. Vircon32 es un objetivo amable para esto: una CPU de 32 bits con
dieciséis registros, sin bytes (todo es una palabra de 32 bits), aritmética entera *y* de coma flotante
en hardware, y una GPU y un chip de sonido que manejas escribiendo en unas pocas docenas de puertos.

Si prefieres escribir en un lenguaje de alto nivel, la [serie de v32lua](../v32lua/README.es.md) construye
los mismos tres juegos en Lua, y las dos hacen buena pareja: el compilador de Lua escribe el tipo de
ensamblador que esta serie te enseña a escribir a mano.

## Orden de lectura

Lee los cinco primeros capítulos en orden. Después, los capítulos 6 a 10 son la caja de herramientas
y se pueden leer según los necesites, del 11 al 13 son proyectos resueltos, y el resto profundiza.

| # | Documento | Qué cubre |
|---|---|---|
| 1 | [Introducción](01-introduction.es.md) | Vircon32 como máquina, qué es v32as y en qué se diferencia del ensamblador oficial, por qué ensamblador, las piezas de una compilación, el modelo mental de un cartucho |
| 2 | [Instalación](02-installing.es.md) | Las herramientas y el emulador oficiales, v32as desde un zip de versión o desde el código fuente en Linux, macOS, Windows y BSD, dónde encuentra sus bibliotecas de macros, las herramientas opcionales, `PATH`, una lista de comprobación, solución de problemas |
| 3 | [Hola, mundo](03-hello-world.es.md) | Un primer cartucho construido enteramente a mano, y luego con archivos generados: borrar la pantalla, texto con la fuente de la BIOS, un cuadrado movido con el mando, un sprite a partir de un PNG; cada archivo explicado |
| 4 | [Lo esencial del ensamblador](04-assembly-essentials.es.md) | El ensamblador justo: registros, enteros y flotantes, memoria y variables, puertos, decisiones y bucles, subrutinas y la pila, la convención de registros que usa la serie |
| 5 | [El proceso de compilación](05-build-pipeline.es.md) | `%title`, `%texture`, `%sound`, la definición de ROM generada (XML), los `Make.sh` / `Make.bat` / `Makefile` generados, otros formatos multimedia (MEDIAtoVIRCON), la compilación optimizada, la organización de proyectos, tu propio Makefile |
| 6 | [El preprocesador y las macros](06-preprocessor-and-macros.es.md) | Definiciones y valores calculados, macros de sentencia, etiquetas locales, repetición, las bibliotecas incluidas, una biblioteca de juego propia |
| 7 | [Bucle de juego y temporización](07-game-loop-and-timing.es.md) | El modelo de fotogramas, el bucle principal, máquinas de estados y tablas de saltos, el presupuesto de ciclos, temporizadores y números aleatorios |
| 8 | [Gráficos](08-graphics.es.md) | Texturas, regiones y puntos de anclaje, definir muchas regiones, dibujar (zoom, rotación), colores y tintado, mezcla, texto, rectángulos, el presupuesto de píxeles |
| 9 | [Entrada](09-input.es.md) | El modelo del mando, qué devuelve una lectura, mantenido, pulsado y soltado, dos jugadores |
| 10 | [Sonido](10-sound.es.md) | El modelo de la SPU, preparar sonidos, efectos, música y bucles, canales, volumen y velocidad |
| 11 | [Tutorial: Pong](11-tutorial-pong.es.md) | Un Pong completo para uno o dos jugadores, paso a paso |
| 12 | [Tutorial: Snake](12-tutorial-snake.es.md) | Un Snake completo con un búfer circular y un récord en la tarjeta de memoria |
| 13 | [Tutorial: un scroller](13-tutorial-scroller.es.md) | Starfall: un juego de disparos de desplazamiento lateral (el mismo juego que en las otras series) con parallax, un mapa de tiles, posiciones en coma flotante, pools de objetos, tanques que apuntan, una máquina de estados, música y dos sectores |
| 14 | [Datos, mapas de tiles y partidas guardadas](14-data-tilemaps-and-saves.es.md) | Tablas en la ROM, archivos binarios con `datafile`, tablas generadas, mapas de tiles, copiar a la RAM, la tarjeta de memoria |
| 15 | [Depuración](15-debugging.es.md) | Leer los diagnósticos, listados, el modo interactivo, archivos de depuración, v32sim, errores de CPU, errores habituales |
| 16 | [Funciones avanzadas](16-advanced-features.es.md) | Archivos objeto y el enlazador, `--standard`, código que se parchea a sí mismo, el optimizador, mezclar con la salida de un compilador, rendimiento |
| | [examples/](examples/README.es.md) | El código fuente completo y compilable de cada programa de los capítulos, con los recursos y los scripts que los generan; [examples/lib/](examples/lib/README.es.md) contiene la pequeña biblioteca de juego que comparten los programas |

```mermaid
flowchart LR
    c1[1 Introducción] --> c2[2 Instalación] --> c3[3 Hola, mundo] --> c4[4 Lo esencial del ensamblador] --> c5[5 Proceso de compilación]
    c5 --> toolbox
    subgraph toolbox [la caja de herramientas: leer según se necesite]
        c6[6 Macros]
        c7[7 Bucle y temporización]
        c8[8 Gráficos]
        c9[9 Entrada]
        c10[10 Sonido]
    end
    toolbox --> games
    subgraph games [proyectos resueltos]
        c11[11 Pong] --> c12[12 Snake] --> c13[13 Scroller]
    end
    games --> deeper
    subgraph deeper [para profundizar]
        c14[14 Datos y partidas guardadas]
        c15[15 Depuración]
        c16[16 Avanzado]
    end
```

## Cómo leer los bloques de código

- **Los bloques `asm`** son ensamblador de v32as. Un bloque que empieza en `_main:` es normalmente un
  *programa completo* que se ensambla tal cual, y los capítulos guardan esos programas en
  [examples/](examples/README.es.md). Un bloque sin él es un *fragmento*: necesita un programa alrededor.
- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en Windows). Una línea que empieza
  por `$ ` es un comando que escribes, y el texto que la sigue es su salida; donde no hay `$`, el
  bloque es un script o una lista de comandos.
- **Los bloques `bat`** son los equivalentes para el Símbolo del sistema de Windows.
- **Los bloques `xml`** son archivos que escriben las herramientas, copiados de una salida real.
- **Los bloques `text`** son otra salida: listados, árboles de archivos, sesiones del depurador.
- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

Las notas van en recuadros: *Nota* para algo que conviene saber, *Consejo* para una forma mejor de
hacerlo, *Importante* para algo que puede causar problemas, *Atención* para algo que puede hacerte
perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice, capítulo siguiente.

## Convenciones

- **Versión.** La serie describe **v32as `20270101-release`** y las herramientas de desarrollo oficiales
  **v26.11.05**. Ejecuta `v32as --version` para ver cuál tienes; lo que cambió entre versiones está en
  el [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md) del proyecto.
- **Fuente de verdad.** Estos capítulos enseñan; los documentos del propio proyecto son la referencia:
  el [README](https://github.com/wedge1020/v32as/blob/main/README.md) de v32as lista todas las opciones
  y formatos de archivo, y [USAGE](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md) es su
  guía por tareas. Cuando un detalle de aquí parezca no coincidir con la herramienta, fíate de la
  herramienta e infórmalo.
- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: todas las direcciones de memoria y
  todos los tamaños se cuentan en **palabras** de 32 bits (la RAM tiene 4M palabras, es decir, 16 MB).
  Una cadena ocupa una palabra por carácter.
- **Pantalla.** 640 x 360 píxeles, origen arriba a la izquierda, x hacia la derecha, y hacia abajo, 60
  fotogramas por segundo. Los colores son `0xAABBGGRR`.
- **Estilo del ensamblador.** Mnemónicos en minúsculas, registros en mayúsculas (`mov R0, 5`),
  etiquetas `_like_this:` en el margen izquierdo, instrucciones sangradas, constantes y macros en
  MAYÚSCULAS. Cada rutina tiene un comentario de cabecera que dice qué recibe, qué devuelve y qué
  modifica; el capítulo 4 explica la
  [convención de registros](04-assembly-essentials.es.md#una-convención-de-registros) que siguen todos los
  ejemplos.
- **Compilado y ejecutado.** Cada programa de ejemplo se ensambló con v32as, se empaquetó con el
  `packrom` oficial y se ejecutó en el simulador [v32sim](https://github.com/wedge1020/v32sim) con
  entrada de mando programada; las capturas de pantalla salen de esas ejecuciones.

## Las herramientas de un vistazo

| Herramienta | Función | ¿Necesaria? | Dónde |
|---|---|---|---|
| **v32as** | ensamblador: de `.asm` a `.vbin`, más el XML del cartucho y los scripts de compilación; `v32asld` enlaza archivos objeto | sí | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | de PNG a textura `.vtex` (oficial) | para texturas | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | de WAV a sonido `.vsnd` (oficial) | para sonidos | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | otros formatos de imagen y sonido a `.vtex` / `.vsnd` (de la comunidad) | solo para formatos distintos de PNG y WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | de XML, `.vbin`, `.vtex`, `.vsnd` al cartucho `.v32` (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Emulador de Vircon32 | ejecuta cartuchos `.v32` (oficial) | para jugar | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | el ensamblador oficial, al que sustituye v32as | no | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulador y depurador en modo texto: puntos de ruptura, ejecuciones sin interfaz, capturas de pantalla | recomendado | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimizador: `Make.sh` compila un gemelo optimizado de tu cartucho cuando está instalado | opcional | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |

## Contribuciones y correcciones

Si encuentras aquí un programa que no se ensambla, o una explicación que no coincide con lo que hacen
las herramientas, abre una incidencia o una pull request en el repositorio de v32ref. Todos los
programas completos de los capítulos están en [examples/](examples/README.es.md), y `make examples` en la raíz del
repositorio los compila todos; mantenerlos compilando con el v32as actual es la mejor comprobación del
texto.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [Presentación general de v32ref](../README.es.md)

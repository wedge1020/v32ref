[English](README.md) | **Español** | [Français](README.fr.md)

# Depurar y probar programas de Vircon32 con v32sim

Una serie de tutoriales y referencia para **v32sim**, el simulador y depurador
en modo texto para la consola de fantasía [Vircon32](http://www.vircon32.com/). Las
demás series de este repositorio te enseñan a *escribir* un cartucho, cada una en un
lenguaje; esta te enseña a *mirar dentro* de un cartucho en ejecución, sea cual sea el
lenguaje en que se escribió: detenerlo, avanzarlo paso a paso, leer y cambiar sus
registros, su memoria y sus puertos, pulsar sus botones desde un script, hacer fotos
de su pantalla, medir lo que cuesta un fotograma y convertir todo eso en pruebas que
se ejecutan de forma desatendida.

Esta serie forma parte de **v32ref**, una colección más amplia de documentación y
tutoriales para las v32tools: consulta la [visión general](../README.es.md). El hardware
se documenta una sola vez, en la [referencia del lenguaje ensamblador](../asmref.es.md),
y los capítulos enlazan con ella.

> [!NOTE]
> **Estado: completa.** Los 18 capítulos están escritos y siguen a v32sim
> `20270101-release`.

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32sim](https://wedge1020.github.io/v32ref/v32sim/) muestra esta serie junto a un editor, el emulador y su depurador, y un primer programa que detener e inspeccionar. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Para quién es

Has compilado al menos un cartucho de Vircon32, o estás a punto de hacerlo, con
cualquiera de las herramientas: ensamblador con [v32as](../v32as/README.es.md), C con
[v32cc](../v32cc/README.es.md), C++ con [v32cxx](../v32cxx/README.es.md), Lua con
[v32lua](../v32lua/README.es.md), o el compilador y el ensamblador oficiales. Quieres
saber por qué hace lo que hace, o demostrar que hace lo que debe.

No necesitas saber lenguaje ensamblador para empezar. Los primeros capítulos trabajan
al nivel de la máquina (registros, palabras, instrucciones), porque eso es lo que
muestra v32sim cuando no sabe nada más, y usan un pequeño programa en ensamblador
porque es la forma más corta de mostrar cada parte de la máquina. El capítulo 7
pasa a la depuración a nivel de código fuente en C, C++ y Lua, y a partir de ahí el
lenguaje en que escribiste es el que ves.

Si has leído el [capítulo de depuración](../v32as/15-debugging.es.md) de la serie de
v32as, ya conoces v32sim. Ese capítulo lo usa para encontrar fallos en ensamblador;
esta serie trata de la herramienta en sí, de todas sus partes, para todos los lenguajes.

## Orden de lectura

Lee los capítulos 1 a 4 en orden: instalan la herramienta y enseñan la sesión que
usarás para todo lo demás. Después, las partes se pueden leer según las necesites.

| # | Documento | Qué cubre |
|---|---|---|
| | **Primeros pasos** | |
| 1 | [Introducción](01-introduction.es.md) | Qué es y qué no es un simulador, qué modela v32sim y qué deja fuera, cómo se comprobó contra la consola real, sus tres formas de trabajar (una sesión de depuración, un script, una ejecución sin interfaz), la BIOS y las dos cuentas de fotogramas, dónde se sitúa en la cadena de herramientas |
| 2 | [Instalación](02-installing.es.md) | Un zip de versión o una compilación desde el código fuente (con o sin flex y bison), `make install` y `sysinstall`, las páginas de manual, qué BIOS carga y cómo elegirla, `PATH`, una lista de comprobación, solución de problemas |
| 3 | [Una primera sesión](03-first-session.es.md) | Compilar un pequeño cartucho con archivos de depuración, arrancar v32sim, leer sus líneas, `break`, `continue`, `step`, `next`, la línea en blanco, `run N`, `tbreak`, Ctrl-C, una captura de pantalla, `quit`, abreviaturas y `help` |
| 4 | [Examinar la máquina](04-looking-at-the-machine.es.md) | Los registros y sus nombres, los formatos numéricos, las páginas de memoria, las palabras de RAM y la regla de los tres dígitos, etiquetas y símbolos, `x` y las instrucciones decodificadas, cadenas, puertos de E/S, la lista de visualización, el mando a mano, la consola de texto, `inventory` |
| | **El depurador** | |
| 5 | [Detenerse donde quieras](05-stopping-where-you-want.es.md) | Puntos de ruptura en etiquetas, direcciones y líneas, `-b`, puntos de vigilancia sobre registros, puertos y memoria (por flanco, con signo), vigilar un opcode, `run N`, `until "TEXT"`, cómo interactúan las paradas |
| 6 | [Errores de la CPU](06-cpu-errors.es.md) | Los once errores de hardware, lo que la CPU deja en R0 a R3, el gestor de errores de la BIOS (StandardBios y StubBios, la línea `V32ERR`), `-e` para ver venir un error, `-x` para detenerse en él, de una pantalla de error a una línea de código fuente |
| 7 | [Depuración a nivel de código fuente](07-source-level-debugging.es.md) | Los archivos de depuración y quién los escribe (v32as, v32cc, v32lua, v32c++, las herramientas oficiales), `--source`, los modos de código fuente, `step`, `next`, `finish`, `until` por línea, `list`, los marcos y `bt`, `locals`, globales de C y miembros de structs, código optimizado tras v32opt |
| 8 | [Cambiar la máquina](08-changing-the-machine.es.md) | `set` sobre registros, memoria y puertos, el ensamblador en vivo (`asm`), `replace`, `ignore`, `save` y `restore`, comparar dos estados, cambiar el cartucho o la tarjeta de memoria |
| | **Ejecución desatendida** | |
| 9 | [Scripts y modo por lotes](09-scripts-and-batch-mode.es.md) | Archivos de órdenes y entrada estándar, `-q`, qué va a stdout y qué a stderr, `expect`, `quit N`, `-x` y los estados de salida, `--dump`, `--expect-reach`, ejecuciones reproducibles (`--fixed-clock`, `--seed`, `--fixed-cycles`) |
| 10 | [Entrada desde un script](10-input-from-a-script.es.md) | La orden `gamepad`, `--input` y `--input2` por fotograma del cartucho, dos jugadores, el teclado y el ratón de v32io, teclear en un programa de texto, `--tty` |
| 11 | [Ver la pantalla](11-seeing-the-screen.es.md) | `screenshot` y `--screenshot-at`, números de fotograma, la cuadrícula y los contornos de regiones, la consola de texto (`console`, `--console`, colores) y el texto que no puede ver, lo que modela la GPU por software |
| 12 | [Probar un juego](12-testing-a-game.es.md) | Una batería de pruebas para el Pong, el Snake y el Starfall de la serie: alcanzar una etiqueta, partidas guionizadas, comprobar la RAM y la pantalla, capturas de referencia, el ejecutor y `make test`, las mismas pruebas sobre compilaciones optimizadas, una prueba de humo de cada cartucho |
| | **Medir** | |
| 13 | [Rendimiento](13-performance.es.md) | El presupuesto del fotograma en cifras: `--frame-stats` y sus columnas, `stats` en una sesión, los dibujos de la GPU y el coste de las regiones, `--profile-top` por dirección y por función, `--profile-out`, comparar dos compilaciones |
| 14 | [Velocidad](14-speed.es.md) | Tiempo real, `--fast`, `--frame-us`, `--turbo` y lo que se salta, `--gpu-eager`, `--time-breakdown`: acortar las ejecuciones largas sin cambiar lo que calculan |
| | **Periféricos y casos especiales** | |
| 15 | [La tarjeta de memoria y v32dev](15-the-memory-card-and-v32dev.es.md) | Archivos de tarjeta, la puntuación máxima de Snake entre ejecuciones, el buzón v32dev, el host nativo (`--v32dev-host`, `dev`), dispositivos de almacenamiento y serie |
| 16 | [Ayudas de lenguaje y trazas](16-language-aids-and-traces.es.md) | Valores de Lua en memoria (`-L lua`), el montón de v32lua (`--heap`), símbolos de C, trazas de la GPU y la SPU, el sonido en un archivo WAV, V32TRACE para cartuchos traducidos |
| | **Más allá del simulador** | |
| 17 | [La caja de herramientas y el oráculo](17-the-toolbox-and-the-oracle.es.md) | Los scripts auxiliares de `tools/`, las herramientas oráculo construidas sobre la lógica de consola oficial, qué hacer cuando v32sim y el emulador no están de acuerdo, informar de un fallo |
| 18 | [Referencia rápida](18-quick-reference.es.md) | Todas las órdenes, opciones, formatos y estados de salida en unas pocas páginas |
| | [examples/](examples/README.es.md) | Los programas y los scripts de sesión de los capítulos |

```mermaid
flowchart LR
    c1[1 Introducción] --> c2[2 Instalación] --> c3[3 Primera sesión] --> c4[4 La máquina]
    c4 --> dbg
    c4 --> auto
    subgraph dbg [el depurador]
        c5[5 Detenerse] --> c6[6 Errores de la CPU]
        c5 --> c7[7 Código fuente]
        c5 --> c8[8 Cambiar el estado]
    end
    subgraph auto [ejecución desatendida]
        c9[9 Scripts] --> c10[10 Entrada] --> c11[11 Pantalla] --> c12[12 Probar un juego]
    end
    auto --> meas
    subgraph meas [medir]
        c13[13 Rendimiento] --> c14[14 Velocidad]
    end
    dbg --> special
    subgraph special [casos especiales]
        c15[15 Tarjeta de memoria]
        c16[16 Ayudas de lenguaje]
        c17[17 Caja de herramientas y oráculo]
    end
```

## Cómo leer los bloques de código

- **Los bloques `text`** son sesiones de v32sim y otras salidas. Las sesiones se
  capturaron pasando las órdenes por la entrada estándar, así que cada orden que
  teclearías aparece tras el prompt `v32sim>` que la pidió. Cuando un bloque está
  abreviado, el texto dice cómo (`head`, `grep` o `...`).
- **Los bloques `sh`** son para Linux y macOS (y el shell de MSYS2 en Windows). Una
  línea que empieza por `$ ` es una orden que tecleas, seguida de su salida;
  cuando no hay `$`, el bloque es un script o una lista de órdenes.
- **Los bloques `asm`** son ensamblador de v32as, y los bloques `c`, `cpp` y `lua`
  los demás lenguajes. Un programa completo está siempre también en [examples/](examples/README.es.md).
- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

Las notas van en recuadros: *Nota* para algo que vale la pena saber, *Consejo* para
una forma mejor, *Importante* para algo que puede causar problemas, *Atención* para
algo que puede hacerte perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice,
capítulo siguiente.

## Convenciones

- **Versión.** La serie describe **v32sim `20270101-release`**, con v32as
  `20270101-release` para compilar los ejemplos en ensamblador, v32cc
  `20270101-release` y v32opt `20270101-release` los de C, v32lua `20270101-release` los de Lua, y v32io
  `20261227-dev` la biblioteca v32dev del capítulo 15. Ejecuta `v32sim --version` para ver
  qué tienes; lo que cambió entre versiones está en el
  [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md) del proyecto.
- **Fuente de verdad.** Estos capítulos enseñan; los documentos del propio proyecto son
  la referencia: el
  [README](https://github.com/wedge1020/v32sim/blob/main/README.md) de v32sim describe
  cada orden, [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md)
  cada opción, variable de entorno y estado de salida, y `man v32sim` contiene lo
  mismo. Cuando un detalle de aquí parezca no coincidir con la herramienta, fíate de la
  herramienta e infórmalo.
- **La BIOS.** Todas las sesiones de esta serie se ejecutan con la **StubBios** que viene
  con v32sim, así que el cartucho empieza en el fotograma 2. El capítulo 2
  [explica](02-installing.es.md#qué-bios) cómo elige v32sim una BIOS y cómo hacer que
  elija esta cuando también tienes instalada la StandardBios oficial; el
  capítulo 1 [explica](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas)
  qué cambia con la otra.
- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: cada dirección y cada
  tamaño se cuentan en **palabras** de 32 bits (la RAM son 4M palabras, es decir, 16 MB).
- **Pantalla.** 640 x 360 píxeles, con el origen arriba a la izquierda, 60 fotogramas por segundo.
  Los colores son `0xAABBGGRR`.
- **Salida real.** Todas las sesiones y salidas de órdenes las produjeron las herramientas
  citadas arriba, en Linux, a partir de los archivos de sesión de [examples/](examples/README.es.md).
  Los pasos específicos de una plataforma que no se pudieron ejecutar están marcados como tales.

## Las herramientas de un vistazo

| Herramienta | Función | ¿Necesaria? | Dónde |
|---|---|---|---|
| **v32sim** | el simulador y depurador | sí | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| un compilador o ensamblador con salida de depuración | compila los cartuchos que depuras: v32as `-g`, v32cc `-g`, v32lua `-g`, v32c++ `-g` | sí, cualquiera | las [v32tools](https://github.com/wedge1020/v32tools) |
| `packrom` (y `png2vircon`, `wav2vircon`) | empaqueta el cartucho (oficial) | sí | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `StandardBios.v32` | la BIOS oficial, con el logotipo | no: v32sim trae la suya | [Emulador](https://github.com/vircon32/ComputerSoftware/releases) |
| el emulador de Vircon32 | para ver y oír lo auténtico | no | [Emulador](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | algunos de los scripts auxiliares de v32sim (capítulo 17) | solo para esos | tu sistema |

## Contribuciones y correcciones

Si una sesión de aquí no coincide con lo que imprime tu v32sim, o una explicación no
coincide con lo que hace, abre una incidencia o una pull request en el repositorio de
v32ref. Cada sesión de los capítulos es un archivo de [examples/](examples/README.es.md), así que
se puede volver a ejecutar con un v32sim más reciente y comparar.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [visión general de v32ref](../README.es.md)

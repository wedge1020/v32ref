[English](README.md) | **Español** | [Français](README.fr.md)

# Optimizar programas de Vircon32 con v32opt

Una serie de tutoriales y de referencia sobre **v32opt**, el optimizador de
ensamblador para la consola de fantasía [Vircon32](http://www.vircon32.com/).
Las series de lenguajes de este repositorio te enseñan a *escribir* un cartucho;
la [serie de v32sim](../v32sim/README.es.md) te enseña a *mirar dentro* de uno.
Esta serie trata del paso intermedio, el que la mayoría de las compilaciones ya
dan sin que se lo pidan: un programa que lee el ensamblador que escribió tu
compilador y escribe un programa más pequeño y más rápido que hace lo mismo.

Esta serie forma parte de **v32ref**, una colección más amplia de documentación
y tutoriales para las v32tools: consulta la [presentación general](../README.es.md).
La máquina se documenta una sola vez, en la
[referencia del lenguaje ensamblador](../asmref.es.md), y los capítulos enlazan con ella.

> [!NOTE]
> **Estado:** los 21 capítulos están escritos y siguen v32opt `20270101-release`.

> [!TIP]
> **Pruébalo en tu navegador**, sin instalar nada: [wedge1020.github.io/v32ref/v32opt](https://wedge1020.github.io/v32ref/v32opt/) muestra esta serie junto a un editor y el emulador, con el optimizador activado. [Cómo seguir los tutoriales](../v32emu-ide.es.md).

## Contenido

- [Para quién es: cuatro lectores](#para-quién-es-cuatro-lectores)
- [Orden de lectura](#orden-de-lectura)
- [Cómo leer los bloques de código](#cómo-leer-los-bloques-de-código)
- [Convenciones](#convenciones)
- [Las herramientas de un vistazo](#las-herramientas-de-un-vistazo)
- [Contribuciones y correcciones](#contribuciones-y-correcciones)

## Para quién es: cuatro lectores

v32opt lo usan personas que nunca miran el ensamblador y personas que lo leen
para ganarse la vida. En lugar de escribir para un término medio entre ambas,
la serie está organizada en itinerarios, y cada capítulo dice al principio para
qué lectores es.

| Lector | Tú... | Lo que te da la serie | Itinerario |
|---|---|---|---|
| **El creador de juegos** | escribes en C, C++ o Lua (o piensas hacerlo) y no lees ensamblador | cómo activar el optimizador, elegir un nivel, comprobar que el cartucho más rápido sigue siendo tu juego y qué hacer cuando no lo es; no hace falta ensamblador | Partes I y II |
| **El lector que conoce el ensamblador** | sabes qué son un registro, una carga y un salto, quizá por la [serie de v32as](../v32as/README.es.md) | cómo leer lo que hizo el optimizador, familia de pasadas a familia de pasadas, y por qué está permitido cada cambio | Partes I a III |
| **El estudiante** (y el profesor) | estás aprendiendo lenguaje ensamblador | una forma de usar el optimizador como compañero: predecir lo que hará, ejecutar una pasada, explicar la diferencia; laboratorios con respuestas | Partes III y IV |
| **El programador de ensamblador con experiencia** | sabes leer la salida y juzgarla | cómo darle al optimizador lo que necesita, ajustarlo, perfilarlo, depurar lo que produjo, encontrar la única transformación que rompió un programa y ver sus límites | Partes III y V |

El itinerario del estudiante es el puente entre los dos últimos. Un optimizador
es una colección de afirmaciones pequeñas y precisas sobre el ensamblador
(«estas dos instrucciones pueden ser una», «este valor nunca se vuelve a leer»,
«esta palabra de memoria puede vivir en un registro»), cada una de las cuales
tiene que *demostrar* antes de actuar. Verlo hacer esas afirmaciones de una en
una, y comprobarlas, es una buena forma de aprender qué significan las
instrucciones; intentar superarlo es una buena forma de aprender qué hace rápido
el código en esta máquina.

## Orden de lectura

Todo el mundo lee los capítulos 1 a 3. Después, sigue tu itinerario; las partes
están escritas para que un creador de juegos pueda parar tras la parte II sin
perderse nada.

| # | Documento | Itinerario | Qué trata |
|---|---|---|---|
| | **Parte I: Primeros pasos** | todos | |
| 1 | [Introducción](01-introduction.es.md) | todos | Qué es un optimizador, qué hace y qué no hace v32opt, la única regla, los niveles en una frase cada uno, por qué «más rápido» en Vircon32 significa «menos instrucciones», dónde se sitúa v32opt en la cadena de herramientas, los cuatro itinerarios |
| 2 | [Instalación](02-installing.es.md) | todos | Un zip de una versión publicada o una compilación desde el código fuente (make o CMake), la instalación con los scripts auxiliares, el manual en tres idiomas, `PATH`, las baterías de pruebas, una lista de comprobación, solución de problemas |
| 3 | [Una primera optimización](03-first-optimization.es.md) | todos | El ensamblador de un pequeño programa en C pasando por `-O0` hasta `-Os`: el archivo de salida, `-v` y `-t`, qué se hizo más pequeño, un bucle que pasó de 18 instrucciones por vuelta a 10, la única regla en la práctica |
| | **Parte II: El optimizador en tu compilación** | creador de juegos | |
| 4 | [El gemelo optimizado](04-the-optimized-twin.es.md) | creador de juegos | Puede que ya lo estés usando: el `NAMEOpt.v32` que generan los scripts de compilación de v32as, v32cc, v32c++ y v32lua, Pong compilado de tres formas, `NO_OPT`, `V32OPT` y `V32OPT_FLAGS`, un optimizador que falta o que falla, Makefiles, conservar los dos cartuchos |
| 5 | [Elegir un nivel](05-choosing-a-level.es.md) | creador de juegos | `-O1` a `-O3` y `-Os` en la práctica: cuatro juegos medidos en tamaño y ciclos por fotograma, un script que mide cada nivel de tu propio juego, el fotograma medio y el peor, cuándo el programa más grande es el más rápido, una tabla de decisión |
| 6 | [¿Sigue siendo mi juego?](06-is-it-still-my-game.es.md) | creador de juegos | Jugar a las dos compilaciones, la misma partida dos veces en v32sim (entrada, semilla, reloj), comparar lo que cada fotograma dibujó y reprodujo, capturas de pantalla, la diferencia esperable (una compilación sin optimizar que pierde fotogramas), la entrada y los fotogramas perdidos, cómo es una diferencia real |
| 7 | [Cuando algo se rompe](07-when-something-breaks.es.md) | creador de juegos | Un fallo real, Bounce, del síntoma al nivel, del nivel a la pasada (`-fno-NAME`), de la pasada al cambio concreto (`--trigger-max`, `-d`), ¿mi código o el optimizador?, mantener una pasada desactivada en tu compilación, escribir un informe de error |
| 8 | [Tu lenguaje y v32opt](08-your-language.es.md) | creador de juegos | Lo que cada compilador le dice al optimizador (la cabecera `;@hints`), medido: C con el `compile` oficial y con v32cc (y su `-O1`), C++ con v32c++, Lua (`-L lua` y la cabecera), ensamblador escrito a mano y un cartucho desensamblado que se rompe |
| | **Parte III: Leer el trabajo del optimizador** | lector que conoce el ensamblador, estudiante, programador con experiencia | |
| 9 | [Leer la salida](09-reading-the-output.es.md) | lector que conoce el ensamblador | El modelo de costes (un ciclo por instrucción, los inmediatos cuestan una palabra), `-t`, `-d` y sus comentarios `[DEBUG pass]`, lo que `-d` no muestra, las etiquetas nuevas, las líneas `;@`, comparar dos niveles, contar un bucle a mano y comprobarlo en v32sim al ciclo |
| 10 | [Las pasadas de mirilla](10-the-peephole-passes.es.md) | lector que conoce el ensamblador | Las diecisiete pasadas de `-O1` por familias: parejas y movimientos, reenvío y recargas, álgebra y reducción de fuerza, saltos, registros muertos y copias, con el antes y el después de cada una |
| 11 | [Análisis de función completa](11-whole-function-analysis.es.md) | lector que conoce el ensamblador | El grafo de flujo de control y el análisis de vida de `-O2`, subexpresiones comunes, funciones muertas, plegado de constantes entre bloques, eliminación del puntero de marco y `--dot` para dibujar el grafo |
| 12 | [Registros en lugar de memoria](12-registers-instead-of-memory.es.md) | lector que conoce el ensamblador | Promoción de variables locales y de bucle, la convención de llamada (¿de quién son los registros?), qué mantiene una variable en memoria, `;@home` |
| 13 | [Expansión en línea y bucles](13-inlining-and-loops.es.md) | lector que conoce el ensamblador | `-O3`: expansión en línea, inversión de bucles, desenrollado completo y parcial, integración del índice, reducción de fuerza con punteros, inmediatos repetidos, y por qué `-O3` puede ser más grande |
| | **Parte IV: Aprender ensamblador con v32opt** | estudiante, profesor | |
| 14 | [El optimizador como compañero de laboratorio](14-the-optimizer-as-a-lab-partner.es.md) | estudiante | Predecir, ejecutar, explicar: una pasada cada vez con `-f`, avanzar transformación a transformación con `--trigger-max`, leer `-d`, medir con v32sim, superar al optimizador a mano; notas para profesores |
| 15 | [Laboratorios](15-labs.es.md) | estudiante | Siete ejercicios graduados, desde «¿qué instrucciones desaparecen?» hasta «el bucle que el optimizador no puede mejorar», con los archivos y las respuestas resueltas en [examples/ch15-labs/](examples/ch15-labs/) |
| | **Parte V: Trabajar con el optimizador** | programador con experiencia | |
| 16 | [Lo que los compiladores le dicen al optimizador](16-what-compilers-tell-the-optimizer.es.md) | programador con experiencia | Las pistas `;@`: la convención de llamada, las palabras del marco que escapan, `noinline`, `volatile`, `inline` y `#pragma unroll`, escribirlas a mano |
| 17 | [Escribir ensamblador para el optimizador](17-writing-assembly-for-the-optimizer.es.md) | programador con experiencia | Las formas que reconocen las pasadas, lo que las hace rendirse, mantener el código fuera de su alcance, mezclar código escrito a mano y compilado |
| 18 | [Ajuste, perfiles y pruebas de rendimiento](18-tuning-profiles-and-benchmarks.es.md) | programador con experiencia | Los límites de los bucles, `-O3` guiado por perfil con `v32prof.py`, `bench.py`, `--tune`, comparar compiladores y lenguajes en un mismo trabajo |
| 19 | [Depurar código optimizado](19-debugging-optimized-code.es.md) | programador con experiencia | Marcadores de código fuente y registros de variables a través de las pasadas, `--check-src` y `--check-vars`, avanzar paso a paso por una compilación optimizada en v32sim, el grafo de flujo de control |
| 20 | [Dentro de v32opt](20-inside-v32opt.es.md) | programador con experiencia | El bucle hasta el punto fijo y el orden de las pasadas, las baterías de pruebas (unitarias, *lint*, diferenciales), encontrar una compilación errónea en el propio optimizador, informar y contribuir |
| 21 | [Referencia rápida](21-quick-reference.es.md) | todos | Cada opción, nivel, nombre de pasada, ajuste, pista y estado de salida en unas pocas páginas |
| | [examples/](examples/README.es.md) | | Los archivos de los capítulos |

```mermaid
flowchart LR
    c1[1 Introducción] --> c2[2 Instalación] --> c3[3 Primera optimización]
    c3 --> p2
    c3 --> p3
    subgraph p2 [Parte II: en tu compilación]
        c4[4 El gemelo] --> c5[5 Niveles] --> c6[6 ¿Sigue siendo mi juego?] --> c7[7 Cuando se rompe] --> c8[8 Tu lenguaje]
    end
    subgraph p3 [Parte III: leer el trabajo]
        c9[9 Leer la salida] --> c10[10 Mirillas] --> c11[11 Funciones completas] --> c12[12 Registros] --> c13[13 Expansión en línea y bucles]
    end
    p3 --> p4
    p3 --> p5
    subgraph p4 [Parte IV: aprender con él]
        c14[14 Compañero de laboratorio] --> c15[15 Laboratorios]
    end
    subgraph p5 [Parte V: trabajar con él]
        c16[16 Pistas] --> c17[17 Escribir para él] --> c18[18 Ajuste] --> c19[19 Depuración] --> c20[20 Dentro de v32opt]
    end
    p4 -.-> p5
```

## Cómo leer los bloques de código

- **Los bloques `sh`** son para Linux y macOS (y la shell de MSYS2 en Windows).
  Una línea que empieza por `$ ` es una orden que escribes, con su salida
  detrás; donde no hay `$`, el bloque es un script o una lista de órdenes.
- **Los bloques `asm`** son ensamblador de Vircon32: la salida del compilador, o
  la de v32opt. Cuando un bloque está recortado (sin las líneas de comentario
  `;@`, o mostrando solo una función), el texto lo dice.
- **Los bloques `text`** son otras salidas.
- **Los bloques `c`, `cpp` y `lua`** son el código fuente del que salió el
  ensamblador.
- **Los bloques `mermaid`** son diagramas, que GitHub dibuja cuando ves la página.

Las notas van en recuadros: *Nota* para algo que vale la pena saber, *Consejo*
para una forma mejor, *Importante* para algo que puede causar problemas,
*Atención* para algo que puede hacer perder trabajo.

Cada capítulo termina con una línea de enlaces: capítulo anterior, este índice,
capítulo siguiente.

## Convenciones

- **Versión.** La serie describe **v32opt `20270101-release`**. Ejecuta
  `v32opt --version` para ver cuál tienes; lo que cambió entre versiones está en
  el archivo [CHANGES](https://github.com/wedge1020/v32opt/blob/main/CHANGES.md) del proyecto.
- **Fuente de verdad.** Estos capítulos enseñan; los documentos propios del
  proyecto son la referencia: el [README](https://github.com/wedge1020/v32opt/blob/main/README.md) de v32opt
  describe cada pasada, [USAGE](https://github.com/wedge1020/v32opt/blob/main/USAGE.md)
  es su propia guía en lenguaje sencillo, `doc/` contiene las notas técnicas, `ISSUES` los
  límites conocidos y `man v32opt` cada opción. Cuando un detalle de aquí parezca
  no coincidir con la herramienta, fíate de la herramienta e infórmalo.
- **Instrucciones, palabras y ciclos.** Cada instrucción de Vircon32 tarda un
  ciclo de CPU, y un fotograma tiene 250.000; una instrucción ocupa una palabra
  de 32 bits, o dos cuando lleva un valor inmediato. Así que «menos
  instrucciones ejecutadas» *es* «más rápido», y «menos palabras» es «más
  pequeño». El capítulo 1
  [explica](01-introduction.es.md#qué-significa-más-rápido-en-esta-máquina) por qué eso
  hace de la consola un lugar especialmente honesto para estudiar un optimizador.
- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: cada dirección
  y cada tamaño se cuentan en palabras de 32 bits.
- **Salida real.** Cada salida de órdenes de un capítulo la produjeron las
  herramientas mencionadas arriba, en Linux. Donde un paso no se pudo ejecutar
  (una plataforma, una herramienta no disponible cuando se escribió el
  capítulo), el capítulo lo dice, y donde un número se contó a partir de un
  listado en lugar de medirse en una ejecución, también lo dice.

## Las herramientas de un vistazo

| Herramienta | Función | ¿Hace falta? | Dónde |
|---|---|---|---|
| **v32opt** | el optimizador | sí | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| un compilador | escribe el ensamblador que lee v32opt: v32cc, el `compile` oficial, v32c++ (a través de un compilador de C), v32lua | a partir de la parte II (el capítulo 3 trae su propio ensamblador) | las [v32tools](https://github.com/wedge1020/v32tools), [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| un ensamblador y `packrom` | convierten el ensamblador optimizado en un cartucho: v32as o el `assemble` oficial | a partir de la parte II | las v32tools, DevTools |
| **v32sim** | ejecuta las dos compilaciones sin interfaz, cuenta sus ciclos y compara sus resultados | para comprobar y medir (capítulos 5, 6, 14 y siguientes) | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| el emulador de Vircon32 | para jugar a las dos compilaciones | para jugar | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | `v32prof.py`, `bench.py` y los bancos de pruebas | capítulos 18 a 20 | tu sistema |

## Contribuciones y correcciones

Si una salida de aquí no coincide con lo que muestra tu v32opt, o una
explicación no coincide con lo que hace, abre una incidencia o una *pull
request* en el repositorio de v32ref. Las entradas de cada capítulo están en
[examples/](examples/README.es.md), así que cada ejecución se puede repetir con un v32opt
más nuevo y compararse.

Siguiente: [Introducción](01-introduction.es.md) · Arriba: [Presentación general de v32ref](../README.es.md)

[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

> **Itinerario:** todos. No hace falta saber ensamblador; los recuadros marcados *para lectores de ensamblador* se pueden saltar.

Este capítulo explica qué es v32opt, qué le hace un optimizador a un programa y qué promete no hacer, por qué hacer «más rápido» un programa de Vircon32 se reduce a ejecutar menos instrucciones, la única regla que acompaña a cualquier optimizador, los niveles de optimización en una frase cada uno, y dónde se sitúa v32opt entre las demás herramientas. Todavía no hay nada que escribir: el capítulo [2](02-installing.es.md) instala la herramienta y el capítulo [3](03-first-optimization.es.md) la ejecuta.

## Contenido

- [Qué es v32opt](#qué-es-v32opt)
- [Qué hace un optimizador, en un ejemplo](#qué-hace-un-optimizador-en-un-ejemplo)
- [Qué significa «más rápido» en esta máquina](#qué-significa-más-rápido-en-esta-máquina)
- [La única regla](#la-única-regla)
- [Los niveles en una frase cada uno](#los-niveles-en-una-frase-cada-uno)
- [Qué lee y cómo sabe qué puede cambiar](#qué-lee-y-cómo-sabe-qué-puede-cambiar)
- [Dónde se sitúa v32opt en la cadena de herramientas](#dónde-se-sitúa-v32opt-en-la-cadena-de-herramientas)
- [Lo que v32opt no hace](#lo-que-v32opt-no-hace)
- [Cuatro lectores, una herramienta](#cuatro-lectores-una-herramienta)

## Qué es v32opt

Todo lenguaje que puedes usar en Vircon32 acaba en el mismo sitio. Un compilador (el `compile` oficial para C, [v32cc](../v32cc/README.es.md) para C, [v32cxx](../v32cxx/README.es.md) para C++, [v32lua](../v32lua/README.es.md) para Lua) traduce tu código fuente a **ensamblador**: un archivo de texto con las propias instrucciones de la consola, una por línea, como `mov R0, [BP-1]` («copia una palabra de la memoria al registro R0») o `iadd R2, R3` («suma R3 a R2»). Un ensamblador convierte ese texto en el código máquina que va en el cartucho.

Un compilador se escribe para ser *correcto* antes que nada. Traduce cada parte de tu programa por separado, de una forma fija, sin mirar lo que viene antes o después. El resultado funciona, pero se repite: guarda un valor en memoria y lo vuelve a leer en seguida, suma cero, salta a la línea siguiente, mantiene un contador de bucle en memoria y lo va a buscar en cada vuelta. Algunos de los compiladores de Vircon32 no hacen deliberadamente ninguna optimización (v32cc es uno; su serie [explica por qué](../v32cc/18-advanced-features.es.md)) y se la dejan a una herramienta aparte.

**v32opt** es esa herramienta. Lee un archivo de ensamblador, encuentra esos patrones y escribe un nuevo archivo de ensamblador que hace lo mismo con menos instrucciones:

```text
your source  -->  compiler  -->  game.asm  -->  v32opt  -->  gameOpt.asm  -->  assembler  -->  cartridge
```

Trabaja sobre ensamblador, así que funciona para todos los lenguajes a la vez, y con el ensamblador que escribes a mano. Es un programa de línea de comandos sin dependencias, escrito en C, para Linux, macOS, Windows y los BSD.

## Qué hace un optimizador, en un ejemplo

Esta es una línea de C del programa del capítulo 3, dentro de un bucle que se ejecuta una vez por cada `i`:

```c
s += i; s += i * 3;
```

El compilador mantiene `s` e `i` en memoria (en `[BP-2]` y `[BP-1]`, dos palabras del marco de pila de la función), así que lo escribe como nueve instrucciones: dos cargas, una suma y un almacenamiento para `s += i`, y luego lo mismo otra vez, con una multiplicación, para `s += i * 3`:

```asm
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
```

v32opt con `-O2` escribe cuatro:

```asm
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
```

Pasaron dos cosas. Primero, v32opt demostró que nada más en la función puede ver `s` e `i` en memoria (nunca se crea un puntero a ellas, así que nada más puede leerlas ni cambiarlas a espaldas de la función), así que las mantiene en registros: `s` en R2, `i` en R3. Todas sus cargas y almacenamientos desaparecen. Segundo, con los valores en registros, el trasiego a través de R0 ya no tiene sentido, así que las sumas van directamente a R2. El bucle que contiene esta línea pasó de 18 instrucciones por vuelta a 10, y el programa calcula exactamente los mismos números.

> [!NOTE]
> **Para lectores de ensamblador.** Las dos sangrías del segundo listado no son decoración: en esta salida, las líneas que v32opt reescribió van sangradas con cuatro espacios y las que conservó con dos. El capítulo [3](03-first-optimization.es.md#qué-cambió) lo aprovecha, y el capítulo 9 muestra la forma fiable de ver cada cambio: `-d`, que escribe un comentario por cada uno, con el nombre de la pasada que lo hizo.

Eso es todo lo que es un optimizador: muchas pequeñas reescrituras de este tipo, cada una permitida solo cuando se puede demostrar que no cambia lo que hace el programa. v32opt tiene unas treinta, llamadas **pasadas**, y las ejecuta una y otra vez hasta que ninguna encuentra nada más que hacer.

## Qué significa «más rápido» en esta máquina

En un PC moderno, saber si un programa es más rápido que otro es una pregunta difícil: las cachés, los *pipelines* y los predictores de saltos hacen que el tiempo que tarda una instrucción dependa de lo que se ejecutó antes. En Vircon32 es fácil:

- **Cada instrucción tarda exactamente un ciclo de CPU.** Una multiplicación cuesta lo mismo que una suma; una carga de memoria cuesta lo mismo que una copia entre registros.
- **Un fotograma tiene 250.000 ciclos** (la CPU funciona a 15 millones de ciclos por segundo, 60 fotogramas por segundo; [el sistema en cifras](../asmref.es.md#referencia-rápida-del-sistema)). Un juego cuyo fotograma necesita más simplemente va más lento que 60 fotogramas por segundo.
- **Una instrucción es una palabra de 32 bits, o dos** cuando lleva una constante (un *inmediato*) como el `3` de `imul R1, 3` ([tamaño de las instrucciones](../asmref.es.md#tamaño-de-las-instrucciones-y-formas-de-los-operandos)).

Así que para esta consola «más rápido» significa **menos instrucciones ejecutadas**, y «más pequeño» significa **menos palabras en el programa**, y ambas cosas se pueden contar con exactitud. Eso hace de Vircon32 un lugar excepcionalmente honesto para ver trabajar a un optimizador: puedes predecir la ganancia de un cambio contando líneas, y [v32sim](../v32sim/README.es.md) puede confirmar la predicción al ciclo. La parte IV de esta serie se apoya en eso.

Los dos objetivos no siempre coinciden. Algunas pasadas hacen que un bucle vaya más rápido **copiando** su cuerpo varias veces (menos saltos y comprobaciones por elemento procesado), lo que hace el programa más grande. Los niveles de abajo son en parte una elección entre ambos.

## La única regla

> [!IMPORTANT]
> **Nunca publiques una compilación optimizada a la que no hayas jugado.**
>
> v32opt se prueba a fondo (cientos de casos unitarios, un *lint* que comprueba que ninguna pasada use nunca un registro que el programa no usaba, y un arnés que ejecuta programas aleatorios antes y después de la optimización y compara su memoria), y cada una de sus reescrituras pretende ser segura. Pero reescribe tu programa, y tu programa es el único caso que sus pruebas nunca han visto. Trata el cartucho optimizado como una compilación nueva: juégalo, compáralo con el no optimizado y conserva el no optimizado.

Es menos carga de lo que parece. Los scripts de compilación generados por las v32tools ya construyen **ambos** cartuchos uno junto al otro cuando v32opt está instalado (`game.v32` y `gameOpt.v32`: capítulo 4), y los capítulos 6 y 7 muestran cómo compararlos y qué hacer cuando difieren.

## Los niveles en una frase cada uno

Eliges cuánto hace v32opt con un **nivel**, como las opciones `-O` de la mayoría de los compiladores. No pasa nada a menos que lo pidas.

| Nivel | En una frase | Riesgo |
|---|---|---|
| `-O0` | Nada: el programa se copia tal cual (el valor por defecto). | ninguno |
| `-O1` | Ordena el desperdicio pequeño y local: unas pocas instrucciones cada vez. | muy bajo |
| `-O2` | Mira funciones enteras: mantiene las variables en registros, elimina el código y las funciones que nunca se usan, calcula de antemano los resultados constantes. | bajo |
| `-O3` | Además copia las funciones pequeñas dentro de quienes las llaman y reescribe los bucles, cambiando tamaño por velocidad. | moderado |
| `-Os` | `-O3` sin las reescrituras de bucles, para cuando el cartucho es demasiado grande. | moderado |

Cada nivel contiene los anteriores, y cualquier pasada individual se puede activar o desactivar por su nombre (`-fno-inline`, por ejemplo). El capítulo 5 trata de cómo elegir; la respuesta corta por ahora es **empieza con `-O2`**, y usa `-O3` cuando un fotograma no quepa.

## Qué lee y cómo sabe qué puede cambiar

v32opt solo ve ensamblador, pero lo lee sabiendo algo de dónde viene:

| Origen | A través de | v32opt |
|---|---|---|
| C | el `compile` oficial, o v32cc | el objetivo principal: cada pasada está diseñada en torno a esta salida |
| C++ | v32c++, y después un compilador de C | lo mismo que C: el ensamblador *es* salida de un compilador de C |
| Lua | v32lua | con `-L lua`, que informa a las pasadas de los valores etiquetados de Lua |
| ensamblador escrito a mano | tú | funciona, gana menos (el [capítulo 17](17-writing-assembly-for-the-optimizer.es.md) explica por qué y cómo escribir pensando en él) |
| un cartucho desensamblado | `unpackrom` + `disassemble` | no es seguro en ningún nivel: cualquier cambio de tamaño lo rompe ([capítulo 8](08-your-language.es.md#un-cartucho-desensamblado-no)) |

Los compiladores marcan sus funciones, marcos y bucles de formas reconocibles (etiquetas `__function_NAME:`, un marco `push BP / mov BP, SP`, etiquetas de bucle `.for_1_start:`), y las pasadas buscan esas formas. Dos compiladores más recientes van más allá: **v32cc** y **v32lua** escriben líneas de comentario que empiezan por `;@` y que enuncian hechos que el optimizador de otro modo solo podría adivinar, como «nunca se crea un puntero a esta variable» o «esta función solo puede cambiar estos registros». Estas **pistas** (*hints*) son solo comentarios, así que el ensamblador las ignora y un programa sin ellas se sigue optimizando correctamente, solo que con más cautela. El capítulo 16 trata de ellas.

## Dónde se sitúa v32opt en la cadena de herramientas

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm[".asm"]
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32c++| c
    hand[".asm escrito a mano"] --> asm
    asm -->|v32opt| opt["NAMEOpt.asm"]
    asm -->|"v32as / assemble"| vbin[".vbin"]
    opt -->|"v32as / assemble"| vbinopt["NAMEOpt.vbin"]
    vbin --> packrom
    vbinopt --> packrom
    packrom --> v32["NAME.v32"]
    packrom --> v32opt["NAMEOpt.v32"]
    v32 --> run["emulador / v32sim"]
    v32opt --> run
```

v32opt es opcional en todo momento: un cartucho construido sin él es un cartucho correcto. El diagrama muestra las dos compilaciones que hacen los scripts generados, que es como más a menudo se usa el optimizador. El ensamblador optimizado va al mismo ensamblador que el normal; nada de lo que viene después de v32opt necesita saber que se ejecutó.

## Lo que v32opt no hace

- **No cambia tu algoritmo.** Elimina el desperdicio del código que escribió el compilador; no puede convertir una forma lenta de hacer algo en una rápida. Si un fotograma se pasa mucho del presupuesto, la solución está primero en tu código fuente.
- **No compila ni ensambla.** Lee texto de ensamblador y escribe texto de ensamblador. Sigues necesitando un compilador (para todo lo que no sea ensamblador), un ensamblador y `packrom`.
- **No expande macros.** `%macro`, `%if`, `%rep` y `%include` son construcciones del preprocesador. Si se los das tal como están escritos, v32opt trata cada llamada a una macro como código que no puede ver, lo que es seguro pero deja como está el código que la rodea; los scripts de compilación le dan a v32opt el archivo preprocesado (capítulos 4 y 17).
- **No adivina intenciones.** Solo cambia lo que puede demostrar que no altera el efecto. Donde no puede demostrarlo (un salto calculado, memoria a la que podría llegar un puntero, un registro que una llamada podría cambiar), deja el código como está. Perderse una optimización es un fallo deliberado y seguro; el archivo `ISSUES` del proyecto lista los conocidos.
- **No mueve datos.** Nunca reubica direcciones escritas como números, y por eso los programas desensamblados, donde cada dirección de datos es un número, se rompen en cuanto el código cambia de tamaño (capítulo 8).

## Cuatro lectores, una herramienta

El resto de la serie está organizado para cuatro tipos de lector, descritos en el [índice](README.es.md#para-quién-es-cuatro-lectores): el **creador de juegos**, que quiere un cartucho más rápido y no lee ensamblador (parte II); el **lector que conoce el ensamblador**, que quiere saber qué cambió y por qué estaba permitido (parte III); el **estudiante**, que puede usar el optimizador para aprender ensamblador (parte IV); y el **programador de ensamblador con experiencia**, que quiere alimentarlo, dirigirlo, medirlo y depurarlo (parte V). Los capítulos 2 y 3 son para todos.

Anterior: [Índice](README.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Instalación](02-installing.es.md)

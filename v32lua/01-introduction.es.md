[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción: Vircon32, v32lua y las piezas en juego

Este capítulo explica para qué estás programando, qué es v32lua y por qué
es un *compilador*, y qué programas intervienen entre tu archivo `.lua` y
un cartucho que se ejecuta en un emulador. Todavía no hay código que
escribir; el capítulo [3](03-hello-world.es.md) es donde construyes algo. Si
ya conoces Vircon32 y quieres empezar, salta a [Instalación](02-installing.es.md).

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es v32lua](#qué-es-v32lua)
- [Por qué un compilador, y qué significa eso para tu código](#por-qué-un-compilador-y-qué-significa-eso-para-tu-código)
- [Las piezas en juego](#las-piezas-en-juego)
- [Las tres capas de API](#las-tres-capas-de-api)
- [El modelo mental de un cartucho](#el-modelo-mental-de-un-cartucho)
- [Lo que v32lua no hace](#lo-que-v32lua-no-hace)

## Qué es Vircon32

Vircon32 es una *consola de fantasía*: una consola de videojuegos que
nunca se fabricó como producto, definida en cambio por una
especificación, con emuladores que la implementan. Como la máquina es
pequeña, sencilla y está especificada por completo, puedes entenderla
entera, y eso es buena parte de su atractivo. La referencia completa del
hardware está en la [referencia del ensamblador](../asmref.es.md) de este
repositorio; las cifras que importan para programar juegos son estas
(consulta su [referencia rápida del
sistema](../asmref.es.md#referencia-rápida-del-sistema)):

| | |
|---|---|
| CPU | 32 bits, 15 millones de ciclos por segundo; a 60 fotogramas por segundo son **250.000 ciclos por fotograma** |
| Pantalla | **640 x 360** píxeles, **60 fotogramas por segundo** |
| Memoria | RAM de 4M palabras (16 MB); una ROM de cartucho de hasta 128M palabras (512 MB) |
| GPU | dibuja *regiones* rectangulares de *texturas* (cada una de hasta 1024 x 1024 píxeles, hasta 256 por cartucho, 4096 regiones por textura); un presupuesto de píxeles por fotograma de nueve pantallas completas |
| SPU | el chip de sonido: **16 canales**, 44.100 Hz, hasta 1024 sonidos por cartucho |
| Entrada | **4 mandos**, digitales: cruceta, A, B, X, Y, L, R y Start |
| Almacenamiento | una **tarjeta de memoria** de 256k palabras (1 MB) para partidas guardadas |

Tres propiedades dan forma a todo en esta serie.

**Se direcciona por palabras.** No hay bytes. Cada dirección, cada tamaño
y cada celda de memoria es una *palabra* de 32 bits; incluso un solo
carácter de una cadena ocupa una palabra entera en la directiva `string`
del ensamblador. Siempre que esta serie dé una dirección o un tamaño sin
unidad, se refiere a palabras.

**No hay sistema operativo.** La consola arranca un pequeño programa
llamado *BIOS*, que muestra un logotipo y luego cede el control a tu
cartucho. A partir de ese momento, tu código es el dueño de la máquina.
Habla con la GPU, la SPU y los mandos leyendo y escribiendo *puertos de
E/S* numerados, y es responsable de llevar el tiempo: si tarda más de
250.000 ciclos en terminar un fotograma, ese fotograma llega tarde.

**El fotograma es la unidad de tiempo.** Un juego es un bucle. Cada
pasada hace el trabajo del juego, dibuja y luego ejecuta la instrucción
`WAIT`, que detiene la CPU hasta que empieza el siguiente fotograma. La
referencia del hardware lo describe con precisión en
[Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma); el capítulo
[6](06-game-loop-and-timing.es.md) de esta serie lo trata desde el lado del
programador.

Un programa de Vircon32 se distribuye como un **cartucho**, un archivo
`.v32` que contiene el programa compilado, las texturas (`.vtex`) y los
sonidos (`.vsnd`). El formato del archivo se describe en [ROM V32
empaquetada](../asmref.es.md#rom-v32-empaquetada).

## Qué es v32lua

**v32lua** es un compilador que lee un programa en Lua y escribe lenguaje
ensamblador de Vircon32, más el pequeño archivo XML que necesita la
herramienta de empaquetado. Después usas las herramientas normales de
Vircon32 para ensamblar el resultado y empaquetarlo en un cartucho.

Se escribió para estar junto al compilador de C oficial, no encima de
él. En la cadena de herramientas oficial eliges un lenguaje, C o Lua, y a
partir de la etapa de ensamblado la compilación es la misma en ambos
casos. En el momento de escribir esto (v32lua `20270101-release`) es un
trabajo en curso: el subconjunto del lenguaje es grande, pero no está
completo (el capítulo [5](05-lua-on-vircon32.es.md) enumera lo que falta).

Además de la API nativa de Vircon32, v32lua ofrece dos *capas de
compatibilidad*, para que los cartuchos escritos para las consolas de
fantasía **PICO-8** y **TIC-80** compilen con pocos cambios o ninguno.
Esta serie trata sobre todo de la API nativa; las capas se tratan en la
sección de [referencia de la
API](api/pico8-api.es.md).

## Por qué un compilador, y qué significa eso para tu código

La mayoría de las implementaciones de Lua incluyen un *intérprete*: un
programa que lee código Lua (o bytecode) y ejecuta su significado en
tiempo de ejecución. En una máquina con una CPU de 15 MHz y 250.000
ciclos por fotograma, eso saldría caro por partida doble: el intérprete
ocupa espacio, y cada operación de Lua necesita decenas de instrucciones
de CPU solo para despacharse.

v32lua hace el trabajo por adelantado. Traduce cada sentencia de Lua a
las instrucciones de Vircon32 que hacen lo mismo, así que el cartucho
contiene **código nativo y ningún intérprete**. Una sentencia como `x = x +
speed` se convierte en una carga, una suma de coma flotante y una
escritura.

### Un valor, una palabra: NaN boxing

Las variables de Lua tienen *tipado dinámico*: `x` puede contener ahora
un número y más tarde una cadena. El coste habitual de eso es una
etiqueta de tipo guardada junto a cada valor. v32lua lo evita con un
truco llamado *NaN boxing*, que solo necesitas entender al nivel de "qué
significa para mí".

Un número de Vircon32 es un valor de coma flotante IEEE 754 de 32 bits
(`float32`). Ese formato tiene muchos patrones de bits que son "no es un
número" (NaN), y ningún resultado aritmético normal los usa nunca. v32lua
usa esos patrones para *codificar todo lo que no es un número*: `nil`,
`true` y `false`, cadenas, tablas y funciones. Los 22 bits bajos de un
patrón así contienen una carga útil, normalmente una dirección. Por
tanto, todo valor de Lua, sea cual sea su tipo, es **exactamente una
palabra de 32 bits**: cabe en un registro, una ranura de la pila, una
entrada de tabla o una variable global, y se mueve con una sola
instrucción.

Lo que esto significa para ti:

- **Los números son `float32`.** No hay un tipo entero aparte. Los enteros
  son exactos hasta 2^24 (16.777.216); por encima pierdes los dígitos
  bajos. Los contadores de bucle, las coordenadas y las puntuaciones van
  bien. (La opción `--int` compila un programa entero con enteros de 32
  bits en su lugar: [capítulo
  16](16-advanced-features.es.md#modo-entero---int).)

- **La aritmética es rápida.** Un número se guarda tal cual, así que la
  suma es la propia suma de coma flotante de la CPU, sin desempaquetar
  nada.

- **Las comprobaciones de tipo son baratas**: una máscara y una
  comparación, que es como `type()`, `#` y la indexación de tablas
  deciden qué hacer.

- **Hay un límite sobre dónde viven las cosas.** Las cargas útiles son de
  22 bits, así que las cadenas y las funciones del cartucho tienen que
  estar en los primeros 4M palabras de la ROM (16 MB de código y datos de
  cadenas; las texturas y los sonidos no cuentan). El programa se detiene
  con un mensaje claro al arrancar si te pasas.

- **La división por cero da una respuesta finita**, porque un infinito o
  un NaN se confundirían con un valor empaquetado.

La disposición completa de los bits está en el propio documento
[NaN_boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md) de v32lua.
El capítulo [16](16-advanced-features.es.md) da una visión general.

### Intrínsecos de hardware

La otra consecuencia de compilar es que v32lua puede reconocer ciertos
nombres y compilarlos a instrucciones sueltas en lugar de llamadas a
funciones. Escribir `ioports.gpu.x = 100` no es una búsqueda en una tabla
y una llamada: se convierte en una única instrucción `OUT` al puerto de
posición de dibujo de la GPU. Estos nombres se llaman **intrínsecos**.
`ioports.gpu.*`, `ioports.spu.*`, `ioports.inp.*`, `system.*`, `btn()`,
`spr()` y `rectfill()` son todos intrínsecos. El compilador notifica en
tiempo de compilación un nombre de puerto mal escrito
(`ioports.gpu.colour`).

## Las piezas en juego

Compilar es un paso de una cadena corta. Esto es todo lo que interviene
desde el código fuente hasta la pantalla:

```mermaid
flowchart TD
    LUA["game.lua<br/>(con indicaciones --# dentro)"]
    PNG["imágenes PNG"]
    WAV["sonidos WAV"]
    V32LUA["v32lua"]
    ASM["game.asm"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    ASSEMBLE["assemble"]
    VBIN["game.vbin"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX["archivos .vtex"]
    VSND["archivos .vsnd"]
    PACK["packrom"]
    V32["game.v32<br/>(el cartucho)"]
    EMU["emulador de Vircon32"]
    SIM["v32sim<br/>(depurador / sin interfaz)"]
    OPT["v32opt<br/>(opcional)"]
    OASM["gameOpt.asm"]

    LUA --> V32LUA
    PNG -. "nombradas por --#texture" .-> V32LUA
    WAV -. "nombrados por --#sound" .-> V32LUA
    V32LUA --> ASM
    V32LUA --> XML
    V32LUA --> MAKE
    ASM --> ASSEMBLE --> VBIN
    ASM -.-> OPT --> OASM -.-> ASSEMBLE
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

1. **Escribes `game.lua`**, con unos cuantos comentarios especiales que
   empiezan por `--#` (llamados *indicaciones*, en inglés *hints*) que
   describen el cartucho: su título, sus texturas y sus sonidos. Las
   indicaciones son la forma en que el compilador se entera de lo que
   contiene el cartucho. (El [capítulo 4](04-build-pipeline.es.md) las
   enumera todas.)
2. **`v32lua` lo compila.** Escribe `game.asm` (el programa, como texto
   de ensamblador de Vircon32), `game.xml` (la definición del cartucho
   que lee `packrom`), un gemelo `gameOpt.xml` para una compilación
   optimizada, y dos scripts de compilación, `Make.sh` y `Make.bat`, que
   repiten toda la cadena de abajo con un solo comando.
3. **`assemble`** (de las DevTools oficiales; `v32as` es una alternativa
   directa) convierte el texto de ensamblador en `game.vbin`, el programa
   binario.
4. **`png2vircon`** y **`wav2vircon`** convierten tus imágenes y sonidos
   a los formatos propios de la consola, `.vtex` y `.vsnd`.
5. **`packrom`** lee el XML, que nombra el `.vbin`, los archivos `.vtex`
   y los archivos `.vsnd`, y los empaqueta en un único `game.v32`.
6. **El emulador** (o `v32sim`) ejecuta el archivo `.v32`.
7. **Opcionalmente, `v32opt`** lee `game.asm`, escribe un `gameOpt.asm`
   más rápido, y los mismos pasos de ensamblado y empaquetado producen
   entonces `gameOpt.v32`. Por eso el compilador siempre escribe el XML
   gemelo.

Las herramientas oficiales se describen en la sección
[Cadena de herramientas](../asmref.es.md#cadena-de-herramientas) de la referencia del
hardware. El capítulo [2](02-installing.es.md) muestra cómo conseguir cada
una.

> [!NOTE]
> Rara vez ejecutarás estos pasos a mano. `Make.sh` lo hace todo, y el
> capítulo [4](04-build-pipeline.es.md) explica cómo hacerte cargo del
> script o sustituirlo por un Makefile.

## Las tres capas de API

"La API" es el conjunto de funciones y nombres que tu programa puede
llamar. v32lua tiene tres, y un cartucho usa exactamente una de ellas.
Eliges con una indicación (`--#api  "pico8"` o `"tic80"`); sin ninguna,
obtienes la API nativa.

| Capa | Qué es | Elígela cuando |
|---|---|---|
| **Nativa** (por defecto) | Los puertos propios de la consola y los envoltorios de v32lua: `ioports.gpu.*`, `spr(region, x, y)`, `rectfill()`, `btn()`, `music.*`, `sfx.*`, `tilemap.*`, `memcard.*`, `system.*` | Estás escribiendo un juego nuevo para Vircon32. Esta es la capa que usa la pantalla completa de 640 x 360, los 16 canales de sonido y el hardware real. **Esta serie enseña esta capa.** |
| **PICO-8** | Las funciones de PICO-8 (`_init`, `_update`, `_draw`, `spr`, `map`, `cls`, `add`, `foreach`, ...), una pantalla de 128 x 128 escalada y centrada, y el sonido y la música de PICO-8, sintetizados al compilar. Un cartucho `.p8` compila directamente | Tienes un cartucho de PICO-8 que traer, o conoces PICO-8 y quieres su estilo |
| **TIC-80** | Las funciones de TIC-80 (`TIC()`, `spr`, `map`, `btn`, `sfx`, `music`, ...), una pantalla de 240 x 136 escalada | Tienes un cartucho de TIC-80 en Lua que traer |

Elegir una capa de compatibilidad *sustituye* los nombres nativos: con
`--#api "pico8"`, `spr`, `btn` y `print` son las funciones de PICO-8 con
el orden de argumentos de PICO-8, e `ioports.*` no está disponible. No
puedes mezclar las dos en un mismo cartucho.

La referencia de cada capa, con notas sobre cómo adaptar cartuchos, está
en [api/native-api.md](api/native-api.es.md),
[api/pico8-api.md](api/pico8-api.es.md) y
[api/tic80-api.md](api/tic80-api.es.md).

## El modelo mental de un cartucho

Ten esta imagen en la cabeza y te resultará fácil situar casi todo el
resto de la serie.

```mermaid
flowchart LR
    subgraph ROM ["Cartucho (solo lectura)"]
        CODE["tu código compilado"]
        STR["literales de cadena"]
        TEX["texturas .vtex"]
        SND["sonidos .vsnd"]
        MAP["mapas de tiles (opcional)"]
    end
    subgraph CONSOLE ["Consola"]
        CPU["CPU + RAM (16 MB)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["mandos x4"]
        CARD["tarjeta de memoria (1 MB)"]
    end
    CODE --> CPU
    STR --> CPU
    CPU -- "puertos OUT / IN" --> GPU
    CPU -- "puertos OUT / IN" --> SPU
    PAD -- "puertos IN" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- El **cartucho es de solo lectura**. Tu código, tus literales de cadena,
  tus texturas y tus sonidos quedan fijados al compilar. No hay sistema
  de archivos ni `require`; `--#include` pega otros archivos Lua en tu
  programa mientras se compila.

- **Las texturas y los sonidos van numerados** en el orden de sus
  indicaciones: el primer `--#texture` es la textura 0, el segundo es la
  textura 1, y así sucesivamente. El nombre de la indicación se convierte
  en una constante que contiene ese número.

- **Dibujar es seleccionar y dar órdenes.** Para dibujar, seleccionas una
  textura y una *región* de ella (un rectángulo), fijas una posición y
  das una orden de dibujo. El `spr()` de v32lua hace los tres últimos
  pasos en una sola llamada. Las regiones las defines tú, una vez, al
  arrancar (capítulo [7](07-graphics.es.md)).

- **El tiempo son fotogramas.** Haces tu trabajo, dibujas y esperas con
  `WAIT` al siguiente fotograma. En v32lua eso es o bien un
  `system.wait()` explícito dentro de tu propio bucle (`main()`), o bien
  algo implícito al definir `game_loop()` ([capítulo
  6](06-game-loop-and-timing.es.md)).

- **La RAM es tuya, con un montón sencillo.** Las variables globales, la
  pila y el montón comparten 4M palabras. Por defecto, el montón es un
  *asignador de puntero incremental* (*bump allocator*) que nunca libera,
  así que la costumbre que hay que aprender es "crea las tablas una vez y
  reutilízalas" ([capítulo 13](13-memory-and-arenas.es.md)).

- **Guardar es la tarjeta de memoria**, un almacén aparte de 1 MB que
  lees y escribes con `memcard.*` ([capítulo 14](14-tilemaps-and-saves.es.md)).

## Lo que v32lua no hace

Para ajustar las expectativas desde el principio (la lista del capítulo
[5](05-lua-on-vircon32.es.md) es la completa):

- **No hay biblioteca estándar de Lua más allá de lo básico.** `math`,
  `string` y `table` están disponibles en parte; `os`, `io`, `coroutine`,
  `pcall`, `error`, `assert` y `select`, no.

- **No hay recolector de basura por defecto.** Dos modos opcionales
  liberan memoria: las arenas (`--gc arena`), para reservas con ámbito de
  fotograma, y un recolector de marcado y barrido (`--gc marksweep`).
  Ambos están en el [capítulo
  13](13-memory-and-arenas.es.md).

- **El teclado y el ratón necesitan hardware adicional.** La consola solo
  tiene mandos. v32lua puede leer un teclado o un ratón a través de un
  adaptador *v32io* o de un emulador modificado, como se explica en el
  capítulo [8](08-input.es.md).

- **No se admiten todas las características de Lua.** Es un compilador
  para un subconjunto grande, y las carencias documentadas se enumeran en
  la [hoja de ruta](https://github.com/wedge1020/v32lua/blob/main/README.md#roadmap--not-yet-implemented).

---

[Índice](README.es.md) · [2. Instalación](02-installing.es.md) →

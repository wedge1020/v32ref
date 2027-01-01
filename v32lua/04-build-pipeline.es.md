[English](04-build-pipeline.md) | **Español** | [Français](04-build-pipeline.fr.md)

# 4. El proceso de compilación: indicaciones, XML, scripts de compilación, Makefiles

El [capítulo 3](03-hello-world.es.md) mostró el proceso de compilación en marcha. Este capítulo lo
abre por dentro. Trata cada indicación `--#` y lo que hace, el XML del cartucho que escribe v32lua
y las reglas de las rutas que contiene, los scripts de compilación (`Make.sh`, `Make.bat` y
`Makefile`) y cuándo se reescriben, otros formatos de recursos, estructuras de proyecto, cómo
escribir tu propio Makefile, y cómo se combinan las opciones de línea de órdenes, las indicaciones
y los valores por defecto.

Todo lo que aparece aquí describe v32lua `20270101-release`. Detalles como los valores por defecto
pueden cambiar; `v32lua --help` y el
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md) del proyecto
tienen la última palabra para la versión que tengas.

## Contenido

- [Qué lee qué](#qué-lee-qué)
- [La línea de órdenes](#la-línea-de-órdenes)
- [Las indicaciones](#las-indicaciones)
- [El XML del cartucho](#el-xml-del-cartucho)
- [Estructuras de proyecto](#estructuras-de-proyecto)
- [Scripts de compilación generados](#scripts-de-compilación-generados)
- [Otros formatos de recursos: MEDIAtoVIRCON](#otros-formatos-de-recursos-mediatovircon)
- [El Makefile generado](#el-makefile-generado)
- [Escribir tu propio Makefile](#escribir-tu-propio-makefile)
- [Precedencia: opciones, indicaciones y valores por defecto](#precedencia-opciones-indicaciones-y-valores-por-defecto)
- [Diagnóstico: -v, -w, -g y compañía](#diagnóstico--v--w--g-y-compañía)
- [Errores comunes](#errores-comunes)

## Qué lee qué

Tres fuentes de ajustes alimentan al compilador, y salen cuatro tipos de archivo. Después un
segundo grupo de herramientas lee esos archivos, y la única regla que hay que recordar es que
**`packrom` lee cada ruta del XML relativa al propio archivo XML**.

```mermaid
flowchart TD
    subgraph IN ["Lo que lee v32lua"]
        SRC["game.lua<br/>y archivos de --#include"]
        HINTS["indicaciones --#<br/>(dentro del código fuente)"]
        OPTS["opciones de línea de órdenes"]
        CFG["valores por defecto internos<br/>(inc/config.h)"]
    end
    SRC --- HINTS
    HINTS --> V32LUA["v32lua"]
    OPTS --> V32LUA
    CFG --> V32LUA
    V32LUA --> ASM["game.asm"]
    V32LUA --> XML["game.xml<br/>gameOpt.xml"]
    V32LUA --> SCR["Make.sh<br/>Make.bat"]
    ASM --> AS["assemble"] --> VBIN["game.vbin"]
    PNG["archivos PNG nombrados en indicaciones"] --> P2V["png2vircon"] --> VTEX["archivos .vtex"]
    WAV["archivos WAV nombrados en indicaciones"] --> W2V["wav2vircon"] --> VSND["archivos .vsnd"]
    XML --> PACK["packrom"]
    VBIN -. "ruta en el XML" .-> PACK
    VTEX -. "ruta en el XML" .-> PACK
    VSND -. "ruta en el XML" .-> PACK
    PACK --> ROM["game.v32"]
    SCR -. "ejecuta, en orden" .-> V32LUA
    SCR -. "ejecuta" .-> AS
    SCR -. "ejecuta" .-> P2V
    SCR -. "ejecuta" .-> W2V
    SCR -. "ejecuta" .-> PACK
```

El compilador en sí nunca lee tus archivos PNG o WAV. Solo anota sus *nombres*. La conversión
ocurre en el script de compilación, o en tu Makefile, y la única responsabilidad del compilador es
asegurarse de que el XML nombre exactamente los archivos que producen esos pasos, en el orden
correcto.

## La línea de órdenes

```text
v32lua [options] file
```

`file` es la entrada. Se aceptan tres tipos:

| Entrada | Significado |
|---|---|
| `.lua` | un programa en Lua (API nativa salvo que indique otra cosa) |
| `.p8` | un cartucho de PICO-8; se compila directamente, con la API detectada |
| `.tic` | un cartucho de TIC-80 (solo cartuchos en Lua); API detectada |

Ejecutar `v32lua` sin argumentos muestra el texto de uso y termina con estado 1. Los valores de las
opciones se pueden dar como `--opt value` o como `--opt=value`.

### Las opciones básicas

| Opción | Efecto |
|---|---|
| `-o FILE` | El archivo de salida en ensamblador. Por defecto: el nombre de la entrada con la extensión cambiada a `.asm`, junto a la entrada. Una carpeta que falte se crea: `-o obj/game.asm` crea `obj/` (y las carpetas por encima) si no existe |
| `-v`, `--verbose` | Muestra las cinco etapas del compilador, los títulos de los cartuchos y cada archivo que guarda |
| `-w` | Suprime todos los avisos |
| `-g` | Escribe además `FILE.debug` (por ejemplo `game.asm.debug`): un mapa de líneas de ensamblador a líneas de Lua, más marcadores `;@src` en el ensamblador. Se usa con `v32as` y `v32sim` (capítulo [16](16-advanced-features.es.md)) |
| `-d`, `--debug` | Salida de depuración interna del compilador (para el desarrollo del compilador) |
| `-b` | Construye una **BIOS** en lugar de un cartucho (capítulo [16](16-advanced-features.es.md)); el XML lleva `type="bios"` |
| `--version`, `--help`, `-h` | Información |

### Opciones de cartucho y de compilación

Cada una de estas anula la indicación `--#` correspondiente cuando están las dos.
`v32lua --help` las lista todas.

| Opción | Igual que la indicación | Efecto |
|---|---|---|
| `--api pico8\|tic80\|vircon32` | `--#api` | La capa de API. Por defecto: detectada por el tipo de archivo, por la indicación o por los puntos de entrada (`TIC()` significa TIC-80; `_draw()`/`_update()` significan PICO-8; si no, nativa) |
| `--title TEXT` | `--#title` | Título del cartucho |
| `--titleopt TEXT` (o `--title-opt`) | `--#titleopt` | Título del cartucho optimizado |
| `--no-diff-opt-title` | `--#no-diff-opt-title` | Da al cartucho optimizado el mismo título |
| `--xml-preserve-paths` | ninguna | Conserva las rutas de los recursos tal como se escribieron y pone el XML en la carpeta del proyecto ([más abajo](#el-xml-del-cartucho)) |
| `--build-scripts[=sh,bat,make]` | ninguna | Qué scripts de compilación escribir; por defecto es `sh,bat`, y `make` añade [un `Makefile`](#el-makefile-generado) |
| `--build-script-dir DIR` | ninguna | Escribe los scripts de compilación en `DIR` |
| `-MD`, `-MF FILE` | ninguna | Escribe un archivo de dependencias de make, por defecto la salida con `.d` |
| `--no-build-scripts` | ninguna | No escribe ningún script de compilación |
| `--gc none\|arena\|marksweep`, `--gc-check` | `--#gc`, `--#gc-check` | Gestión del montón (capítulo [13](13-memory-and-arenas.es.md)) |
| `--int`, `--float` | `--#int`, `--#float` | Números enteros en lugar de float32; `--float` (el valor por defecto) anula una indicación `--#int` (capítulo [16](16-advanced-features.es.md#modo-entero---int)) |
| `--assembler NAME`, `--v32as` | `--#assembler "NAME"` | El ensamblador que ejecutan los scripts de compilación; por defecto `assemble` ([más abajo](#elegir-el-ensamblador)) |
| `--keyboard N`, `--mouse N` | `--#keyboard`, `--#mouse` | Puerto de mando (de 0 a 3) de un teclado o ratón v32io (capítulo [8](08-input.es.md)) |
| `--allow-float-as-clearcolor` | igual | Comportamiento antiguo para colores de borrado numéricos |
| `--skip-fn NAMES`, `--hook-fn FN=HOOK` | `--#skip-fn`, `--#hook-fn` | Sustituye cuerpos de funciones, o les pone un gancho (capítulo [16](16-advanced-features.es.md)) |
| `--rate HZ`, `--bezel FILE`, `--no-bezel`, `--fast-circles`, `--tic80-commit`, `--bdr-step N` | `--#rate`, `--#bezel`, `--#fast-circles`, `--#bdr-step` (`--tic80-commit` no tiene indicación) | Opciones de las capas PICO-8 y TIC-80 ([PICO-8](api/pico8-api.es.md), [TIC-80](api/tic80-api.es.md)) |

### Interruptores de generación de código

Para depurar el compilador o el optimizador, no para el uso diario:

| Opción | Efecto |
|---|---|
| `--no-direct-calls` | Llama a las funciones con nombre a través del `__builtin_exec` general en lugar de directamente |
| `--no-inline` | Nunca expande en el sitio la llamada a una función diminuta `return <expr>` |
| `--no-hints` | Omite las líneas de comentario `;@` que le cuentan a `v32opt` datos sobre el código |
| `--no-runtime-trim` | Conserva toda la biblioteca del entorno de ejecución en el `.asm`, no solo las rutinas a las que puede llegar el programa |
| `--runtime-trim-stats` | Muestra cuánto del entorno de ejecución se conservó, por ejemplo `v32lua: runtime kept 288 of 841 routines/labels, 2120 of 6972 lines` |
| `--gc-stress` | Con `--gc marksweep`: recolecta antes de cada reserva de memoria (muy lento) |

## Las indicaciones

Una **indicación** es un comentario de Lua que empieza por `--#` y le dice algo al compilador
sobre el cartucho. Para Lua es un comentario y no tiene ningún efecto en tiempo de ejecución.

### Cómo se leen las indicaciones

- Una indicación ocupa una línea: `--#name arguments`. Las cadenas deben ir entre
  **comillas dobles**.
- Pon las indicaciones al principio del archivo. (Se reconocen en cualquier sitio donde pueda
  aparecer una sentencia, incluso dentro de una función, y siguen contando; pero una indicación
  enterrada en el código es fácil de pasar por alto.)
- **El orden importa en los recursos.** Las texturas se numeran 0, 1, 2, ... en el orden en que
  aparecen sus indicaciones *después* de pegar los archivos de `--#include`; los sonidos igual,
  por separado de las texturas. Los números coinciden con las líneas `<texture>` y `<sound>` del
  XML.
- Los nombres de los recursos (`ship` en `--#texture ship "..."`) se convierten en nombres que
  puedes usar en el código y que contienen el número del recurso.
- **Una indicación que el compilador no puede leer se notifica**, no se ignora. En las cuatro
  indicaciones que nombran un archivo (`--#texture`, `--#sound`, `--#tilemap`, `--#include`) es un
  **error** y la compilación se detiene:

  ```text
  [Semantic Error] on line 1: --#texture: cannot read the hint '--#texture bg x.png'; expected --#texture NAME "path" (a name, then the path in double quotes; single quotes and bare paths are not accepted)
  ```

  Un `--#title` sin texto entre comillas, una indicación sin ningún valor y un nombre de
  indicación que el compilador no conoce son **avisos**: la indicación se ignora y la compilación
  sigue.

  ```text
  [Semantic Warning] on line 1: --#title: expected the text in double quotes, e.g. --#title "My Game"; hint ignored (got '--#title Foo')
  [Semantic Warning] on line 2: --#rate: missing value; hint ignored
  [Semantic Warning] on line 3: unknown hint '--#foo' ignored (known hints: api, p8, title, titleopt, version, texture, sound, tilemap, include, rate, bezel, keyboard, mouse, gc, gc-check, int, float, fast-circles, skip-fn, hook-fn, bdr-step, allow-float-as-clearcolor, no-diff-opt-title, assembler); to write a plain comment, put a space after the dashes: -- #...
  ```

  (Los avisos están acortados aquí: cada uno muestra también la línea del código fuente.)
  Por tanto, un comentario que simplemente empiece por `--#` provoca un aviso; escribe `-- #` (un
  espacio después de los guiones) para un comentario normal. Una línea de cartel `--###` no se
  notifica.
- Una indicación en la línea de órdenes (`--title`, `--api`, ...) gana a la misma indicación en el
  código fuente ([precedencia](#precedencia-opciones-indicaciones-y-valores-por-defecto)).

### Referencia de indicaciones

**Identidad del cartucho**

| Indicación | Qué hace | Para qué la usarías |
|---|---|---|
| `--#title "Text"` | El título del cartucho, hasta 63 caracteres, lo máximo que acepta `packrom`; uno más largo se recorta, con un aviso. | Se muestra en los menús y en la tarjeta de memoria. Sin ella el título es el nombre del archivo fuente sin la extensión |
| `--#version "1.0"` | La cadena de versión del cartucho en el XML. Por defecto `1.0`. | Marcar versiones publicadas |
| `--#titleopt "Text"` | El título del gemelo optimizado. Por defecto: el título más ` [optimized]`. | Distinguir las dos compilaciones |
| `--#no-diff-opt-title` | El gemelo conserva exactamente el mismo título. Un `--#titleopt` explícito sigue ganando. | Cuando no quieres el sufijo |

**Recursos**

| Indicación | Qué hace | Notas |
|---|---|---|
| `--#texture NAME "path/image.png"` | Añade la textura número N (0, 1, 2, ...). `NAME` contiene N. | Un cartucho puede tener hasta 256 texturas. El XML nombra el `.vtex` convertido. La ruta va entre **comillas dobles**; una ruta sin comillas o con comillas simples es un error. Las imágenes que no son PNG las convierte [MEDIAtoVIRCON](#otros-formatos-de-recursos-mediatovircon) |
| `--#sound NAME "path/sound.wav"` | Añade el sonido número N. `NAME` contiene N. | El XML nombra el `.vsnd` convertido. Para `wav2vircon` los archivos WAV deben ser de 44100 Hz, 16 bits, estéreo. Los demás formatos de sonido van a [MEDIAtoVIRCON](#otros-formatos-de-recursos-mediatovircon) |
| `--#tilemap NAME "path/map.csv"`, o `"path/map.tmx" ["Layer"]`, o `"path/map.vmap" WIDTH [HEIGHT]` | Lee un mapa de tiles en CSV, una capa de un mapa de Tiled o un `.vmap`, al compilar y lo incrusta en la ROM. `NAME` se usa con `tilemap.*` y en las constantes `NAME_WIDTH` y `NAME_HEIGHT`. | No es un tipo de archivo de Vircon32: los datos van dentro del programa. La ruta es relativa a la carpeta del archivo fuente. Capítulo [14](14-tilemaps-and-saves.es.md) |
| `--#include "file.lua"` | Pega aquí el archivo en tu programa, antes del análisis sintáctico. | La única forma de repartir un programa en varios archivos. Capítulo [15](15-libraries-and-structure.es.md) |

`--#include` acepta comillas simples o dobles, puede ir sangrado, y se tolera un `-- comment` al
final. El archivo se busca en los
[sitios que se enumeran en el capítulo 2](02-installing.es.md#dónde-encuentra-v32lua-su-biblioteca-de-inclusión).
Cada archivo se incluye como mucho una vez, se detectan los ciclos, y los mensajes de error
indican el archivo y la línea correctos.

**Selección de API y opciones de capa**

| Indicación | Qué hace |
|---|---|
| `--#api "pico8"`, `"tic80"` o `"vircon32"` | Selecciona la capa de API, con los mismos valores que `--api` (`native` y `v32` también valen para la API nativa, que es la de por defecto). Ponla la primera del archivo, antes de cualquier sintaxis propia de una capa. Un nombre desconocido es un error que enumera las opciones |
| `--#p8 "cart.p8"` | PICO-8: toma la hoja de sprites, las banderas y el mapa de un archivo `.p8`; implica `--#api "pico8"` |
| `--#rate 11025\|22050\|44100` | Frecuencia de muestreo de los sonidos sintetizados a partir de un cartucho de PICO-8 o TIC-80 (por defecto 22050). `--#p8rate` es el nombre antiguo |
| `--#bezel off\|on\|"art.png"` | Paneles laterales de PICO-8 |
| `--#fast-circles` | PICO-8 y TIC-80: los círculos rellenos grandes se dibujan más rápido, con bordes ligeramente distintos |
| `--#bdr-step N` | TIC-80: llama a `BDR(row)` cada N filas |

**Opciones del entorno de ejecución y de dispositivos**

| Indicación | Qué hace |
|---|---|
| `--#gc none\|arena\|marksweep` | Gestión del montón; `arena` añade `arena.mark()` y `arena.release()`, `marksweep` añade un recolector de basura y `collectgarbage()` (capítulo [13](13-memory-and-arenas.es.md)) |
| `--#gc-check` | Con `arena`: detecta los almacenamientos que sobrevivirían a una arena (para compilaciones de desarrollo) |
| `--#int`, `--#float` | Compila el programa con números enteros de 32 bits, o con los float32 por defecto (capítulo [16](16-advanced-features.es.md#modo-entero---int)). Solo API nativa |
| `--#assembler "NAME"` | El ensamblador que ejecutan los scripts de compilación ([más abajo](#elegir-el-ensamblador)) |
| `--#keyboard 0..3`, `--#mouse 0..3` | Puerto de mando del teclado o ratón v32io (por defecto 2 y 3) |
| `--#allow-float-as-clearcolor` | Un número pasado a `ioports.gpu.clear` conserva sus bits de float como color (comportamiento antiguo) |
| `--#skip-fn names`, `--#hook-fn fn=hook` | Compila funciones con el cuerpo vacío, o llama antes a un gancho (capítulo [16](16-advanced-features.es.md)) |

> [!NOTE]
> Los nombres de los recursos deben ser identificadores válidos de Lua y no chocar con tus
> propias variables. Los números se asignan por posición, así que reordenar las líneas
> `--#texture` cambia qué textura es cuál. Los nombres siguen siendo correctos porque son
> constantes, pero cualquier XML escrito a mano, o una lista de texturas en un Makefile, debe
> mantenerse al día.

## El XML del cartucho

En cada compilación, v32lua escribe el XML que necesita `packrom`: `game.xml`, y su gemelo
`gameOpt.xml`.

### Estructura

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Space Invaders Vircon32" version="1.2" />
<binary path="game.vbin" />
<textures>
    <texture path="background.vtex" /> <!-- bg_space -->
    <texture path="ship.vtex" /> <!-- spr_player -->
</textures>
<sounds>
    <sound path="laser.vsnd" /> <!-- sfx_laser -->
    <sound path="stage1.vsnd" /> <!-- bgm_stage1 -->
</sounds>
</rom-definition>
```

(de un código fuente con `--#texture bg_space "assets/textures/background.png"`
y demás, compilado con `-o obj/game.asm`).

| Elemento | Significado |
|---|---|
| `<rom type=...>` | `cartridge` normalmente; `bios` con `-b`. El título se escapa para XML (`&`, `<`, `>`, `"`) |
| `<binary path=...>` | El programa ensamblado. No existe hasta que `assemble` lo crea |
| `<textures>` / `<texture>` | Una línea por cada `--#texture`, en orden. El comentario final nombra la indicación |
| `<sounds>` / `<sound>` | Una línea por cada `--#sound`, en orden |

La cabecera de la ROM guarda un título de hasta 63 caracteres (el apartado
[Packed V32 ROM](../asmref.es.md#rom-v32-empaquetada) de la referencia del hardware enumera los campos),
así que usa títulos cortos.

### Dónde se esperan los archivos: nombres sin ruta

`packrom` lee cada ruta del XML **relativa al archivo XML**. Por eso v32lua escribe el XML
**junto al archivo de `-o`** y solo pone en él *nombres de archivo*:

- el programa es `game.vbin`, con el nombre del archivo de `-o`;
- `assets/textures/ship.png` se convierte en `ship.vtex` (se quita la carpeta y se cambia la
  extensión);
- `assets/music/stage1.wav` se convierte en `stage1.vsnd`.

Así que los archivos convertidos tienen que acabar **en la misma carpeta que el XML**.
En la estructura del [capítulo 3](03-hello-world.es.md) esa es la carpeta del proyecto; con
`-o obj/game.asm` es `obj/`, y a `png2vircon` se le indica que escriba ahí (`-o obj/ship.vtex`).
La ventaja es que no hay que editar nada: el proyecto se compila desde cualquier carpeta.

> [!IMPORTANT]
> Esta es, con diferencia, la causa más habitual de los errores de "file not found" de
> `packrom`: el `.vtex` o el `.vsnd` no está donde el XML lo espera.
> Convierte cada recurso a *la carpeta que contiene el XML*, con el nombre que muestra el XML.

**El mismo nombre de archivo en dos carpetas.** Si dos recursos se reducen al mismo nombre, el
primero se lo queda y el siguiente conserva justo las carpetas necesarias para ser único.
`textures/ship.png` y `textures/extra/ship.png` dan `ship.vtex` y `extra/ship.vtex`; el segundo se
espera en `extra/` junto al XML (el script de compilación la crea). Cuando las carpetas no bastan
para distinguirlos (`textures/ship.png` y `textures/ship.jpg`), el último recibe `_2`, con un
aviso:

```text
---- warning: texture 'a' and 'c' would both be 'ship.vtex' in the XML: 'c' is written as 'ship_2.vtex' ----
```

**Una indicación que nombra un archivo convertido.** Si la indicación ya dice `.vtex` (o `.vsnd`),
el XML nombra ese archivo. El script de compilación generado usa entonces un PNG (o WAV) con el
mismo nombre que esté a su lado, si lo hay, y si no copia el `.vtex` a su sitio.

### `--xml-preserve-paths`: conservar las rutas

Con `--xml-preserve-paths` el XML conserva las rutas de los recursos **tal como se escribieron**
en las indicaciones (con la extensión del archivo convertido), y se traslada a la *carpeta del
proyecto*:

- la carpeta del **archivo fuente**; o
- la carpeta **padre** de la del código fuente, cuando el código fuente está en una carpeta
  llamada `src` y la salida en una hermana como `obj/`.

`<binary>` pasa a ser la ruta del `.vbin` relativa al XML, y las rutas de las indicaciones se
recalculan respecto a la carpeta del XML. Para el proyecto `src/game.lua`, `src/assets/ship.png`,
compilado con `v32lua --xml-preserve-paths -o obj/game.asm src/game.lua`:

```xml
<binary path="obj/game.vbin" />
<textures>
    <texture path="src/assets/ship.vtex" /> <!-- ship -->
</textures>
<sounds>
    <sound path="src/sounds/beep.vsnd" /> <!-- beep -->
</sounds>
```

y el XML es `game.xml` en la raíz del proyecto, junto a `src/` y `obj/`.
Los archivos `.vtex` y `.vsnd` van ahora **junto a sus originales**
(`src/assets/ship.vtex`) y no se reúne nada en `obj/`. Cuando el código fuente *no* está en
`src/`, el XML va en la propia carpeta del código fuente y las rutas son relativas a ella (así que
un `-o ../obj/game.asm` da `<binary path="../obj/game.vbin" />`).

Úsalo cuando tus recursos vivan junto al código fuente y quieras el XML también ahí; no lo uses
si prefieres la estructura más sencilla de «todo lo compilado acaba en `obj/`». Los dos modos no
se pueden mezclar en una misma compilación.

### El gemelo optimizado

Junto a `game.xml`, v32lua siempre escribe `gameOpt.xml`: idéntico salvo por
`<binary path="gameOpt.vbin" />` y el título. Es para la compilación que pasa por `v32opt`:

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble obj/gameOpt.asm -o obj/gameOpt.vbin
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Como el gemelo apunta a los mismos archivos de textura y sonido, nada se convierte dos veces, y no
hace falta un paso de `sed` para reescribir el XML.

**Reglas del título**, para que puedas distinguir los dos cartuchos en un menú:

| Ajuste | Título normal | Título optimizado |
|---|---|---|
| nada fijado | nombre del archivo, p. ej. `game` | `game [optimized]` |
| `--#title "Space"` | `Space` | `Space [optimized]` |
| `--#title "Space"` más `--#titleopt "Space (fast)"` | `Space` | `Space (fast)` |
| `--#title "Space"` más `--#no-diff-opt-title` | `Space` | `Space` |
| un `titleopt` y también `no-diff-opt-title` | | gana el `titleopt` |
| el título ya termina en ` [optimized]` | | no se añade dos veces |

En la línea de órdenes, `--title`, `--titleopt` y `--no-diff-opt-title` hacen lo mismo y tienen
prioridad sobre las indicaciones. Para un cartucho de PICO-8 o TIC-80, el título por defecto es el
propio título del cartucho (PICO-8: la primera línea de comentario; TIC-80: el metadato
`-- title:`), con el prefijo `[PICO8]` o `[TIC80]`.

El gemelo se escribe tanto si usas el optimizador como si no; no cuesta nada.

## Estructuras de proyecto

Dónde escribe las cosas el compilador depende de `-o` y de dónde esté el código fuente. Tres
estructuras cubren la mayoría de los proyectos.

### Plana: todo en una carpeta

```text
hello/
  hello.lua
  assets/ship.png
  (generated:) hello.asm hello.xml helloOpt.xml Make.sh Make.bat
               hello.vbin ship.vtex bin/hello.v32
```

Esta es la estructura del capítulo 3: `v32lua hello.lua`. El XML y los archivos convertidos están
junto al código fuente. Es sencilla y un poco desordenada.

### Fuentes, objetos y binarios por separado

```text
project/
  src/
    game.lua
    assets/ship.png
    sounds/beep.wav
  obj/                    (intermediate files)
    game.asm  game.xml  gameOpt.xml
    game.vbin  ship.vtex  beep.vsnd
  bin/                    (cartridges)
    game.v32  gameOpt.v32
  Make.sh  Make.bat       (in the project folder, not in src/)
```

Se construye con `v32lua -o obj/game.asm src/game.lua`. El compilador se da cuenta de que el
código fuente está en `src/` y la salida en una carpeta hermana, y trata la **carpeta padre como
carpeta del proyecto**: ahí van los scripts de compilación. El XML va junto al archivo de `-o`
(`obj/`), con nombres sin ruta, y los recursos convertidos también se esperan en `obj/`. Las rutas
de las indicaciones como `assets/ship.png` se buscan relativas al directorio actual o, si no están
ahí, relativas al archivo fuente. Las rutas de `--#tilemap`, que el propio compilador lee, son
relativas a la carpeta del archivo fuente, igual que las de texturas y sonidos (consulta el
[capítulo 14](14-tilemaps-and-saves.es.md)). Esta es la estructura de
[examples/hello-make](examples/hello-make/).

El compilador crea `obj/` (y `v32as` también crea la carpeta de su archivo de `-o`), así que
`v32lua -o obj/game.asm src/game.lua` funciona en una carpeta recién creada. Las demás
herramientas no: `png2vircon`, `wav2vircon`, `assemble` y `packrom` fallan si falta su carpeta de
salida, así que `Make.sh` ejecuta `mkdir -p` para cada carpeta que necesita y un Makefile hace lo
mismo (la regla `obj bin:`). Con esta estructura, limpiar es `rm -rf bin obj`: el código fuente y
los recursos quedan intactos, y la siguiente compilación vuelve a crear las carpetas.

### Recursos junto al código fuente, XML en la raíz del proyecto

```text
project/
  src/game.lua
  src/assets/ship.png         ship.vtex is made here, next to it
  obj/game.asm  obj/game.vbin
  game.xml  gameOpt.xml       (project root)
  Make.sh  Make.bat
  bin/game.v32
```

Se construye con `--xml-preserve-paths`, como arriba. El script generado convierte entonces cada
textura *junto a su original* y llama a `packrom game.xml -o bin/game.v32`.

En programas más grandes, los propios archivos fuente suelen guardarse en `src/` y se reúnen con
`--#include` (capítulo [15](15-libraries-and-structure.es.md)); el archivo principal es el que le
pasas a `v32lua`.

## Scripts de compilación generados

Salvo que pases `--no-build-scripts`, cada compilación correcta escribe `Make.sh` (Linux y macOS,
ejecutable, `#!/bin/bash`) y `Make.bat` (Windows, fines de línea CR LF). Contienen toda la
compilación de **este** programa, deducida de la misma información que el XML.
`--build-scripts=sh,bat,make` elige cuáles escribir, y `--build-script-dir DIR` dónde.

### Qué hace cada paso

El script se construye como un plan y después se escribe en este orden:

| # | Paso | Qué se escribe |
|---|---|---|
| 1 | Cabecera y `cd` | el script se cambia a su propia carpeta (`cd /d "%~dp0"` en el archivo por lotes): así cada ruta es relativa a él y funciona desde cualquier sitio |
| 2 | Comprobar las herramientas | `v32lua`, el ensamblador (`assemble`), `packrom` y, si hay recursos, los conversores; si falta uno, la compilación se detiene con `ERROR: NAME is needed to build, but was not found in PATH` |
| 3 | ¿Está el optimizador? | `v32opt` encontrado y `NO_OPT` sin fijar; si no, `note: v32opt not used -- skipping the optimized (Opt) build` |
| 4 | Crear carpetas | `mkdir -p bin`, `obj` y cualquier carpeta a la que se convierta un recurso; se borra un `bin/gameOpt.v32` antiguo |
| 5 | Compilar el código Lua | `"$V32LUA" --no-build-scripts [your options] -o obj/game.asm src/game.lua`, y después, para el gemelo, `"$V32OPT" -L lua $V32OPT_FLAGS -o obj/gameOpt.asm obj/game.asm` (por defecto `v32opt -L lua -O3 ...`) |
| 6 | Ensamblar el código ASM | `"$ASSEMBLER" obj/game.asm -o obj/game.vbin`, y lo mismo para el gemelo |
| 7 | Convertir las texturas y los sonidos | `"$TEXCONV" src/assets/ship.png -o obj/ship.vtex` por cada `--#texture`, `"$SNDCONV" src/sounds/beep.wav -o obj/beep.vsnd` por cada `--#sound` |
| 8 | Empaquetar la ROM | `"$PACKROM" obj/game.xml -o bin/game.v32`, y el gemelo a partir de `obj/gameOpt.xml` |
| 9 | Informar | `BUILD SUCCESSFUL`, o `BUILD FAILED` y estado de salida 1 |

Las órdenes de la compilación normal van seguidas de `|| abort_build` en el script de shell
(`|| goto :failed` en el archivo por lotes). Si falla un paso optimizado, es un aviso, no un
fallo: el script lo dice (`warning:
v32opt failed -- skipping the optimized (Opt) build`, `warning: the
optimized code did not assemble -- skipping the optimized (Opt) build` o
`warning: the optimized cartridge was not packed`), no conserva ningún gemelo y termina el
cartucho normal.

Los scripts leen estas variables de entorno, las mismas que leen los scripts de v32as, v32cc y
v32c++:

| Variable | Efecto |
|---|---|
| `V32LUA`, `PACKROM` | el compilador y el empaquetador que se ejecutan |
| `ASSEMBLER` | el ensamblador que se ejecuta (por defecto `assemble`, o el [elegido](#elegir-el-ensamblador) al compilar) |
| `PNG2VIRCON`, `WAV2VIRCON`, `MEDIACONV` | los conversores (por defecto `png2vircon`, `wav2vircon`, `MEDIAtoVIRCON`) |
| `FORCE_MEDIACONV` | cualquier valor: [MEDIAtoVIRCON](#otros-formatos-de-recursos-mediatovircon) convierte también PNG y WAV |
| `NO_OPT` | cualquier valor omite la compilación optimizada |
| `V32OPT` | el optimizador que se ejecuta, para uno que no esté en el `PATH` (por defecto `v32opt`) |
| `V32OPT_FLAGS` | sus opciones (por defecto `-O3`); `-L lua` se añade siempre |

```sh
$ NO_OPT=1 ./Make.sh             # solo bin/game.v32
$ V32OPT_FLAGS=-Os ./Make.sh     # el gemelo a -Os
```

(En el archivo por lotes: `set V32OPT_FLAGS=-Os`, y después `Make.bat`.) Elegir un nivel es el
tema de la [serie de v32opt](../v32opt/README.es.md).

Un script para la estructura de `src/` y `obj/` de arriba contiene, en su parte central (aquí se
omiten los pasos optimizados):

```sh
"$V32LUA" --no-build-scripts -o obj/game.asm src/game.lua || abort_build

"$ASSEMBLER" obj/game.asm -o obj/game.vbin || abort_build

"$TEXCONV" src/assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" src/sounds/beep.wav -o obj/beep.vsnd || abort_build

"$PACKROM" obj/game.xml -o bin/game.v32 || abort_build
```

Con `--xml-preserve-paths` el mismo script convierte en cambio dentro de las carpetas del código
fuente y empaqueta el XML desde la raíz del proyecto:

```sh
"$V32LUA" --no-build-scripts --xml-preserve-paths -o obj/game.asm src/game.lua || abort_build
"$ASSEMBLER" obj/game.asm -o obj/game.vbin || abort_build
"$TEXCONV" src/assets/ship.png -o src/assets/ship.vtex || abort_build
"$SNDCONV" src/sounds/beep.wav -o src/sounds/beep.vsnd || abort_build
"$PACKROM" game.xml -o bin/game.v32 || abort_build
```

**Las opciones se trasladan.** La línea de `v32lua` del script repite las opciones que diste:
`--api`, `--title`, `--titleopt`, `--no-diff-opt-title`,
`--rate`, `--bezel`, `--no-bezel`, `--fast-circles`, `--gc`, `--gc-check`,
`--gc-stress`, `--int`, `--float`, `--no-runtime-trim`,
`--allow-float-as-clearcolor`, `--keyboard`, `--mouse`,
`--xml-preserve-paths`, `--skip-fn`, `--hook-fn`, `--tic80-commit`,
`--bdr-step`, `--no-direct-calls`, `--no-inline` y `-w`. `--assembler` se convierte en el valor
por defecto de la variable `ASSEMBLER`. Con `-g`, la línea de compilación recibe `-g` y la de
ensamblado recibe `-g program` (para que el ensamblador escriba el mapa de direcciones que lee el
depurador). Con `-b`, tanto `v32lua` como `assemble` reciben `-b`, y también MEDIAtoVIRCON (como
`--bios`) para los sonidos que convierte. (`-v`, `-d` y `--no-hints` no se repiten.) El script
nunca es más completo que la orden que ejecutaste cuando se escribió.

**Límites.** Los mapas de Tiled (`tiled2vircon`) no los cubren los scripts generados; usa
`--#tilemap`, o añade la línea de conversión a tu propia copia.

### Elegir el ensamblador

Los scripts ejecutan el `assemble` oficial salvo que digas otra cosa. (La opción es nueva en
v32lua `20261214-dev`.) `v32as`, el sustituto directo, se puede elegir en tres sitios:

```sh
v32lua --v32as -o obj/game.asm src/game.lua    # abreviatura de --assembler v32as
ASSEMBLER=v32as ./Make.sh                      # para una sola compilación
```

```lua
--#assembler "v32as"
```

La opción gana a la indicación, y `ASSEMBLER` en el entorno gana a ambas. Los scripts usan la
línea de órdenes que acepta `assemble` (`-o`, `-b`, `-g
program`), así que cualquier programa que nombres tiene que aceptarla, como hace `v32as`. Con
`-g` y `v32as` el depurador recibe además
[variables locales](16-advanced-features.es.md#-g-y-depuración-a-nivel-de-código-fuente).

### Reglas de regeneración

Los scripts los reescriben las *compilaciones*, no las *ejecuciones del script*.
Las reglas exactas (de `src/buildscript.c`):

1. **Una compilación (sin `--no-build-scripts`) escribe los scripts que se le pidieron**
   (`Make.sh` y `Make.bat` salvo que `--build-scripts` diga otra cosa) en la carpeta del
   proyecto: junto al código fuente, o en la carpeta padre cuando el código fuente está en `src/`
   y la salida en una hermana.
2. **Antes de sobrescribir, el compilador lee el principio de cualquier script existente**
   (unos 600 bytes). Si contiene el texto `Generated by
   v32lua` (que todo script generado tiene cerca del principio), el archivo se considera propio de
   v32lua y se sustituye.
3. **Si ese texto no aparece, el archivo se deja en paz**, y el compilador muestra un aviso:

   ```text
   [Semantic Warning]: /home/me/hello/Make.sh exists and was not generated by v32lua; leaving it alone (--no-build-scripts silences this)
   ```

   Tu versión nunca se toca.
4. **La orden `v32lua` dentro de un script generado pasa `--no-build-scripts`**, así que
   ejecutar `./Make.sh` nunca reescribe el script. Por tanto, los cambios que hagas en un script
   generado sobreviven mientras compiles *a través* del script. Se pierden la próxima vez que
   ejecutes `v32lua` a mano sobre el código fuente.
5. `Make.sh`, `Make.bat` y `Makefile` se juzgan por separado.
6. Hay un nombre de script por carpeta. Un segundo programa compilado en la misma carpeta
   sustituye el script del primero.

El comentario de cabecera que escribe el generador dice "Edit freely: v32lua leaves
a Make.sh it did not write alone". Léelo con la regla 2 en mente: es la **marca** que le dice a
v32lua que el archivo es suyo.

### Hacerte cargo del script de compilación

Para conservar tus cambios para siempre, dile a v32lua que el archivo es tuyo quitando la marca:

1. Ejecuta `v32lua game.lua` una vez para obtener un script que se ajuste a tu proyecto.
2. Abre `Make.sh` y cambia la línea `# Generated by v32lua
   20270101-release for game.lua.` por cualquier otra cosa (por ejemplo `# Based on
   output of v32lua 20270101-release, edited by hand.`).
3. Edita el resto. A partir de ahora una compilación lo deja en paz (y avisa una vez por
   compilación salvo que pases `--no-build-scripts`).

Haz lo mismo con `Make.bat` si compilas en Windows. Los cambios típicos son añadir un paso que
copie archivos extra, añadir `-g` o ejecutar el emulador al final. (Para otro ensamblador hay
[un ajuste](#elegir-el-ensamblador).)

> [!TIP]
> Pon `--no-build-scripts` en la línea de compilación de tus propios scripts (el generado ya lo
> hace), y en cualquier Makefile. Así una compilación rutinaria no escribe un `Make.sh` en tu
> árbol.

## Otros formatos de recursos: MEDIAtoVIRCON

Los conversores oficiales leen PNG y WAV.
[MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) es un conversor de la comunidad que
convierte otras imágenes (JPEG, GIF, BMP, TGA, WebP, ...) en `.vtex` y otros sonidos (MP3, Ogg,
FLAC, ...) en `.vsnd`, usando FFmpeg
([cómo instalarlo](02-installing.es.md#paso-3-herramientas-opcionales)). Una indicación puede nombrar un
archivo así, y los scripts y el Makefile generados hacen el resto:

- Los archivos `.png` y `.wav` van a `png2vircon` y `wav2vircon`, como antes.
  MEDIAtoVIRCON los sustituye cuando no se encuentra el conversor oficial, o siempre con
  `FORCE_MEDIACONV=1`.
- Cualquier otro formato va a MEDIAtoVIRCON (`MEDIACONV` nombra el programa). Un proyecto que
  solo usa PNG y WAV no lo necesita.
- Una indicación que nombra `a.jpg` convierte el JPEG, aunque haya un `a.png` al lado.
- Una indicación puede nombrar un archivo de recurso que **todavía no existe**. Si hay un `.wav`
  (o `.png`) con el mismo nombre, la compilación usa ese hasta que llegue el archivo: con
  `--#sound theme "assets/theme.m4a"` y solo `assets/theme.wav` en disco, `Make.sh` comprueba si
  existe el `.m4a` en cada compilación, y el `Makefile` generado también. No hay que regenerar nada
  cuando sueltas el `.m4a` en su sitio (desde v32lua `20261214-dev`).
- En una compilación de BIOS (`-b`), los sonidos que convierte reciben `--bios`, que impone el
  límite de sonido de la BIOS.

Con una carpeta `assets/` que contiene `ship.png`, `ship.jpg`, un segundo `ship.png` en
`assets/extra/`, `beep.wav` y `music.mp3`, estas indicaciones

```lua
--#title "Media demo"
--#texture ship  "assets/ship.png"
--#texture photo "assets/ship.jpg"
--#texture extra "assets/extra/ship.png"
--#sound   beep  "assets/beep.wav"
--#sound   music "assets/music.mp3"
function main()
    system.wait()
end
```

hacen que `v32lua -o obj/media.asm media.lua` avise

```text
---- warning: texture 'ship' and 'photo' would both be 'ship.vtex' in the XML: 'photo' is written as 'ship_2.vtex' ----
```

y escriba estas líneas de conversión en `Make.sh`:

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$TEXCONV" assets/extra/ship.png -o obj/extra/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

Cuando hace falta MEDIAtoVIRCON y no está, el script se detiene antes de compilar nada:
`ERROR: MEDIAtoVIRCON is needed to convert media other than PNG
and WAV, but was not found in PATH`.

## El Makefile generado

`--build-scripts=sh,bat,make` (o solo `--build-scripts=make`) escribe un `Makefile` con los mismos
pasos que `Make.sh`, como reglas de make, para que make recompile solo lo que ha cambiado. (v32as,
v32cc y v32c++ escriben el mismo tipo de Makefile.) [examples/hello-make](examples/hello-make/) ya
contiene un `Makefile` escrito a mano ([más abajo](#escribir-tu-propio-makefile)), que v32lua no
sustituirá, así que para probar esto apártalo en una copia de la carpeta:

```sh
v32lua -o obj/game.asm src/game.lua --build-scripts=sh,bat,make
```

```make
# Generated by v32lua 20270101-release for src/game.lua.
# Edit freely: v32lua leaves a Makefile it did not write alone, and
# --no-build-scripts stops it writing these.

V32LUA ?= v32lua
ASSEMBLER ?= assemble
PACKROM ?= packrom
# stop with a message when a program is missing
need = @command -v $(1) >/dev/null 2>&1 || { echo "ERROR: $(1) is needed to build, but was not found in PATH"; exit 1; }

# the converters: .png and .wav files are converted by png2vircon and wav2vircon, or by MEDIAtoVIRCON when the
# stock converter is not found (FORCE_MEDIACONV=1: always); every other format needs MEDIAtoVIRCON
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
MEDIACONV ?= MEDIAtoVIRCON
have = $(shell command -v $(1) >/dev/null 2>&1 && echo 1)
pick_converter = $(if $(FORCE_MEDIACONV),$(MEDIACONV),$(if $(call have,$(1)),$(1),$(if $(call have,$(MEDIACONV)),$(MEDIACONV),$(1))))
TEXCONV = $(call pick_converter,$(PNG2VIRCON))
SNDCONV = $(call pick_converter,$(WAV2VIRCON))

# the optimizer is optional: without v32opt in the PATH (or with NO_OPT set) only the regular cartridge is built;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT ?= v32opt
V32OPT_FLAGS ?= -O3
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo 1)
endif
ifneq ($(HAVE_OPT),1)
$(info note: v32opt not used -- skipping the optimized (Opt) build)
endif

.DELETE_ON_ERROR:
.PHONY: all clean

all: bin/game.v32
ifeq ($(HAVE_OPT),1)
all: bin/gameOpt.v32
else
all: drop-stale-opt
.PHONY: drop-stale-opt
drop-stale-opt:
	@rm -f bin/gameOpt.v32
endif

clean:
	rm -f obj/game.asm obj/game.vbin obj/game.xml bin/game.v32 obj/game.d obj/gameOpt.asm obj/gameOpt.vbin obj/gameOpt.xml bin/gameOpt.v32 obj/game.d.made obj/ship.vtex obj/beep.vsnd

obj/game.xml obj/gameOpt.xml: obj/game.asm

obj/game.asm: src/game.lua
	$(call need,$(V32LUA))
	@mkdir -p obj bin
	$(V32LUA) --no-build-scripts -MD -MF obj/game.d -o obj/game.asm src/game.lua
	@touch obj/game.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/game.d.made && ! test obj/game.asm -nt obj/game.d.made && echo current),current)
obj/game.asm: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

obj/game.vbin: obj/game.asm
	$(call need,$(ASSEMBLER))
	$(ASSEMBLER) obj/game.asm -o obj/game.vbin

obj/ship.vtex: src/assets/ship.png
	$(call need,$(TEXCONV))
	@mkdir -p obj
	$(TEXCONV) src/assets/ship.png -o obj/ship.vtex

obj/beep.vsnd: src/sounds/beep.wav
	$(call need,$(SNDCONV))
	@mkdir -p obj
	$(SNDCONV) src/sounds/beep.wav -o obj/beep.vsnd

bin/game.v32: obj/game.vbin obj/game.xml obj/ship.vtex obj/beep.vsnd
	$(call need,$(PACKROM))
	@mkdir -p bin
	$(PACKROM) obj/game.xml -o bin/game.v32

# the optimized cartridge: a step that fails is a warning, as in Make.sh, and make goes on
bin/gameOpt.v32: obj/game.asm obj/gameOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p obj bin
	@rm -f bin/gameOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32OPT) -L lua $(V32OPT_FLAGS) -o obj/gameOpt.asm obj/game.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run $(ASSEMBLER) obj/gameOpt.asm -o obj/gameOpt.vbin; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/gameOpt.xml -o bin/gameOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/gameOpt.v32; \
	fi

# the files the source includes
-include obj/game.d
```

`bin/game.v32` necesita el programa, el XML y los recursos convertidos, y cada uno tiene su propia
regla, así que tocar `ship.png` convierte la textura y vuelve a empaquetar sin compilar. La regla
de compilación lista el archivo fuente; los archivos de `--#include` y `--#tilemap` vienen de
`-include obj/game.d`, el archivo de dependencias que escribe `-MD -MF obj/game.d`. El cartucho
optimizado es una sola receta cuyos pasos se ejecutan en un solo shell: un fallo ahí muestra el
aviso que mostraría `Make.sh`, y `make` sigue terminando bien con el cartucho normal. Sin el
gemelo, `all` ejecuta además `drop-stale-opt`, que borra un `bin/gameOpt.v32` antiguo.
`make clean` elimina los archivos que construye el Makefile y nada más.

Después de `make clean`:

```text
$ make
v32lua --no-build-scripts -MD -MF obj/game.d -o obj/game.asm src/game.lua
assemble obj/game.asm -o obj/game.vbin
png2vircon src/assets/ship.png -o obj/ship.vtex
wav2vircon src/sounds/beep.wav -o obj/beep.vsnd
packrom obj/game.xml -o bin/game.v32
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble obj/gameOpt.asm -o obj/gameOpt.vbin
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

`make NO_OPT=1` construye solo el cartucho normal. `make V32OPT_FLAGS=-Os` elige otro nivel; make
no se da cuenta de que solo han cambiado las opciones, así que haz antes `make clean`.

## Escribir tu propio Makefile

Los scripts generados lo recompilan todo cada vez. Un Makefile compila solo lo que ha cambiado, lo
que importa cuando conviertes muchas imágenes grandes, y
[v32lua puede escribir uno](#el-makefile-generado). Escribir el tuyo te permite añadir tus
propios pasos (copiar archivos, ejecutar pruebas, arrancar el emulador). Las demos del propio
v32lua tienen Makefiles de este estilo
(`demos/*/Makefile` en el
[repositorio](https://github.com/wedge1020/v32lua/tree/main/demos));
[examples/hello-make/Makefile](examples/hello-make/Makefile) es uno completo para la estructura
`src/`, `obj/`, `bin/`. Su núcleo es:

```make
GAME     := game
TEXTURES := obj/ship.vtex
SOUNDS   := obj/beep.vsnd
SOURCES  := $(wildcard src/*.lua)

all: bin/$(GAME).v32

obj bin:
	mkdir -p $@

obj/$(GAME).asm: $(SOURCES) | obj
	v32lua --no-build-scripts -o $@ src/$(GAME).lua

obj/%.vbin: obj/%.asm
	assemble $< -o $@

obj/%.vtex: src/assets/%.png | obj
	png2vircon $< -o $@

obj/%.vsnd: src/sounds/%.wav | obj
	wav2vircon $< -o $@

bin/$(GAME).v32: obj/$(GAME).vbin $(TEXTURES) $(SOUNDS) | bin
	packrom obj/$(GAME).xml -o $@
```

(Las recetas de un Makefile empiezan con un tabulador.) Lo que dicen las reglas, y por qué:

- **La regla de compilación depende de cada archivo `.lua`.** `$(wildcard
  src/*.lua)` incluye los archivos que pasas a `--#include`. Si tus inclusiones viven en otras
  carpetas, añádelas, o cualquier cambio en ellas pasará desapercibido.
- **`--no-build-scripts` en la compilación.** El Makefile es la compilación; sin este interruptor
  una compilación dejaría un `Make.sh` en tu árbol.
- **El XML es un subproducto de la compilación.** Una compilación escribe `obj/game.asm`,
  `obj/game.xml` y `obj/gameOpt.xml`. En lugar de declarar los tres como objetivos (lo que rompe
  las compilaciones en paralelo), el cartucho depende del `.vbin`, que depende del `.asm`:
  cualquier cambio en el código fuente reconstruye el `.asm`, y por tanto todo lo que viene
  después.
- **Las listas de texturas y sonidos las mantienes tú.** El Makefile repite los nombres que
  implican las indicaciones `--#texture` y `--#sound` (`ship.vtex` a partir de
  `assets/ship.png`). Si añades una indicación, añade aquí un nombre. El `Make.sh` generado los
  deduce por sí mismo; a un Makefile hay que decírselo. Si olvidas uno, `packrom` se quejará de
  que falta un archivo.
- **Los archivos convertidos acaban junto al XML.** La regla `obj/%.vtex` escribe en `obj/`
  porque ahí es donde `obj/game.xml` busca `ship.vtex`
  ([nombres sin ruta](#dónde-se-esperan-los-archivos-nombres-sin-ruta)).
  Con `--xml-preserve-paths` los objetivos de conversión serían `src/assets/ship.vtex`, y el XML
  estaría en cambio en la raíz del proyecto.
- **Los prerrequisitos de solo orden** (`| obj`) garantizan que la carpeta exista sin que cada
  archivo dependa de su marca de tiempo.
- **La compilación optimizada es opcional.** El objetivo `opt` del ejemplo ejecuta
  `v32opt -L lua -O3`, ensambla el resultado y empaqueta `gameOpt.xml`; solo se ejecuta cuando
  `v32opt` está instalado, y un fallo en él no hace fallar la compilación principal. Lee las
  mismas variables que `Make.sh`: `make NO_OPT=1` lo omite, `make V32OPT_FLAGS=-Os` cambia el
  nivel.

> [!NOTE]
> En Windows, ejecuta el Makefile desde el shell de MSYS2 (o usa `Make.bat`).
> Las recetas solo usan herramientas POSIX (`mkdir -p`, `rm -f`).

Para usar `v32as` en lugar de `assemble`, sustituye la herramienta:
`make ASSEMBLE=v32as` con este Makefile, `make ASSEMBLER=v32as` con el que genera v32lua.
(`v32as FILE.asm -o FILE.vbin` hace lo mismo que `assemble`.)

## Precedencia: opciones, indicaciones y valores por defecto

Para cada ajuste que tiene una forma de línea de órdenes y una forma de indicación, el orden es:

1. **la opción de línea de órdenes** (`--title`, `--api`, ...), después
2. **la indicación `--#` en el código fuente**, después
3. **los propios metadatos del cartucho**, cuando procede (el título de un cartucho `.p8` o
   `.tic`), y después
4. **el valor por defecto interno del compilador**, que vive en `inc/config.h` y se puede cambiar
   al compilar v32lua.

Dos consecuencias. Un cartucho de PICO-8 se compila sin cambios con
`v32lua celeste.p8 --title "celeste" --rate 11025`: la línea de órdenes anula lo que dice el
cartucho. Y un Makefile o un script de compilación puede fijar un ajuste para una compilación
(`--gc arena`) sin tocar el código fuente.

Para el título del cartucho el orden es `--title`, `--#title`, el propio título del cartucho
(TIC-80 o PICO-8) y por último el nombre del archivo (con el prefijo `[PICO8]` o `[TIC80]` para
esas API).

Valores por defecto que puedes encontrar en `config.h`: frecuencia de muestreo 22050 para el
sonido sintetizado, teclado en el puerto de mando 2, ratón en el puerto 3, scripts de compilación
activados. `V32LUA_DEFAULT_BUILD_SCRIPTS` permite ahí que una compilación personalizada del
compilador desactive los scripts por defecto.

## Diagnóstico: -v, -w, -g y compañía

**`-v`** narra la compilación, y es la forma más rápida de ver qué ha entendido el compilador:

```text
$ v32lua -v hello_sprite.lua
stage 1: running lexer
stage 2: running preprocessor
stage 3: running parser
cart title: "Hello Sprite"
optimized cart title: "Hello Sprite [optimized]"
stage 4: running analyzer
stage 5: running emitter
saving output file
saving cart config file hello_sprite.xml
saving cart config file hello_spriteOpt.xml
saving build script Make.sh
saving build script Make.bat
compilation successful
```

La etapa 2 expande `--#include`; la etapa 3 construye el árbol sintáctico, leyendo las
indicaciones según las encuentra; la etapa 4 resuelve los nombres y registra las funciones; la
etapa 5 escribe el ensamblador. Las líneas del título muestran el resultado de las reglas del
título; "saving build script" te dice si se escribió un script (un script que es tuyo se omite,
con un aviso).

**`-w`** oculta los avisos. Úsalo con moderación: avisos como
"`main(): no WAIT or ioports.gpu.sync() found in main() or in the
functions it calls`" suelen tener razón. La comprobación sigue las llamadas a tus propias
funciones, así que un `system.wait()` en una función auxiliar a la que llama `main()`
(directamente o a través de otras auxiliares) cuenta. Cuando `main()` o una de esas funciones
también llama a través de una variable, un campo de tabla o una clausura, que la comprobación no
puede seguir, el mismo aviso añade que es solo una nota:

```text
[Semantic Warning]: main(): no WAIT or ioports.gpu.sync() found in main() or in the functions it calls directly; it also calls functions through variables, tables or closures, which this check does not follow, so this is only a note (make sure system.wait() runs every frame)
```

**`-g`** escribe `FILE.debug` (con la forma `game.asm.debug`, un CSV de
`asmfile,asmline,luafile,lualine,function`) y marcadores `;@src FILE:LINE` en el ensamblador.
Pásaselo al ensamblador para obtener el mapa de direcciones:
`v32as -g --map game.asm.debug game.asm` (o deja que lo haga el script generado: añade
`-g program` a `assemble`). Entonces `v32sim` muestra las líneas del código Lua mientras avanzas
paso a paso. Consulta el capítulo [16](16-advanced-features.es.md) y el
[DEBUGGING.md](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md) del proyecto.

**Las líneas `;@`** del ensamblador son comentarios para herramientas: `v32opt` lee datos como
«esta función nunca toma la dirección de un marco» o «el límite de este bucle no cambia»; los
depuradores leen ubicaciones del código fuente. Son comentarios normales, así que el cartucho
ensamblado es idéntico con ellos o sin ellos (`--no-hints` omite los datos para el optimizador).
El formato está en
[HINTS.md](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md).

**Los errores** muestran un fragmento resaltado de la línea culpable. Los errores dentro de un
archivo incluido nombran ese archivo y su propio número de línea.

## Errores comunes

| Síntoma | Causa |
|---|---|
| `--#texture: cannot read the hint ...` | La indicación está mal formada: su ruta necesita **comillas dobles**, y la forma es `--#texture NAME "path"` |
| `unknown hint '--#foo' ignored` (un aviso) | Un nombre de indicación mal escrito, o un comentario que empieza por `--#`; escribe `-- #` para un comentario normal |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` | `-o` crea las carpetas que faltan, así que esto significa que no pudo: un *archivo* con el nombre de la carpeta, falta de permisos, o una unidad que no existe. El motivo va después de los dos puntos |
| `Could not open output file 'obj/game.asm' for writing` | La carpeta existe pero el archivo no se puede escribir (permisos, o un archivo de solo lectura) |
| `packrom` no encuentra `ship.vtex` | El archivo convertido no está junto al XML. Conviértelo a la carpeta del XML, o cambia de estructura/`--xml-preserve-paths` de forma coherente |
| Aparece la imagen equivocada | Los números de textura siguen el orden de las indicaciones; una indicación añadida arriba renumera el resto. Usa los nombres, nunca números literales |
| Desapareció un cambio en `Make.sh` | Compilaste a mano, lo que reescribió el script generado. Quita la marca `Generated by v32lua` para conservarlo ([Hacerte cargo](#hacerte-cargo-del-script-de-compilación)) |
| `Make.sh exists and was not generated by v32lua; leaving it alone` | Un aviso inofensivo para un script que es tuyo. Pasa `--no-build-scripts` en tus propias compilaciones |
| `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, ...` | Una indicación nombra otro formato: [instala MEDIAtoVIRCON](02-installing.es.md#paso-3-herramientas-opcionales) o fija `MEDIACONV` |
| Los sonidos fallan en `wav2vircon` | Los WAV de origen deben ser de 44100 Hz, 16 bits, estéreo |
| La textura tiene el tamaño equivocado o falla | Las texturas miden como mucho 1024 x 1024 píxeles |

---

← [3. Hola, mundo](03-hello-world.es.md) · [Índice](README.es.md) · [5. Lua en Vircon32](05-lua-on-vircon32.es.md) →

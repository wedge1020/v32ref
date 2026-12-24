[English](04-the-build-pipeline.md) | **Español** | [Français](04-the-build-pipeline.fr.md)

# 4. El proceso de compilación

El capítulo 3 construyó cartuchos con una receta que escribías tú. Este capítulo abre la receta: las **directivas de cartucho** (`#title`, `#titleopt`, `#version`, `#texture`, `#sound`) que sustituyen al papeleo, la definición del cartucho (XML) que producen, los **scripts de compilación generados** `Make.sh` y `Make.bat` paso a paso (y el `Makefile` generado), la compilación optimizada, **la elección del compilador de C** (el `compile` oficial o el `v32cc` de la comunidad), las opciones del preprocesador `-I` y `-D`, las **estructuras de proyecto** (plana, o con `src/` y `obj/`, con varios archivos fuente), escribir **tu propio Makefile**, y la salida portable `--target=standard`.

Necesitas el capítulo [3](03-hello-world.es.md). El ejemplo de este capítulo es [examples/ch04-build/](examples/ch04-build/): el sprite de una nave sacado de un PNG que mueves con la cruceta y que pita con A, en tres archivos fuente, con una textura y un sonido, para que cada parte del proceso tenga algo que hacer. Compílalo como enseñó el capítulo 3:

```sh
cd examples/ch04-build
python3 make_assets.py            # solo si falta assets/: escribe assets/ship.png y assets/beep.wav
v32c++ -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

## Contenido

- [Las piezas, otra vez](#las-piezas-otra-vez)
- [Las directivas de cartucho](#las-directivas-de-cartucho)
  - [La definición del cartucho (XML)](#la-definición-del-cartucho-xml)
  - [Las reglas de rutas](#las-reglas-de-rutas)
- [Scripts de compilación generados](#scripts-de-compilación-generados)
  - [Make.sh, paso a paso](#makesh-paso-a-paso)
  - [Make.bat](#makebat)
  - [La compilación optimizada](#la-compilación-optimizada)
  - [Reglas de regeneración](#reglas-de-regeneración)
- [Otros formatos multimedia: MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon)
- [El Makefile generado](#el-makefile-generado)
- [Elegir el compilador de C](#elegir-el-compilador-de-c)
- [Opciones del preprocesador: -I, -D y -U](#opciones-del-preprocesador--i--d-y--u)
- [Estructuras de proyecto](#estructuras-de-proyecto)
  - [Varios archivos fuente](#varios-archivos-fuente)
- [Escribir tu propio Makefile](#escribir-tu-propio-makefile)
- [C portable: --target=standard](#c-portable---targetstandard)
- [Errores comunes](#errores-comunes)

## Las piezas, otra vez

Intervienen siete programas. Solo el primero es v32cxx; el resto son las herramientas del [capítulo 1](01-introduction.es.md#las-piezas):

| Paso | Programa | Lee | Escribe |
|---|---|---|---|
| 1 | `v32c++` | tus archivos `.cpp` / `.c` / `.hpp` | `obj/NAME.c`, `obj/NAME.xml`, `obj/NAMEOpt.xml`, `Make.sh`, `Make.bat` |
| 2 | `compile` (o `v32cc`) | `obj/NAME.c` | `obj/NAME.asm` |
| 3 | `v32opt` (opcional) | `obj/NAME.asm` | `obj/NAMEOpt.asm` |
| 4 | `assemble` (o `v32as`) | `.asm` | `obj/NAME.vbin`, `obj/NAMEOpt.vbin` |
| 5 | `png2vircon` | cada PNG de `#texture` | `obj/X.vtex` |
| 6 | `wav2vircon` | cada WAV de `#sound` | `obj/X.vsnd` |
| 5, 6 | `MEDIAtoVIRCON` (opcional) | [otros formatos de imagen y sonido](#otros-formatos-multimedia-mediatovircon) | lo mismo |
| 7 | `packrom` | el XML y los archivos que nombra | `bin/NAME.v32`, `bin/NAMEOpt.v32` |

`v32c++` escribe el XML en el paso 1 para que el paso 7 no necesite ningún archivo escrito a mano.

## Las directivas de cartucho

Las directivas son líneas de tu código fuente que empiezan por `#` pero no son C: `v32c++` las quita, anota lo que dicen y escribe a partir de ello la definición del cartucho y el script de compilación. Conociste `#title` en el capítulo 3. Este es el principio del `main.cpp` del ejemplo:

```cpp
// main.cpp: el ejemplo del capítulo 4. El sprite de una nave que mueves con la cruceta;
// A reproduce un pitido. Las directivas de cartucho son las cinco líneas de abajo; los
// nombres que definen (ShipTexture, BeepSound) funcionan en todos los archivos del programa.
#title    "Build demo"
#titleopt "Build demo (optimized)"
#version  1.0
#texture  ShipTexture "../assets/ship.png"
#sound    BeepSound   "../assets/beep.wav"

```

| Directiva | Significado | Por defecto |
|---|---|---|
| `#title "Text"` | el título del cartucho (`<rom title>`) | `Vircon32 Program` |
| `#titleopt "Text"` | el título del cartucho *optimizado* | el título con ` [optimized]` añadido |
| `#version 1.0` | la versión del cartucho (`<rom version>`) | `1.0` |
| `#texture Name "path.png"` | añade una textura | ninguna |
| `#sound Name "path.wav"` | añade un sonido | ninguno |

- **Los nombres son números.** Cada nombre de `#texture` y `#sound` se convierte en un `#define` de su **id**: 0, 1, 2... en el orden en que aparecen las directivas, contando por separado texturas y sonidos. Por eso el programa dice `select_texture( ShipTexture )` y `play_sound( BeepSound )`: el cartucho no tiene nombres, solo números, y la compilación mantiene sincronizados tus constantes y el orden del XML. (En el C generado encontrarás `#define ShipTexture 0`.)
- **Un nombre solo puede usarse una vez.** Dos directivas con el mismo nombre, aunque sean una textura y un sonido, son un error que nombra las dos líneas: `the cart hint name 'Beep' is already used: #sound here, and #sound at dup.cpp:1 (...)`.
- **La posición no importa.** Los defines se suben al principio del C, así que una cabecera incluida *antes* de la directiva también puede usar el nombre. Por costumbre, pon las directivas al principio.
- **Las texturas y los sonidos los convierte el script de compilación**, no `v32c++`: `png2vircon` para cada textura PNG (de hasta 1024 x 1024 píxeles) y `wav2vircon` para cada sonido WAV (16 bits, 44100 Hz mono o estéreo); los [otros formatos](#otros-formatos-multimedia-mediatovircon) van a MEDIAtoVIRCON. El script de Python `make_assets.py` del ejemplo crea los dos archivos sin nada más que la biblioteca estándar de Python: una convención de todos los ejemplos de esta serie.

### La definición del cartucho (XML)

`obj/main.xml` es lo que lee `packrom`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
<binary path="main.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ShipTexture -->
</textures>
<sounds>
    <sound path="beep.vsnd" /> <!-- BeepSound -->
</sounds>
</rom-definition>
```

Los comentarios nombran la directiva de la que salió cada línea. `obj/mainOpt.xml` es el mismo archivo para el gemelo optimizado: su título es `Build demo (optimized)` (de `#titleopt`) y su binario es `mainOpt.vbin`. Sin `#titleopt`, el título sería `Build demo [optimized]`; las opciones `--title-opt=TEXT` (que tiene prioridad sobre la directiva) y `--no-diff-opt-title` (el mismo título para los dos) lo cambian.

### Las reglas de rutas

`packrom` lee cada ruta del XML **de forma relativa al propio XML**, así que por defecto `v32c++` escribe nombres de archivo sin ruta y espera que los archivos `.vbin`, `.vtex` y `.vsnd` estén junto al XML. Lo predeterminado es, por tanto, que todos vivan en `obj/` (la carpeta de `-o`), que es donde los escribe `Make.sh`. Dos reglas cubren el resto:

- **Una ruta de `#texture` o `#sound` es relativa al archivo fuente que la nombra**, igual que un `#include "x.hpp"`. En el ejemplo el fuente es `src/main.cpp` y el PNG está en `ch04-build/assets/`, así que la directiva dice `"../assets/ship.png"`. v32c++ reescribe la ruta para el script de compilación, que se ejecuta en la carpeta del proyecto: la línea del script es `"$TEXCONV" assets/ship.png -o obj/ship.vtex`. (Un fuente en la carpeta de `Make.sh`, como los programas del capítulo 3, no necesita `../`: las dos carpetas son la misma.) Una ruta que no lleva a ningún archivo falla en el paso de conversión: `png2vircon: error: cannot open input file "src/assets/ship.png"` (la ruta tal como la ve el script).
- **Dos recursos que acabarían en el mismo archivo** (`textures/ship.png` y `textures/extra/ship.png`) no pueden ser ambos `ship.vtex` en una misma carpeta: el primero se queda con ese nombre, y el siguiente conserva solo los directorios necesarios para diferenciarse (`extra/ship.vtex`, en `obj/extra/`, que crea el script). Cuando los directorios no bastan para distinguirlos (`ship.png` y `ship.jpg` uno al lado del otro), el segundo recibe `_2` (`ship_2.vtex`), con un aviso `[-Wcart-name]`.

`--xml-preserve-paths` mantiene en cambio cada ruta tal como está escrita en el XML (`textures/ship.vtex`) y escribe el XML en la carpeta del fuente (o en su carpeta padre, como con los scripts); úsalo si guardas los recursos convertidos junto a los fuentes. Todo en esta serie usa lo predeterminado.

## Scripts de compilación generados

Siempre que `v32c++` escribe el XML, también escribe `Make.sh` (bash, para Linux y macOS) y `Make.bat` (Windows), a partir de la misma información: tu fuente, tus directivas y las opciones que diste. Son scripts de verdad que puedes leer, ejecutar y adoptar como tuyos. Estas opciones cambian lo que se escribe:

| Opción | Significado |
|---|---|
| `--build-scripts[=sh,bat,make]` | cuáles escribir; por defecto `sh,bat`, y `make` añade [un `Makefile`](#el-makefile-generado) |
| `--no-build-scripts` | no escribir ninguno |
| `--build-script-dir=DIR` | escribirlos en `DIR` |
| `-MD`, `-MF FILE` | escribir un archivo de dependencias para make (los fuentes y las cabeceras), por defecto la salida con `.d` |
| `--title-opt=TEXT`, `--no-diff-opt-title` | el título de [el cartucho optimizado](#la-definición-del-cartucho-xml) |

### Make.sh, paso a paso

Este es el `Make.sh` que escribió `v32c++ -o obj/main.c src/main.cpp src/ship.cpp` para el ejemplo, completo:

<details><summary>Make.sh (103 líneas)</summary>

```sh
#!/bin/bash
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written script)
# rather than this file: it is rewritten on every v32c++ run.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

abort_build()
{
    echo
    echo BUILD FAILED
    exit 1
}

# the tools this build needs
need_tool()
{
    command -v "$1" >/dev/null 2>&1 || { echo "ERROR: $1 is needed to build, but was not found in PATH"; abort_build; }
}

V32CXX="${V32CXX:-v32c++}"
need_tool "$V32CXX"
need_tool compile
need_tool assemble
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

# the converters (each variable names another program): .png and .wav files are converted by png2vircon and
# wav2vircon, or by MEDIAtoVIRCON when the stock converter is not found (FORCE_MEDIACONV=1: always);
# every other format needs MEDIAtoVIRCON
PNG2VIRCON="${PNG2VIRCON:-png2vircon}"
WAV2VIRCON="${WAV2VIRCON:-wav2vircon}"
MEDIACONV="${MEDIACONV:-MEDIAtoVIRCON}"
pick_converter()
{
    if [ -z "$FORCE_MEDIACONV" ] && command -v "$1" >/dev/null 2>&1; then
        echo "$1"
    elif [ -n "$FORCE_MEDIACONV" ] || command -v "$MEDIACONV" >/dev/null 2>&1; then
        echo "$MEDIACONV"
    else
        echo "$1"
    fi
}
TEXCONV="$(pick_converter "$PNG2VIRCON")"
need_tool "$TEXCONV"
SNDCONV="$(pick_converter "$WAV2VIRCON")"
need_tool "$SNDCONV"

# the optimizer is optional: without it (or with NO_OPT set) only the regular build is made;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT="${V32OPT:-v32opt}"
V32OPT_FLAGS="${V32OPT_FLAGS:--O3}"
HAVE_OPT=0
if [ -z "$NO_OPT" ] && command -v "$V32OPT" >/dev/null 2>&1; then
    HAVE_OPT=1
else
    echo "note: v32opt not used -- skipping the optimized (Opt) build"
fi

# create the output folders, since the development tools will not
mkdir -p bin
mkdir -p obj
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/mainOpt.v32

echo
echo Transpile to Vircon32 C
echo --------------------------
"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp || abort_build

echo
echo Compile the C code
echo --------------------------
compile obj/main.c -o obj/main.asm || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/main.asm -o obj/mainOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
assemble obj/main.asm -o obj/main.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    assemble obj/mainOpt.asm -o obj/mainOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

</details>

Qué hace cada parte:

- **Su propia carpeta.** El script empieza con un `cd` a la carpeta en la que está, así que puede ejecutarse desde cualquier sitio.
- **La comprobación de herramientas.** `need_tool` detiene la compilación pronto con `ERROR: compile is needed to build, but was not found in PATH`, y luego `BUILD FAILED`, si falta una herramienta. Comprueba `v32c++`, el compilador de C, el ensamblador, `packrom`, y un conversor solo cuando el programa tiene texturas o sonidos. `V32CXX`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` y `MEDIACONV` nombran otros programas. `TEXCONV` y `SNDCONV` son los `png2vircon` y `wav2vircon` oficiales cuando están instalados, con [MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon) como sustituto.
- **El interruptor del optimizador.** `v32opt` es opcional: cuando falta, o `NO_OPT` está definido (`NO_OPT=1 ./Make.sh`), el script muestra `note: v32opt not used -- skipping the optimized (Opt) build` y `HAVE_OPT` se queda en 0. `V32OPT` nombra otro optimizador y `V32OPT_FLAGS` sustituye sus opciones (`-O3` por defecto), como en los scripts de v32as, v32cc y v32lua; la [serie de v32opt](../v32opt/04-the-optimized-twin.es.md) trata de cómo elegirlas.
- **`mkdir -p bin` y `obj`.** Las herramientas oficiales nunca crean carpetas, así que lo hace el script. También borra `bin/mainOpt.v32`: un cartucho optimizado de una compilación anterior no está al día, y se vuelve a hacer más abajo o no se hace.
- **Transpilar.** `"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp`: el mismo comando que el tuyo (el primer archivo fuente pasa delante de las opciones, lo que no cambia nada), con `--no-build-scripts` añadido para que ejecutar el script no lo reescriba. Cada `-I`, `-D`, `-U`, `-g`, `--alloc` y demás opciones que diste se repiten aquí, y *todos* los archivos fuente que nombraste.
- **Compilar.** El `compile obj/main.c -o obj/main.asm` oficial. Los avisos del compilador (y no debería haber ninguno: mira los [errores comunes](#errores-comunes)) aparecen aquí.
- **Optimizar**, si `v32opt` está instalado: `v32opt -O3 obj/main.asm -o obj/mainOpt.asm` (con los valores por defecto de `V32OPT` y `V32OPT_FLAGS`).
- **Ensamblar** los dos: `assemble obj/main.asm -o obj/main.vbin`, y lo mismo para el archivo Opt.
- **Convertir**: `"$TEXCONV" assets/ship.png -o obj/ship.vtex`, `"$SNDCONV" assets/beep.wav -o obj/beep.vsnd`, una línea por directiva.
- **Empaquetar**: `"$PACKROM" obj/main.xml -o bin/main.v32`, y lo mismo para `obj/mainOpt.xml`.
- Cada paso termina con `|| abort_build`: el script se detiene en el primer fallo y muestra `BUILD FAILED`, con el mensaje de la herramienta que falló justo encima. Termina con `BUILD SUCCESSFUL`. Los pasos optimizados son la excepción: si uno de ellos falla, el script muestra un aviso (`warning: v32opt failed -- skipping the optimized (Opt) build`), pone `HAVE_OPT` a 0 y sigue compilando el cartucho normal.

Las rutas del script son todas relativas a su carpeta: `obj/...`, `bin/...`, `assets/...`.

### Make.bat

`Make.bat` es el gemelo para Windows: los mismos pasos en el mismo orden, comprobados con `where tool >nul 2>nul` en lugar de `command -v`, con `if errorlevel 1 goto :failed` después de cada uno. Empieza con la misma cabecera de "generado, se reescribe en cada ejecución". Lee las mismas variables (`set NAME=value` antes de ejecutarlo), muestra los mismos mensajes, borra igual un `bin\mainOpt.v32` antiguo, y trata un paso optimizado que falla como un aviso, no como un error. Se generó y se leyó para este capítulo, pero no se ejecutó en Windows.

### La compilación optimizada

Si `v32opt` está en tu `PATH`, el script compila un segundo cartucho, `bin/mainOpt.v32`, a partir del ensamblador optimizado. Los dos deberían comportarse igual (las capturas del ejemplo en el mismo fotograma con la misma entrada son idénticas byte a byte); el optimizado es más pequeño o más rápido:

| | normal | optimizado |
|---|---|---|
| `main.v32`, `compile` oficial | 33144 bytes | 32164 bytes |
| `main.v32`, `v32cc` | 32516 bytes | 32084 bytes |

(La mayor parte de cada cartucho es la textura, que el optimizador no puede tocar; los programas ocupan unos pocos KB.) La compilación optimizada es la que hay que distribuir una vez que haya pasado las mismas pruebas que la normal; guarda la normal para depurar, porque el optimizador reescribe el código por el que avanzarías paso a paso. El [capítulo 18](18-advanced-features.es.md#rendimiento) vuelve sobre el rendimiento.

### Reglas de regeneración

- **`v32c++` reescribe los scripts que generó en cada ejecución que los escribe**, a partir de la línea de comandos actual. La última ejecución decide qué compila el script. En una carpeta con varios programas (como `examples/hello/`), el script compila el último programa que transpilaste: un programa por carpeta evita sorpresas.
- **Nunca sobrescribe un script (ni un `Makefile`) que no escribió él.** Un `Make.sh` sin la cabecera "Generated by v32c++" se deja tal cual: `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone (--no-build-scripts silences this) ---- [-Wbuild-script]`. Así es como lo adoptas: borra la cabecera (o el archivo) y quédate con el tuyo.
- **`--no-build-scripts`** escribe el XML pero ningún script, y **`-x` (`--no-xml`)** no escribe ninguna de las dos cosas.
- **Dónde van.** Junto al archivo fuente, o en su carpeta **padre** cuando el fuente está en una carpeta `src/` y esa carpeta padre tiene (o, por `-o`, recibe) un `obj/`. Cada ruta interna es relativa a esa carpeta, y los scripts se cambian a ella antes de empezar: [estructuras de proyecto](#estructuras-de-proyecto).

## Otros formatos multimedia: MEDIAtoVIRCON

Los conversores oficiales leen PNG y WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) es un conversor de la comunidad que convierte otras imágenes (JPEG, GIF, BMP, TGA, WebP, ...) en `.vtex` y otros sonidos (MP3, Ogg, FLAC, ...) en `.vsnd`, usando FFmpeg ([cómo instalarlo](02-installing.es.md#paso-4-herramientas-opcionales)). Una directiva puede nombrar un archivo así, y los scripts y el Makefile generados hacen el resto:

- Los archivos `.png` y `.wav` van a `png2vircon` y `wav2vircon`, como antes. MEDIAtoVIRCON los sustituye cuando no se encuentra el conversor oficial, o siempre con `FORCE_MEDIACONV=1`.
- Cualquier otro formato va a MEDIAtoVIRCON (`MEDIACONV` nombra el programa). Un proyecto que solo usa PNG y WAV no lo necesita.
- En una compilación de BIOS (`-b`), los sonidos que convierte reciben `--bios`, que impone el límite de sonido de la BIOS.

Con un `ship.jpg`, un segundo `ship.png` en `assets/extra/` y un `music.mp3` añadidos a los recursos del ejemplo, estas directivas en un `media.cpp`

```cpp
#title   "Media demo"
#texture Ship  "assets/ship.png"
#texture Photo "assets/ship.jpg"
#texture Extra "assets/extra/ship.png"
#sound   Beep  "assets/beep.wav"
#sound   Music "assets/music.mp3"
int main( void )
{
    return 0;
}
```

hacen que `v32c++ -o obj/media.c media.cpp` muestre

```text
---- warning: texture 'Ship' and 'Photo' would both be 'ship.vtex' in the XML: 'Photo' is written as 'ship_2.vtex' ---- [-Wcart-name]
```

y escriba estas líneas de conversión en `Make.sh`:

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$TEXCONV" assets/extra/ship.png -o obj/extra/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

Cuando hace falta MEDIAtoVIRCON y no está, el script se detiene antes de compilar nada: `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. (Las versiones de v32c++ anteriores a `20261205-dev` le pasaban un `.jpg` a `png2vircon`, que no puede leerlo.)

## El Makefile generado

`--build-scripts=sh,bat,make` (o simplemente `--build-scripts=make`) escribe un `Makefile` con los mismos pasos que `Make.sh`, como reglas de make, de modo que make solo recompila lo que cambió. (v32as, v32cc y v32lua escriben el mismo tipo de Makefile.) La carpeta del ejemplo ya contiene un `Makefile` escrito a mano ([más abajo](#escribir-tu-propio-makefile)), que `v32c++` no sustituirá, así que para probarlo apártalo en una copia de la carpeta:

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp --build-scripts=sh,bat,make
```

<details><summary>Makefile</summary>

```make
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written Makefile)
# rather than this file: it is rewritten on every v32c++ run that writes the build scripts.

V32CXX ?= v32c++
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

all: bin/main.v32
ifeq ($(HAVE_OPT),1)
all: bin/mainOpt.v32
else
all: drop-stale-opt
.PHONY: drop-stale-opt
drop-stale-opt:
	@rm -f bin/mainOpt.v32
endif

clean:
	rm -f obj/main.c obj/main.asm obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.c

obj/main.c: src/main.cpp src/ship.cpp
	$(call need,$(V32CXX))
	@mkdir -p bin obj
	$(V32CXX) src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.c -nt obj/main.d.made && echo current),current)
obj/main.c: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

obj/main.asm: obj/main.c
	$(call need,compile)
	compile obj/main.c -o obj/main.asm

obj/main.vbin: obj/main.asm
	$(call need,assemble)
	assemble obj/main.asm -o obj/main.vbin

obj/ship.vtex: assets/ship.png
	$(call need,$(TEXCONV))
	@mkdir -p obj
	$(TEXCONV) assets/ship.png -o obj/ship.vtex

obj/beep.vsnd: assets/beep.wav
	$(call need,$(SNDCONV))
	@mkdir -p obj
	$(SNDCONV) assets/beep.wav -o obj/beep.vsnd

bin/main.v32: obj/main.vbin obj/main.xml obj/ship.vtex obj/beep.vsnd
	$(call need,$(PACKROM))
	@mkdir -p bin
	$(PACKROM) obj/main.xml -o bin/main.v32

# the optimized cartridge: a step that fails is a warning, as in Make.sh, and make goes on
bin/mainOpt.v32: obj/main.asm obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32OPT) $(V32OPT_FLAGS) obj/main.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run assemble obj/mainOpt.asm -o obj/mainOpt.vbin; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

# the files the sources include
-include obj/main.d
```

</details>

`bin/main.v32` necesita el programa, el XML y los recursos convertidos, y cada uno tiene su propia regla, así que tocar `ship.png` convierte la textura y vuelve a empaquetar sin transpilar. La regla de transpilación enumera los archivos `.cpp`; las cabeceras vienen de `-include obj/main.d`, el archivo de dependencias que escribe `-MD -MF obj/main.d`. El cartucho optimizado es una sola receta cuyos pasos se ejecutan en una misma shell: un fallo ahí muestra el aviso que mostraría `Make.sh`, y `make` sigue terminando bien con el cartucho normal. Sin el gemelo, `all` también ejecuta `drop-stale-opt`, que borra un `bin/mainOpt.v32` antiguo. `make clean` elimina los archivos que construye el Makefile y nada más.

Después de `make clean`:

```text
$ make
v32c++ src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

`make NO_OPT=1` compila solo el cartucho normal. `make V32OPT_FLAGS=-Os` elige otro nivel; make no se da cuenta de que solo cambiaron las opciones, así que haz antes `make clean`.

## Elegir el compilador de C

Por defecto se usa el `compile` oficial, y la salida de `v32c++` se comprueba contra él. `--compiler=CMD` cambia a qué llama el script:

```sh
v32c++ --compiler=v32cc -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

| | oficial (por defecto) | `--compiler=v32cc` |
|---|---|---|
| paso del compilador de C | `compile obj/main.c -o obj/main.asm` | `v32cc -S --target-compat=v32cxx obj/main.c -o obj/main.asm` |
| paso del ensamblador | `assemble obj/main.asm -o obj/main.vbin` | `v32as -B -c obj/main.asm -o obj/main.vbin` |
| `main.v32` del ejemplo | 33144 bytes | 32516 bytes |

Un nombre que empieza por `v32cc` se ejecuta con `-S --target-compat=v32cxx` (y también con `-g` cuando transpilas con `-g`); `--compiler-style=stock|v32cc` fuerza el estilo para otro nombre. Lo mismo vale para `--assembler=CMD` y `--assembler-style=stock|v32as`: un nombre que empieza por `v32as` se maneja con `-B -c`. Las variables de entorno `V32CXX_COMPILER` y `V32CXX_ASSEMBLER` fijan tus valores por defecto. Para darle al compilador o al ensamblador una opción propia, añade `--compiler-opt=OPT` o `--assembler-opt=OPT` (una opción cada vez, repetible): `--compiler=v32cc --compiler-opt=-O1` pone `-O1` en la línea de compilación del script, lo que hace que v32cc escriba pistas para el optimizador ([capítulo 8 de v32opt](../v32opt/08-your-language.es.md#c-con-v32c)).

> [!NOTE]
> `--compiler=v32cc` **implica el ensamblador `v32as`**: `v32cc` escribe ensamblador que usa extensiones de `v32as` (etiquetas locales como `.return:`), que el `assemble` oficial rechaza, así que el script generado llama a `v32as -B -c` por ti (puedes ver `need_tool v32as` en él). Si nombras otro ensamblador con `--assembler=CMD` o `$V32CXX_ASSEMBLER`, la responsabilidad es tuya: la compilación se detiene entonces en el ensamblador con `lexer error: character '.' is not a valid identifier start`. (Las versiones antiguas de v32cxx también necesitaban `--assembler=v32as`.)

¿Por qué elegir `v32cc`? Es un compilador de C más completo y aquí produjo el cartucho más pequeño, y con `-g` toda la cadena puede llevar el archivo y la línea de C++ hasta el depurador (capítulo [17](17-debugging.es.md#depurar-con-v32sim)). ¿Por qué no? Las herramientas oficiales son la referencia: si un programa se porta mal, compílalo primero con la cadena oficial. El comportamiento del ejemplo fue idéntico en las dos compilaciones (el sprite quedó en el mismo sitio tras la misma entrada).

## Opciones del preprocesador: -I, -D y -U

`v32c++` tiene su propio preprocesador, que se ejecuta antes del análisis (el capítulo 2 te contó dónde se encuentran las cabeceras `<v32/...>`):

- **`-I dir`** añade una carpeta a la ruta de búsqueda de `#include`: `#include "x.hpp"` busca junto al archivo que lo incluye, luego en cada carpeta `-I` y luego en la carpeta actual; `#include <x>` solo en las carpetas `-I` y en las cabeceras instaladas.
- **`-D name[=value]`** define una macro como si `#define name value` empezara el archivo (el valor por defecto es 1); `-U name` anula una. Se aplican en el orden de la línea de comandos y son visibles para `#if` / `#ifdef`. El `ship.hpp` del ejemplo tiene `#ifndef SPEED / #define SPEED 4 / #endif`, así que:

  ```sh
  v32c++ -DSPEED=8 -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
  ```

  compila una nave el doble de rápida (con la derecha mantenida durante 21 fotogramas, el centro del sprite se movió a x = 488 = 320 + 21 x 8 en `v32sim`). El `-D` se repite en el `Make.sh` generado, y los `#define` de constantes con nombre pasan al C generado (`#define SPEED 8` está cerca del principio de `obj/main.c`).
- **Un `#include` de archivos `.hpp` o `.cpp` se inserta en el sitio**, de forma recursiva, con `#pragma once`; un include de `.h` **pasa tal cual** al compilador de C (y además se lee por sus macros cuando `v32c++` lo encuentra).
- `__V32CXX__`, `__FILE__` y `__LINE__` están predefinidas. Los errores nombran el archivo y la línea originales, incluso dentro de archivos incluidos.

## Estructuras de proyecto

**Plana.** La estructura más sencilla, la que usa `examples/hello/`: los fuentes en una carpeta, `obj/` y `bin/` a su lado, `Make.sh` y `Make.bat` junto a los fuentes:

```text
hello/
├── hello.c            the sources
├── Make.sh            generated, beside the source
├── obj/               generated C, assembly, .vbin, .xml
└── bin/               hello.v32, helloOpt.v32
```

**`src/` y `obj/`.** Un juego de verdad pide más orden: los fuentes en `src/`, los recursos en `assets/`, los subproductos en `obj/`, los cartuchos en `bin/`. Este es `ch04-build/`:

```text
ch04-build/
├── Makefile           your own build (below); optional
├── make_assets.py     writes assets/ with the Python standard library
├── assets/            ship.png, beep.wav
├── src/               main.cpp, ship.hpp, ship.cpp
├── portable/          a program for --target=standard (below)
├── Make.sh, Make.bat  generated, in the PARENT of src/
├── obj/               main.c, main.xml, mainOpt.xml, main.asm, main.vbin, ship.vtex, beep.vsnd ...
└── bin/               main.v32, mainOpt.v32
```

El script fue a `ch04-build/`, no a `src/`, porque el fuente está en una carpeta `src/` y la carpeta padre recibe un `obj/` a través de `-o obj/main.c`. Eso hace que todas sus rutas sean cortas y relativas a la raíz del proyecto (`obj/main.c`, `assets/ship.png`); las rutas de `#texture` en `src/main.cpp` se escriben relativas a `src/`, de ahí el `../`. Limpiar es `rm -rf bin obj Make.sh Make.bat`.

### Varios archivos fuente

Hay dos formas de dividir un programa, y las dos están en el ejemplo.

**Cabeceras con su código (`.hpp`).** `#include "ship.hpp"` inserta el archivo en el programa; una cabecera puede contener clases enteras, como hacen las cabeceras de C++ que envuelven el SDK. Es el estilo de "compilación unitaria" (*unity build*): al final hay una sola unidad de traducción, y una cabecera puede definir funciones.

**Varios archivos `.cpp`, nombrados en la línea de comandos.** `ship.hpp` solo *declara* `Ship`; `ship.cpp` define sus métodos; `main.cpp` incluye `ship.hpp` y lo usa. Pasa todos los archivos `.cpp` en una misma ejecución:

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp
```

`v32c++` los fusiona en un solo programa y un solo archivo de salida; un `#texture` en cualquier archivo cuenta. Todo el programa pasa por el compilador de C como un único archivo, así que aquí no hay compilación separada ni enlazador (para C también hay un mecanismo de bibliotecas: capítulo [18](18-advanced-features.es.md#bibliotecas); con `--target=v32cc` o `standard`, los archivos también se pueden transpilar de uno en uno con `-c` y enlazar, lo que requiere v32cxx 20261222-dev o posterior: [C_INPUT.es.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.es.md)). Una consecuencia que conviene saber: si olvidas un archivo, **`v32c++` no se da cuenta** (la comprobación de referencias no definidas es solo para entrada en C), y el error viene del compilador de C, un paso después:

```text
obj/m2.c:8:15: error: function 'twice__int' has been declared but not fully defined
compile: error: analyzer finished with errors
```

(Eso fue `twice` declarada en `util.hpp`, definida en `util.cpp`, y `v32c++ -o obj/m2.c main.cpp` ejecutado sin `util.cpp`.) La solución es nombrar cada `.cpp` en el comando, y en el Makefile.

Nombrar los archivos en el otro orden (`src/ship.cpp src/main.cpp`) también se transpiló sin quejas.

## Escribir tu propio Makefile

El script generado lo recompila todo cada vez. Un `Makefile` recompila solo lo que cambió, y [`v32c++` puede escribir uno](#el-makefile-generado); escribir el tuyo propio es para un proyecto que necesita más (objetivos como `make run`, reglas para recursos que no nombra ninguna directiva), y muestra cómo encajan las piezas. El ejemplo tiene uno, [examples/ch04-build/Makefile](examples/ch04-build/Makefile):

```make
# Makefile: compila la demo del capítulo 4 sin el Make.sh generado
#
#   make              compila bin/main.v32 (y bin/mainOpt.v32 si v32opt está instalado)
#   make CXXFLAGS=-DSPEED=8   pasa opciones a v32c++
#   make clean        borra obj/ y bin/
#
# Estructura:  src/ fuentes   assets/ PNG y WAV   obj/ archivos intermedios   bin/ los cartuchos
# Herramientas que no están en tu PATH:  make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom

V32CXX     ?= v32c++
COMPILE    ?= compile
ASSEMBLE   ?= assemble
V32OPT     ?= v32opt
V32OPT_FLAGS ?= -O3
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
CXXFLAGS   ?=

NAME    := main
SRCS    := src/main.cpp src/ship.cpp
HEADERS := $(wildcard src/*.hpp)
OBJ     := obj
BIN     := bin

# cada PNG se convierte en un .vtex y cada WAV en un .vsnd, junto al XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

# el gemelo optimizado, solo cuando el optimizador está instalado y NO_OPT no está definido
CARTS := $(BIN)/$(NAME).v32
ifeq ($(NO_OPT),)
ifneq ($(shell command -v $(V32OPT) 2>/dev/null),)
CARTS += $(BIN)/$(NAME)Opt.v32
endif
endif

.PHONY: all clean
# conserva los archivos intermedios (make borraría los .asm, .vbin, .vtex y .vsnd que construyó)
.SECONDARY:

all: $(CARTS)

# empaquetar: cada XML nombra su .vbin, y los archivos .vtex y .vsnd
$(BIN)/%.v32: $(OBJ)/%.vbin $(OBJ)/%.xml $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$*.xml -o $@

# ensamblar
$(OBJ)/%.vbin: $(OBJ)/%.asm
	$(ASSEMBLE) $< -o $@

# optimizar (solo el gemelo Opt)
$(OBJ)/$(NAME)Opt.asm: $(OBJ)/$(NAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@

# compilar el C generado
$(OBJ)/%.asm: $(OBJ)/%.c
	$(COMPILE) $< -o $@

# transpilar: una sola ejecución escribe el C y los dos XML (obj/main.xml, obj/mainOpt.xml)
$(OBJ)/$(NAME).c: $(SRCS) $(HEADERS) | $(OBJ)
	$(V32CXX) --no-build-scripts $(CXXFLAGS) -o $@ $(SRCS)

# los XML salen del mismo comando: dilo, sin nada más que hacer
$(OBJ)/$(NAME).xml $(OBJ)/$(NAME)Opt.xml: $(OBJ)/$(NAME).c ;

# convertir los recursos
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# carpetas de salida: las herramientas no las crean
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf $(OBJ) $(BIN)
```

```sh
$ make
```

```text
mkdir -p obj
v32c++ --no-build-scripts  -o obj/main.c src/main.cpp src/ship.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

Cosas en las que fijarse:

- **Una sola transpilación para todas las salidas.** El `.c`, `main.xml` y `mainOpt.xml` salen todos de una misma ejecución de `v32c++`: la regla del `.c` la nombra, y los archivos XML tienen una receta vacía (`;`) que dice "lo hace el mismo comando".
- **`--no-build-scripts`**, para que `make` no genere scripts que no usas. (El XML se sigue escribiendo.)
- **Dependencias de `src/*.hpp` y de la lista de fuentes.** El Makefile enumera los fuentes (`SRCS`) y toma cada `src/*.hpp` mediante un comodín: una cabecera modificada recompila el programa, y un `.cpp` nuevo hay que añadirlo a `SRCS`. (Desde `20261205-dev`, `v32c++ -MD -MF obj/main.d` puede enumerar las cabeceras por ti, como hace el Makefile generado.)
- **`.SECONDARY:`** conserva los archivos intermedios (`.asm`, `.vbin`, `.vtex`, `.vsnd`), que `make` borraría después de construir el cartucho.
- **El gemelo Opt es opcional**: solo se añade a los objetivos si `v32opt` está en el `PATH`.
- **Pasa opciones mediante una variable**: `make CXXFLAGS=-DSPEED=8` llega a `v32c++`. Las herramientas que no están en el `PATH` también son variables: `make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom`.
- **Las carpetas son prerrequisitos de solo orden** (`| obj`, `| bin`), porque las herramientas no las crean.

`make` y `Make.sh` construyen los mismos cartuchos. Quédate con uno de los dos como tu método de compilación, no con ambos.

## C portable: --target=standard

`--target=vircon32` (lo predeterminado) escribe C de Vircon32. **`--target=standard`** escribe en cambio **C estándar portable**, sin XML, sin mapa de depuración y sin scripts de compilación, y `main` conserva el tipo de retorno declarado. Úsalo cuando quieras probar una clase en tu propio ordenador con un compilador de C normal, o para ver qué hace `v32c++` sin las reescrituras de particularidades. Un programa sin nada de la API de Vircon32, [examples/ch04-build/portable/portable.cpp](examples/ch04-build/portable/portable.cpp):

```cpp
// portable.cpp: nada de la API de Vircon32. Tradúcelo con --target=standard y
// cualquier compilador de C podrá compilarlo, así que puedes probar una clase en tu propio ordenador.
#include <stdio.h>

// Una figura que sabe decir su área.
class Shape {
public:
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    Rect( int w0, int h0 ) : w( w0 ), h( h0 ) {}
    virtual int area() { return w * h; }
private:
    int w;
    int h;
};

int main() {
    Rect r( 6, 7 );
    Shape* s = &r;
    printf( "area = %d\n", s->area() );
    return 0;
}
```

```sh
$ cd portable
$ v32c++ --target=standard -o obj/portable.c portable.cpp
$ gcc -w -o portable obj/portable.c && ./portable
area = 42
```

Una clase con una función `virtual` se convirtió en un struct con un puntero a una tabla (`struct Shape_VTable *vtable;`), una instancia global de la tabla por clase, y una llamada `s->vtable->Shape__area__void(s)`: el capítulo [7](07-inheritance-and-virtual.es.md) la lee. (Los programas que incluyen cabeceras del SDK no pueden compilarse así: `gcc` no tiene `video.h`.)

## Errores comunes

| Error | Lo que ves | Solución |
|---|---|---|
| Una ruta de textura que no es relativa al archivo fuente | `png2vircon: error: cannot open input file "src/assets/ship.png"` | Escríbela relativa al archivo fuente que la nombra ([reglas de rutas](#las-reglas-de-rutas)) |
| `--compiler=v32cc` con otro ensamblador | `lexer error: character '.' is not a valid identifier start` | No toques el ensamblador: `v32as` va implícito ([más arriba](#elegir-el-compilador-de-c)) |
| Un archivo `.cpp` que falta en la línea de comandos | `function '...' has been declared but not fully defined` de `compile` | Nombra cada `.cpp`; mantén la lista en tu Makefile |
| Un parámetro tuyo que nada lee | `obj/main.c:95:31: warning: argument "n" is not used` de `compile` | Úsalo, o transpila con `--silence-unused-args` (empieza cada una de esas funciones con un `name;` suelto que el compilador cuenta como uso, a costa de un poco de código por parámetro). Solo se informa de los diez primeros |
| El mismo nombre para dos directivas | `the cart hint name 'Beep' is already used ...` | Renombra una |
| Ejecutar `./Make.sh` después de transpilar otro programa | compila el cartucho equivocado | Un programa por carpeta, o vuelve a ejecutar `v32c++` antes |
| Un `Make.sh` escrito a mano | `warning: ... Make.sh exists and was not generated by v32c++; leaving it alone` | Añade `--no-build-scripts` |
| Una textura o un sonido que no es PNG ni WAV, sin MEDIAtoVIRCON | `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`, `BUILD FAILED` | [instálalo](02-installing.es.md#paso-4-herramientas-opcionales) o define `MEDIACONV` |
| Falta `bin/` cuando llamas tú a `packrom` | `packrom` falla; nunca crea carpetas | `mkdir -p bin` (el script generado lo hace) |
| Editar `Make.sh` y volver a transpilar | tu cambio desaparece | Usa `--no-build-scripts` y tu propio script o Makefile |
| Incluir con `"x.h"` un archivo propio | `fatal error: cannot open include file "x.h"` del compilador de C | `.h` va al compilador de C; usa `.hpp` para tus cabeceras |

> [!NOTE]
> El aviso sobre argumentos sin usar es el `argument "n" is not used` del compilador de Vircon32, que salta por cada parámetro que una función nunca lee, y deja de contar al llegar a diez. El `this` oculto de un método que no toca ningún miembro solía ser el que más aparecía; desde v32cxx `20261204-dev` está silenciado (el método empieza con un `this;` suelto), así que solo tus propios parámetros pueden provocarlo todavía. La compilación del ejemplo no muestra ningún aviso.

Siguiente: el capítulo [5, C++ en Vircon32](05-cpp-on-vircon32.es.md), el lenguaje tal como lo ofrece v32cxx.

---

← [3. Hola, mundo](03-hello-world.es.md) · [Índice](README.es.md) · [5. C++ en Vircon32](05-cpp-on-vircon32.es.md) →

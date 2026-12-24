[English](05-build-pipeline.md) | **Español** | [Français](05-build-pipeline.fr.md)

# 5. El proceso de compilación

El capítulo [3](03-hello-world.es.md) construyó un cartucho a mano y luego dejó que `v32as` hiciera el papeleo. Este capítulo abre ese papeleo: las cuatro **directivas de cartucho** (`%title`, `%version`, `%texture`, `%sound`), la **definición de ROM** (el XML) que producen y sus reglas de rutas, los **scripts de compilación generados** `Make.sh`, `Make.bat` y `Makefile`, leídos con detalle, las **texturas y sonidos en otros formatos** (MEDIAtoVIRCON), la **compilación optimizada (Opt)**, la organización de proyectos y cómo tomar el control con **tu propio Makefile** que recompila solo lo que ha cambiado, usando los archivos de dependencias de `-MD -MP`.

Necesitas el capítulo [3](03-hello-world.es.md) (y las herramientas del [capítulo 2](02-installing.es.md)). El proyecto de este capítulo es [examples/ch05-build/](examples/ch05-build/): un pequeño programa en `src/`, recursos en `assets/`, compilado de dos maneras, con el script generado y con un Makefile escrito a mano (la sección sobre [el Makefile generado](#el-makefile-generado) muestra una tercera). Todos los comandos y salidas de abajo se ejecutaron en Linux; `Make.bat` se comprobó leyéndolo, no ejecutándolo en Windows.

## Contenido

- [Las piezas, otra vez](#las-piezas-otra-vez)
- [Las directivas de cartucho](#las-directivas-de-cartucho)
- [La definición de ROM (XML)](#la-definición-de-rom-xml)
- [Scripts de compilación generados](#scripts-de-compilación-generados)
  - [Qué hace cada paso](#qué-hace-cada-paso)
  - [Make.sh, línea a línea](#makesh-línea-a-línea)
  - [Make.bat](#makebat)
  - [La compilación optimizada (Opt)](#la-compilación-optimizada-opt)
  - [Variables de entorno](#variables-de-entorno)
  - [Reglas de regeneración](#reglas-de-regeneración)
  - [Tomar el control del script de compilación](#tomar-el-control-del-script-de-compilación)
  - [Sin script: --pack](#sin-script---pack)
- [Otros formatos multimedia: MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon)
- [Organización de proyectos](#organización-de-proyectos)
- [El Makefile generado](#el-makefile-generado)
- [Escribir tu propio Makefile](#escribir-tu-propio-makefile)
- [Errores comunes](#errores-comunes)

## Las piezas, otra vez

```mermaid
flowchart LR
    SRC["src/main.asm<br/>(+ archivos incluidos)"] --> V32AS["v32as"]
    V32AS --> VBIN["obj/main.vbin"]
    V32AS -- "--rom-xml" --> XML["obj/main.xml"]
    PNG["assets/*.png"] --> P2V["png2vircon"] --> VTEX["obj/*.vtex"]
    WAV["assets/*.wav"] --> W2V["wav2vircon"] --> VSND["obj/*.vsnd"]
    VBIN --> PACK["packrom"]
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> CART["bin/main.v32"]
```

`v32as` hace la primera columna; las tres herramientas oficiales hacen el resto (un conversor de la comunidad, [MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon), cubre los formatos que ellas no leen). Un script de compilación no es más que esos cinco o seis comandos en orden, con comprobaciones. Un Makefile son los mismos comandos con dependencias. Ambos necesitan saber las mismas cosas: qué imágenes y sonidos entran, dónde está cada archivo, cómo se llama el cartucho. Se lo dices a `v32as` una sola vez, en el código fuente, con las directivas.

## Las directivas de cartucho

```asm
%title   "Build demo"                       ; el nombre en el cartucho
%version 1.0                                ; MAYOR.MENOR
%texture TEX_SHIP "../assets/ship.png"      ; textura 0
%sound   SND_BEEP "../assets/beep.wav"      ; sonido 0
```

Esto es [examples/ch05-build/src/resources.inc](examples/ch05-build/src/resources.inc). Las cuatro directivas son de `v32as` (el ensamblador oficial las rechaza), no cambian nada en el programa ensamblado salvo las constantes que se describen abajo, y solo actúan cuando pides una definición de ROM o scripts de compilación.

| Directiva | Significado | Reglas |
|---|---|---|
| `%title "text"` | el título del cartucho | como mucho **63** caracteres (si es más largo se corta, con un aviso); gana el último `%title`. Sin él, el título es el nombre del archivo de salida |
| `%version M.N` | la versión del cartucho | exactamente dígitos, un punto, dígitos: `1.0`, `2.13`. `packrom` no acepta otra cosa, así que `%version 1.2.3` es un error al ensamblar: `the version "1.2.3" is not of the form MAJOR.MINOR (digits, a dot, digits) that packrom accepts`. Sin ella: `1.0` |
| `%texture NAME "file.png"` | una textura en el cartucho | `NAME` es opcional |
| `%sound NAME "file.wav"` | un sonido en el cartucho | `NAME` es opcional |

**Qué es `NAME`.** En `%texture TEX_SHIP "..."`, `TEX_SHIP` se convierte en una macro (un nombre que se sustituye por un valor, como con `%define`) que contiene el **número** de esa textura, así que funciona en cualquier sitio donde funcione un número: `mov R0, TEX_SHIP`, `SELECT_TEXTURE TEX_SHIP`, incluso en `%if`. La numeración es la que `packrom` da a las entradas del XML, así que *el programa y el cartucho no pueden discrepar*:

- Las texturas y los sonidos se numeran **por separado**, desde 0, en el orden en que aparecen sus archivos por primera vez.
- Nombrar **otra vez el mismo archivo** da el mismo número (`%texture TEX_A2 "a/ship.png"` después de `TEX_A` para ese archivo vuelve a ser 0, y no se empaqueta una segunda copia).
- Una directiva sin nombre también ocupa un número; simplemente no tiene nombre.

**Dónde pueden ir las directivas.** En cualquier sitio antes de que se necesiten: pueden estar en un archivo incluido, y un `resources.inc` compartido (como aquí) es un buen lugar para ellas. Una directiva en un bloque `%if` que se salta, o en una macro que nunca se expande, no cuenta para nada. Con `-C` (ensamblado por separado, capítulo [16](16-advanced-features.es.md#archivos-objeto-y-el-enlazador)) se aceptan pero **no se guardan**, con un aviso: escríbelas en el código fuente de la ejecución final.

**Qué formatos.** PNG y WAV son lo que leen los conversores de serie, y lo que usa esta serie. Una textura o un sonido también puede ser un `.jpg`, `.gif`, `.mp3`, `.ogg`, etc.; la compilación necesita entonces [MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon).

**Dónde se buscan los archivos.** El archivo se busca *junto al archivo fuente que contiene la directiva*, y luego en los directorios `-I` (la misma búsqueda que usa `datafile`). El nombre tal como lo escribiste se conserva para el XML. Si no se encuentra el archivo, es solo un **aviso** (`cannot find the texture file "gone.png" (next to oops.asm or in the -I directories)`) y se usa el nombre tal como está escrito; el fallo llega más tarde, cuando el script intenta convertir el archivo.

## La definición de ROM (XML)

`--rom-xml FILE` escribe la definición tras un ensamblado correcto. Esto es lo que escribe para el proyecto del capítulo, con `v32as -o obj/main.vbin --rom-xml obj/main.xml src/main.asm` (o, más habitualmente, porque el script de compilación pasa la opción por ti):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
    <binary path="main.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
        <sound path="beep.vsnd" />
    </sounds>
</rom-definition>
```

(Con `-b`, al ensamblar una BIOS, el tipo es `bios`). El texto se escapa correctamente: un título `Paths & <test>` se escribe `Paths &amp; &lt;test&gt;`.

### Las reglas de rutas

El XML nombra los archivos que leerá `packrom`. `packrom` resuelve cada ruta **relativa al archivo XML**, así que todo lo que contiene se escribe de esa forma:

1. **`<binary path>`** es el `.vbin` que nombraste con `-o`, relativo al XML. Cuando ambos están en `obj/`, es simplemente `main.vbin`.
2. **Una textura `.png`** (o en otro formato de imagen) se nombra como el `.vtex` que el conversor creará a partir de ella: **se quita la carpeta, se cambia la extensión y se espera que el archivo esté junto al XML.** `%texture ... "../assets/ship.png"` pasa a ser `ship.vtex`. Un `.wav` (o `.mp3`, ...) pasa a ser el `.vsnd`, de la misma manera.
3. **Dos imágenes con el mismo nombre base** de carpetas distintas chocarían, así que la segunda recibe `_2`, la tercera `_3`, y así sucesivamente. Lo probé con `a/ship.png`, `b/ship.png` y `gfx/sub/font.png`:

   ```xml
        <texture path="ship.vtex" />
        <texture path="ship_2.vtex" />
        <texture path="font.vtex" />
   ```
   (El script generado convierte cada PNG al nombre correspondiente).
4. **Cualquier otro archivo** (un `.vtex` o `.vsnd` que hayas hecho tú, por ejemplo) se nombra *tal cual*, por su ruta **desde el XML**. Con el XML en `out/` y un `gfx/ready.vtex` existente, la entrada es `../gfx/ready.vtex`.
5. **El orden es el número**: el primer `<texture>` es la textura 0.

Si escribes el XML a mano, sigues las mismas reglas; el capítulo [3](03-hello-world.es.md#la-definición-de-rom-a-mano) lo hizo. Saber escribirlo a mano vale la pena para lo único que `v32as` no puede hacer: una ROM con archivos para los que no tiene directiva.

## Scripts de compilación generados

`v32as --build-scripts` escribe `Make.sh` (Linux y macOS, `#!/bin/bash`, con permiso de ejecución) y `Make.bat` (Windows, finales de línea CR LF) junto a tu código fuente, y ensambla como siempre. Ambos scripts contienen toda la compilación de **este** programa, deducida de la misma información que el XML:

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm
```

No se escribe nada a menos que lo pidas. `--build-scripts` solo significa `sh,bat`; una lista elige lo que quieras entre `sh`, `bat` y `make` (`--build-scripts=sh`, `--build-scripts=sh,bat,make`), donde `make` es [un `Makefile` de GNU](#el-makefile-generado). Las opciones de esa ejecución se recuerdan: `-b`/`-c`, `-D`, `-U`, `-I`, `-w`, `-W...`, `-g`, `--map`, `--title-opt` y `--no-diff-opt-title` se repiten en las líneas del ensamblador del script, así que el script compila lo mismo que compilaría tu comando. (Lo ejecuté con `-DLEVEL=3 -g -I src` y la línea de ensamblado quedó como `"$V32AS" -c -D LEVEL=3 -I src --debug=program src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts`). Un script nunca es más completo que el comando que lo escribió.

Estas opciones necesitan que se escriba un VBIN en un archivo: son errores con `-C`, `-T`, `-n`, `-E`, `-O` y `--v32x`, con entrada desde STDIN y con `--standard`.

### Qué hace cada paso

| # | Paso | Comando escrito (para `src/main.asm` y `-o obj/main.vbin`) |
|---|---|---|
| 1 | cabecera, `cd` | `cd` a la propia carpeta del script, para que todas las rutas sean relativas a ella y el script funcione desde cualquier sitio; exporta `V32AS_BUILD_SCRIPT=1` |
| 2 | herramientas | `V32AS`, `PACKROM` y los conversores toman por defecto los nombres simples de las herramientas; el entorno puede sustituirlos. El script se detiene con `ERROR: ... is needed to build, but was not found in PATH` si falta alguna (los conversores solo se buscan si el proyecto tiene texturas o sonidos) |
| 3 | comprobación del optimizador | indica que se omite `v32opt` si no se encuentra o si `NO_OPT` está definida |
| 4 | crear carpetas | `mkdir -p bin obj` (las herramientas oficiales no las crean) |
| 5 | **Optimize the ASM code** | `v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm`, y luego `v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm` (solo con `v32opt`; sin él se omiten el paso y su título) |
| 6 | **Assemble the ASM code** | `v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml`, y luego lo mismo para `obj/mainOpt.asm` |
| 7 | **Convert the textures and sounds** | `png2vircon assets/ship.png -o obj/ship.vtex`, `wav2vircon assets/beep.wav -o obj/beep.vsnd` |
| 8 | **Pack the ROM** | `packrom obj/main.xml -o bin/main.v32`, y luego `packrom obj/mainOpt.xml -o bin/mainOpt.v32` |
| 9 | informe | `BUILD SUCCESSFUL` (salida 0) o `BUILD FAILED` (salida 1) |

Cada comando que debe tener éxito va seguido de `|| abort_build`; las partes Opt solo producen avisos si fallan. Como el XML lo escribe el paso 6 en **cada** compilación, siempre coincide con las líneas `%title` y `%texture` del código fuente; no hay un paso aparte de "actualizar el XML" que se te pueda olvidar.

### Make.sh, línea a línea

Este es el `Make.sh` completo del proyecto de este capítulo, `examples/ch05-build`:

```sh
#!/bin/bash
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written script)
# rather than this file: it is rewritten by v32as --build-scripts.
# Set V32AS, V32OPT, PACKROM, PNG2VIRCON, WAV2VIRCON or MEDIACONV to use a tool that is not in the PATH,
# and V32OPT_FLAGS (default -O3) to change how v32opt optimizes.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
```

La línea marcadora (`Generated by v32as`) es lo que permite a `v32as` reconocer el script como suyo ([reglas de regeneración](#reglas-de-regeneración)). `cd` va a la carpeta del propio script (`BASH_SOURCE` es la ruta del script), así que puedes ejecutarlo como `./Make.sh`, `project/Make.sh` o desde un editor.

```sh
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

# tell any v32as started from here not to rewrite the scripts that are running
export V32AS_BUILD_SCRIPT=1
V32AS="${V32AS:-v32as}"
need_tool "$V32AS"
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
```

Cada herramienta es una variable (`${V32AS:-v32as}` es "el valor de `V32AS`, o `v32as` si no está definida"), que es como funcionan las [variables de entorno](#variables-de-entorno). `need_tool` comprueba que cada una existe antes de compilar nada. `V32AS_BUILD_SCRIPT=1` es una promesa a `v32as` de que "estás dentro de una compilación": un `v32as` lanzado por este script nunca reescribirá el script. Las líneas de los conversores aparecen solo porque este proyecto tiene una textura y un sonido (los programas `hello` sin recursos no las tienen): `pick_converter` toma el `png2vircon` o `wav2vircon` de serie cuando está instalado, y [MEDIAtoVIRCON](#otros-formatos-multimedia-mediatovircon) cuando no lo está.

```sh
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
OPT_OK=0

# create the output folders, since the development tools will not
mkdir -p bin || abort_build
mkdir -p obj || abort_build
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/mainOpt.v32
```

```sh
if [ "$HAVE_OPT" = 1 ]; then
    echo
    echo Optimize the ASM code
    echo --------------------------
    if ! "$V32AS" -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then
        echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"
    elif "$V32OPT" $V32OPT_FLAGS obj/mainPre.asm -o obj/mainOpt.asm; then
        OPT_OK=1
    else
        echo "warning: v32opt failed -- skipping the optimized (Opt) build"
    fi
fi
```

Paso 5. Al optimizador se le da código fuente **preprocesado**: `v32as -E -P --keep-locals` ejecuta solo el preprocesador (macros, inclusiones y condicionales expandidos; `-P` omite los marcadores `# LINE`) y escribe `obj/mainPre.asm`. El optimizador no conoce `%macro`, `%if` ni `%rep`, y leería las dos ramas de un `%if` como código que se ejecuta una tras otra; darle el resultado plano lo evita. (El README de v32as recoge un caso en el que borró un `mov` que la rama `%else` "sobrescribía").

`--keep-locals` (nuevo en `20261128-dev`) está ahí para la salida de los compiladores. Normalmente el preprocesador renombra una `.label` local al archivo a `function__label`, y `v32opt` toma cada etiqueta que empieza por `__function_` como la entrada de una función, así que cada bucle de un programa en C o Lua se convertía en una función propia y las pasadas de bucles del optimizador no veían nada: el ejemplo en C del [capítulo 16](16-advanced-features.es.md#lo-que-hace-v32opt-con-c) se ejecutaba a 1951 ciclos por fotograma en la compilación Opt, frente a 790 con el texto del propio compilador. Con la opción, las `.labels` se quedan como están escritas, y la compilación Opt de la salida del compilador obtiene los mismos 790. Para el ensamblador escrito a mano no cambia nada visible, ya que un archivo escrito a mano rara vez tiene etiquetas `.local` bajo una etiqueta `__function_`.

```sh
echo
echo Assemble the ASM code
echo --------------------------
"$V32AS" -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$V32AS" -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; OPT_OK=0; }
fi
```

Paso 6, el central. `-c` dice "para un cartucho" (el valor por defecto; se mantiene para que una compilación de BIOS con `-b` también quede explícita). `--rom-xml` y `--rom-xml-opt` escriben ambas definiciones. `--no-build-scripts` impide que este `v32as` reescriba el script que lo está ejecutando. El código optimizado se ensambla con `-I src` para que cualquier `datafile` o inclusión que todavía nombre se encuentre respecto a la carpeta del código fuente original.

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

Pasos 7 a 9. Las conversiones escriben junto al XML (es la regla 2 de las reglas de rutas): `obj/ship.vtex` y `obj/beep.vsnd`. Ambos cartuchos comparten los archivos convertidos. Al ejecutarlo:

```sh
./Make.sh
```

```text

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

y las carpetas contienen:

```text
obj/  beep.vsnd  main.vbin  main.xml  mainOpt.asm  mainOpt.vbin  mainOpt.xml  mainPre.asm  ship.vtex
bin/  main.v32  mainOpt.v32
```

### Make.bat

`Make.bat` es el mismo plan con sintaxis de archivo por lotes. Las diferencias, leídas del archivo generado:

| Script de shell | Archivo por lotes |
|---|---|
| `cd -- "$(dirname ...)"` | `cd /d "%~dp0"` (la unidad y la carpeta del script) |
| `need_tool "$TOOL"` (`command -v`) | `call :need_tool "%TOOL%"` (una subrutina al final del archivo: un archivo existente, o `where`) |
| `VAR="${VAR:-default}"` | `if not defined VAR set "VAR=default"` |
| `pick_converter` | la misma elección, escrita explícitamente para `TEXCONV` y `SNDCONV` |
| `... \|\| abort_build` | `... \|\| goto :failed` |
| `mkdir -p bin` | `if not exist bin mkdir bin` |
| barras normales | barras invertidas (`src\main.asm`, `obj\main.vbin`) |
| códigos de salida con `exit` | `:failed` imprime `BUILD FAILED` y `exit /b 1`; `:succeeded` imprime `BUILD SUCCESSFUL` y `exit /b 0` |

La primera línea es `@echo off` y el marcador es un comentario `REM` (`REM Generated by v32as. ...`). `cmd.exe` lee un archivo por lotes *por posición* mientras se ejecuta, que es uno de los motivos por los que el script nunca se reescribe mientras se ejecuta, una regla que aparece [más abajo](#reglas-de-regeneración).

### La compilación optimizada (Opt)

Cuando `v32opt` está en el `PATH` (o `V32OPT` lo nombra) y `NO_OPT` no está definida, el script construye un **segundo cartucho**, `bin/mainOpt.v32`, a partir de la salida del optimizador, con el título `Build demo [optimized]` (el título se recorta para dejar sitio al sufijo dentro de 63 caracteres). Con más de un archivo fuente no hay compilación optimizada. Que falte el optimizador es una nota y que falle un paso es un aviso, con el mismo texto en `Make.sh`, `Make.bat` y el Makefile, y en los scripts de las demás v32tools ([capítulo 4 de v32opt](../v32opt/04-the-optimized-twin.es.md#cuando-el-optimizador-falta-o-falla)). `--title-opt=TEXT` elige el título del cartucho optimizado, y `--no-diff-opt-title` le da el mismo título que al normal.

¿Qué cambia el optimizador en el código escrito a mano? Comparé `obj/mainPre.asm` con `obj/mainOpt.asm` para el proyecto de este capítulo. La única diferencia es que eliminó seis instrucciones `mov R0, N` que cargan un valor que `R0` ya contiene: la macro `DEFINE_REGION` de `hw.inc` carga `R0` antes de cada escritura en un puerto, y para los ceros y los 16 y 31 repetidos (`mov R0, 0` tres veces seguidas) la recarga es redundante. Son 12 palabras menos: `bin/main.v32` ocupa 35.424 bytes y `bin/mainOpt.v32` 35.376. Ambos cartuchos dibujaron **imágenes idénticas** en v32sim con la misma entrada guionizada (`cmp` sobre las dos capturas lo confirmó).

**Cuándo fiarse.** `v32opt` está hecho para la *salida de un compilador* (etiquetas `__function_NAME:`, una disposición de marco de pila conocida). En código escrito a mano hace sobre todo trabajo de mirilla (peephole) como el de arriba, y tiene un nivel más agresivo (`-O3`, el valor por defecto que pasa el script) que supone que el código se comporta como la salida de un compilador. El código que hace algo inusual, como saltar a través de una tabla (`jmp R`), parchear sus propias instrucciones en RAM (capítulo [16](16-advanced-features.es.md#código-que-se-parchea-a-sí-mismo)), depender de la longitud exacta de una rutina o de que los registros sobrevivan a un `call` de forma poco ortodoxa, es justo donde puede fallar. Trata el cartucho Opt como un **extra que hay que comprobar**:

1. compila ambos y ejecuta ambos con la misma entrada (`--input=` y `--screenshot-at=` de v32sim lo convierten en una comprobación de una línea; compara las capturas, o vuelca algunas variables con `--dump`);
2. si difieren, el cartucho normal es la referencia; mira `diff obj/mainPre.asm obj/mainOpt.asm` e informa del caso;
3. usa `V32OPT_FLAGS=-O1` (o `-O2`) para pedir menos, y `NO_OPT=1` para omitirlo del todo.

Para un juego que ya cabe holgadamente en el presupuesto del fotograma, omitirlo por completo no cuesta nada. El capítulo [16](16-advanced-features.es.md#el-optimizador) profundiza más.

### Variables de entorno

El script lee estas, así que puedes cambiar una compilación sin editarlo:

| Variable | Efecto |
|---|---|
| `V32AS`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON`, `MEDIACONV`, `V32OPT` | el programa que se ejecuta para esa herramienta, si no está en tu `PATH` (`PACKROM=/opt/DevTools/packrom ./Make.sh`). `MEDIACONV` vale por defecto `MEDIAtoVIRCON`. Si no se encuentra una herramienta: `ERROR: /nonexistent/packrom is needed to build, but was not found in PATH`, `BUILD FAILED` |
| `FORCE_MEDIACONV=1` | convierte también los archivos `.png` y `.wav` con MEDIAtoVIRCON |
| `V32OPT_FLAGS` | las opciones para `v32opt` (por defecto `-O3`) |
| `NO_OPT=1` | omite la compilación optimizada (`note: v32opt not used -- skipping the optimized (Opt) build`) |
| `V32AS_BUILD_SCRIPT=1` | la lee `v32as` (no el script): "no escribas nunca scripts de compilación en esta ejecución", lo mismo que `--no-build-scripts`. Los scripts la definen ellos mismos |

En Windows, defínelas primero (`set NO_OPT=1`) y ejecuta `Make.bat`.

### Reglas de regeneración

Los scripts los reescriben *las ejecuciones de `v32as --build-scripts`*, nunca las ejecuciones del script. Las reglas, del propio `v32as`:

1. **Un script es tuyo o de v32as, y v32as lo sabe por una línea.** Si el archivo existe y **no** contiene el comentario `Generated by v32as` (una línea que empieza por `# ` en un script de shell o por `REM ` en un archivo por lotes), se deja en paz, con un aviso:

   ```text
   v32as: warning: /tmp/w5b/ch05-build/Make.sh exists and was not generated by v32as; leaving it alone (--no-build-scripts silences this)
   ```

   (Lo probé: borré la línea marcadora de una copia, añadí una línea mía, volví a ejecutar `--build-scripts` y el archivo conservó mi línea). Esto cubre un script que hayas escrito tú y uno escrito por `v32cc`.
2. **Un script que lleva el marcador se sustituye** en la siguiente ejecución de `--build-scripts`, que es como sigue tus cambios en el código fuente (un `%texture` nuevo, una opción nueva en la línea de comandos). Si el texto nuevo fuera idéntico, el archivo no se toca en absoluto. Si no, se escribe en un archivo temporal y se renombra sobre el antiguo, de modo que una shell que todavía esté ejecutando el `Make.sh` antiguo sigue leyendo el texto antiguo.
3. **Los comandos *dentro* de un script generado nunca lo reescriben**: pasan `--no-build-scripts` y definen `V32AS_BUILD_SCRIPT=1`. Así que los cambios que hagas en un script generado sobreviven mientras compiles *a través* del script. Se pierden la próxima vez que ejecutes `v32as --build-scripts` a mano sobre el código fuente, a menos que quites el marcador.
4. `Make.sh`, `Make.bat` y `Makefile` se juzgan por separado: un `Makefile` sin el marcador tampoco se sustituye nunca.
5. **Un nombre de script por carpeta**: un segundo programa compilado con `--build-scripts` en la misma carpeta sustituye el script del primero (los programas del capítulo 3, que comparten carpeta, se compilan de uno en uno por este motivo).
6. Un simple `v32as -o ... file.asm` (sin `--build-scripts`) nunca toca los scripts.

**¿Dónde se escriben?** Junto al primer archivo fuente: para `hello.asm` es la carpeta de `hello.asm`. Para la organización `src/main.asm` + `obj/` (la salida en `obj/`, o una carpeta `obj/` junto a `src/`), los scripts van en la carpeta **padre**: la carpeta del proyecto. `--build-script-dir=DIR` lo indica explícitamente.

### Tomar el control del script de compilación

Cuando necesites más de lo que ofrece el generador (un paso de conversión adicional, una herramienta de mapas de tiles, una copia a una carpeta), quédate con el script y edítalo:

1. Borra la línea `Generated by v32as` del principio de `Make.sh` (y `REM Generated by v32as` de `Make.bat`).
2. Edítalo. `v32as` lo dejará en paz a partir de ahora, con un aviso de una línea cada vez que ejecutes `--build-scripts`; usa `--no-build-scripts` (o simplemente ejecuta el script) para que no diga nada.

Recuerda que a partir de entonces un `%texture` nuevo no se incorpora solo: añade la línea de conversión a mano. Ese es el precio de tomar el control, y la razón para preferir el script generado mientras cumpla su función. La verdadera alternativa para los proyectos que se le quedan pequeños es un Makefile, a continuación.

### Sin script: --pack

`--pack` hace toda la compilación con la misma orden de `v32as` y no escribe ningún script (necesita v32as `20261220-dev` o posterior): ensambla, escribe la definición (`obj/main.xml`), convierte las texturas y los sonidos, y ejecuta `packrom` para producir `bin/main.v32`, donde lo pone `Make.sh`. Crea las carpetas. En el proyecto de este capítulo:

```sh
$ v32as --pack -o obj/main.vbin src/main.asm
v32as: packed bin/main.v32
```

El cartucho es idéntico al que construye `Make.sh` con `NO_OPT=1`. `--pack=ship.v32` da otro nombre al archivo de salida. Si falta un archivo de textura o de sonido, no se convierte ni se empaqueta nada, `v32as` termina con estado 2, y el VBIN y el XML se quedan. Quitando `beep.wav`:

```text
src/resources.inc:7:1: warning: cannot find the sound file "../assets/beep.wav" (next to src/resources.inc or in the -I directories)
src/main.asm:7: note: included from here
v32as: --pack: cannot find the sound file '../assets/beep.wav'
v32as: --pack: 1 file that the ROM definition names is missing: the cartridge is not packed (the VBIN and the definition are written)
```

Construye solo el cartucho normal, y lo convierte todo en cada ejecución; el gemelo optimizado y reconstruir solo lo que ha cambiado son cosa de `--build-scripts`. Las variables `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` y `MEDIACONV` nombran los programas, como en los scripts.

## Otros formatos multimedia: MEDIAtoVIRCON

Los conversores de serie leen PNG y WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) es un conversor de la comunidad que convierte otras imágenes (JPEG, GIF, BMP, TGA, WebP, ...) en `.vtex` y otros sonidos (MP3, Ogg, FLAC, AIFF, ...) en `.vsnd`, usando FFmpeg ([cómo instalarlo](02-installing.es.md#paso-3-herramientas-opcionales)). Los scripts y el Makefile generados lo llaman por sí solos:

- Los archivos `.png` y `.wav` van a `png2vircon` y `wav2vircon`, como antes. MEDIAtoVIRCON los sustituye cuando no se encuentra el conversor de serie, o siempre con `FORCE_MEDIACONV=1`.
- Cualquier otro formato va a MEDIAtoVIRCON (`MEDIACONV` nombra el programa). Un proyecto que solo usa PNG y WAV no lo necesita.
- En una compilación de BIOS (`-b`) los sonidos que convierte reciben `--bios`, que impone el límite de sonido de la BIOS.

Con un `ship.jpg` y un `music.mp3` junto al PNG y el WAV del capítulo (hechos con `ffmpeg -i ship.png ship.jpg` y `ffmpeg -i beep.wav music.mp3`),

```asm
%title   "Media demo"
%texture TEX_SHIP  "assets/ship.png"
%texture TEX_PHOTO "assets/ship.jpg"
%sound   SND_BEEP  "assets/beep.wav"
%sound   SND_MUSIC "assets/music.mp3"
_start:
    hlt
```

`v32as --build-scripts -o obj/media.vbin media.asm` escribe estas líneas de conversión en `Make.sh`:

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

(`ship.png` y `ship.jpg` serían ambos `ship.vtex`, así que el segundo es `ship_2.vtex`, en el XML y en el script). Cuando se necesita MEDIAtoVIRCON y falta, el script se detiene antes de compilar nada: `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. También puedes ejecutarlo a mano, por ejemplo `MEDIAtoVIRCON -v assets/ship.jpg -o ship.vtex`:

```text
"assets/ship.jpg": jpeg (by content)
wrote "ship.vtex": texture 32x32
```

## Organización de proyectos

Dónde acaban las cosas depende de `-o` y de dónde esté el código fuente. La organización que usa esta serie, y la que recomendamos, mantiene el **código fuente y los recursos** separados de **todo lo que se genera**:

```text
hello/
  clear.asm  hello.asm  ...       el código fuente
  assets/ship.png                 recursos (y make_assets.py)
  Make.sh  Make.bat               generados, junto al código fuente
  obj/                            subproductos: .vbin  .xml  .vtex  .vsnd  *Pre.asm  *Opt.asm
  bin/                            los cartuchos: NAME.v32  NAMEOpt.v32
```

compilado con

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
```

Por qué esta organización:

- **Limpiar es un comando que no puede hacer daño**: `rm -rf bin obj` elimina todos los productos de la compilación y nada de lo que escribiste (añade `Make.sh Make.bat` si quieres que desaparezcan también; son generados, y un `.gitignore` de control de versiones puede listar `bin/`, `obj/`, `Make.sh`, `Make.bat`).
- **El código fuente sigue siendo legible.** Una compilación deja una docena de archivos (`.vbin`, `.xml`, `.vtex`, `*Pre.asm`, `*Opt.asm`, `.debug`, `.sym`). Junto al código fuente, lo entierran.
- **El XML y los recursos convertidos están juntos en `obj/`**, así que los nombres simples del XML (`ship.vtex`) son correctos sin pensar más.
- `v32as` crea las carpetas de salida que faltan para sus propias salidas (`-o`, `--rom-xml`, listados), así que no hay nada que crear con `mkdir` antes de la primera compilación; el script generado crea `bin/` y `obj/` para las herramientas que no lo hacen. (Las versiones antiguas de `v32as`, anteriores a 20261128-dev, se detienen con `cannot write 'obj/...': No such file or directory`. `mkdir obj` lo arregla).

Para cualquier cosa con más de un par de archivos, añade una carpeta `src/`, como en [examples/ch05-build](examples/ch05-build/):

```text
ch05-build/
  src/  main.asm  ship.asm  defs.inc  resources.inc     código fuente
  assets/  ship.png  beep.wav                           recursos
  make_assets.py
  Make.sh  Make.bat                                     generados: en la carpeta del proyecto, no en src/
  Makefile                                              la alternativa escrita a mano
  obj/  main.vbin  main.xml  mainOpt.xml  ship.vtex  beep.vsnd  mainPre.asm  mainOpt.asm ...
  bin/  main.v32  mainOpt.v32
```

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm && ./Make.sh
```

`v32as` ve que el código fuente está en una carpeta llamada `src` y la salida en `obj`, y trata la **carpeta padre como la carpeta del proyecto**: los scripts van ahí, y todas las rutas dentro de ellos son relativas a ella (`src/main.asm`, `assets/ship.png`, `obj/main.vbin`). Las rutas en `%include "defs.inc"` son relativas al archivo que incluye (`src/`); las rutas de las directivas son relativas al archivo que las contiene (`../assets/ship.png` desde `src/resources.inc`); la biblioteca compartida es `%include "../../lib/hw.inc"` desde `src/`.

La organización más simple de todas, sin `-o`, deja `hello.vbin`, `hello.xml` y los recursos convertidos junto al código fuente (y `Make.sh` escribe el cartucho en `bin/` de todos modos). Funciona, y es lo que obtienes con `v32as --build-scripts hello.asm`; simplemente queda desordenado.

## El Makefile generado

`--build-scripts=make` (solo o con los otros) escribe un `Makefile` de GNU con los pasos de `Make.sh` como reglas, para que `make` recompile solo lo que ha cambiado:

```sh
v32as --build-scripts=sh,bat,make -o obj/main.vbin src/main.asm
```

La carpeta del capítulo ya contiene un `Makefile` escrito a mano, que `v32as` no sustituirá; para probar esto, trabaja en una copia de la carpeta (con `examples/lib/` al lado) y aparta antes ese archivo. Esto es lo que se escribe:

<details><summary>El Makefile generado</summary>

```make
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written Makefile)
# rather than this file: it is rewritten by v32as --build-scripts=make.

# tell any v32as started from here not to rewrite the build scripts
export V32AS_BUILD_SCRIPT = 1

V32AS ?= v32as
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
	rm -f obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainPre.asm obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.vbin

obj/main.vbin: src/main.asm
	$(call need,$(V32AS))
	@mkdir -p bin obj
	$(V32AS) -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.vbin -nt obj/main.d.made && echo current),current)
obj/main.vbin: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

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
bin/mainOpt.v32: obj/main.vbin obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32AS) -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"; \
	elif ! run $(V32OPT) $(V32OPT_FLAGS) obj/mainPre.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run $(V32AS) -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

-include obj/main.d
```

</details>

Desde un árbol limpio (primero `make clean`):

```text
$ make
v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts
v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm
v32as -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts
packrom obj/mainOpt.xml -o bin/mainOpt.v32
$ make
make: Nothing to be done for 'all'.
```

- Lee las variables de los scripts, desde el entorno o la línea de comandos: `make NO_OPT=1`, `make V32OPT=...`, `make PACKROM=/opt/DevTools/packrom`, `make FORCE_MEDIACONV=1`.
- Un paso del cartucho optimizado que falla es un aviso, como en `Make.sh`; `make` termina con éxito con el cartucho normal.
- `make clean` elimina lo que construye el Makefile.
- Un archivo incluido con `%include` es un prerrequisito a través de `obj/main.d`, que escribe el propio paso de ensamblado del Makefile (`-MD`).

## Escribir tu propio Makefile

El script generado lo recompila *todo* cada vez, y los archivos generados se reescriben en la siguiente ejecución de `--build-scripts`, así que no pueden crecer con los pasos propios de tu proyecto. Un `Makefile` propio recompila solo lo que ha cambiado y es el lugar natural para añadir pasos. El del proyecto de este capítulo es [examples/ch05-build/Makefile](examples/ch05-build/Makefile):

```make
V32AS      ?= v32as
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon

NAME  := main
SRC   := src/$(NAME).asm
OBJ   := obj
BIN   := bin

# cada PNG se convierte en un .vtex y cada WAV en un .vsnd, junto al XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

.PHONY: all clean
all: $(BIN)/$(NAME).v32

# 3. empaquetar: el XML nombra el .vbin y los archivos .vtex y .vsnd
$(BIN)/$(NAME).v32: $(OBJ)/$(NAME).vbin $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$(NAME).xml -o $@

# 1. ensamblar: una sola ejecución escribe el .vbin, el XML y (-MD) obj/main.d
$(OBJ)/$(NAME).vbin: $(SRC) | $(OBJ)
	$(V32AS) -MD -MP --rom-xml $(OBJ)/$(NAME).xml -o $@ $<

# el XML sale del mismo comando: dilo, sin nada más que hacer
$(OBJ)/$(NAME).xml: $(OBJ)/$(NAME).vbin ;

# 2. convertir los recursos
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# carpetas de salida: las herramientas no las crean
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf obj bin

# el archivo de dependencias escrito por -MD: cada %include del código fuente
-include $(OBJ)/$(NAME).d
```

Ejecútalo (salida desde un árbol limpio):

```sh
make
```

```text
mkdir -p obj
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
```

y otra vez:

```text
make: Nothing to be done for 'all'.
```

Toca un archivo incluido y solo se ejecutan los pasos que dependen de él (`touch src/defs.inc; make`):

```text
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
packrom obj/main.xml -o bin/main.v32
```

Las texturas no se vuelven a convertir: sus PNG no han cambiado.

### Por qué `-MD -MP`

Lo difícil de un Makefile para ensamblador es saber que `main.vbin` no depende solo de `main.asm`, sino de **todos los archivos que incluye con `%include`**, algo que `make` no puede saber. `-MD` hace que `v32as` se lo diga. Escribe un *archivo de dependencias* junto a la salida, `obj/main.d` (el nombre de la salida con `.d`; `-MF FILE` le da otro nombre, `-MT TARGET` el objetivo de la regla):

```make
obj/main.vbin: \
  src/main.asm \
  src/../../lib/hw.inc \
  src/resources.inc \
  src/defs.inc \
  src/ship.asm

src/../../lib/hw.inc:

src/resources.inc:

src/defs.inc:

src/ship.asm:
```

(Se listan los archivos incluidos y los archivos de `datafile`. Los archivos PNG y WAV *no*: de ellos se encargan las reglas de patrón de `.vtex` y `.vsnd`). La línea `-include obj/main.d` incorpora esta regla al Makefile; el `-` inicial hace que la primera compilación, cuando todavía no hay `.d`, no diga nada. **`-MP`** añade las reglas vacías (las líneas que terminan en `:` sin nada detrás). Están ahí para el día en que borres o renombres un archivo incluido: sin ellas, `make` se detendría con "No rule to make target `src/old.inc`" porque el `.d` antiguo todavía lo nombra; con ellas, `make` simplemente recompila.

### Notas sobre el Makefile

- **`--rom-xml` en la regla** significa que el XML siempre es correcto, como con el script. Como un solo comando genera dos archivos, la regla del XML tiene una receta vacía (`;`): "lo genera la regla de arriba".
- **Los prerrequisitos de solo orden** (`| $(OBJ)`, tras la barra) crean las carpetas sin hacer que cada archivo dependa de la marca de tiempo de la carpeta.
- **El Makefile construye solo el cartucho normal.** No ejecuta `v32opt`; añade reglas si lo quieres.
- **Comprueba que ambas vías coinciden.** Compilé el proyecto de las dos maneras y comparé los cartuchos: `cmp bin/main.v32` de `make` y de `Make.sh` confirmó que son idénticos.
- **Usa caracteres de tabulación reales** en las recetas (las líneas bajo una regla), como exige `make`.
- **En Windows**, usa `mingw32-make` o el `make` de MSYS2 ([capítulo 2](02-installing.es.md#windows-compilar-con-msys2-y-mingw)); `rm -rf` y `mkdir -p` también vienen de MSYS2.
- Si mantienes un `Makefile` *y* un `Make.sh` generado, ambos construyen los mismos archivos en `obj/` y `bin/`; usa uno u otro. Para que `v32as --build-scripts` no reescriba `Make.sh` a tus espaldas, simplemente no uses `--build-scripts`: el Makefile no lo usa.

## Errores comunes

| Síntoma | Causa y solución |
|---|---|
| `error: the version "1.2.3" is not of the form MAJOR.MINOR` | `%version` solo admite `dígitos.dígitos`. |
| `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH` | Una textura o un sonido está en otro formato. [Instala MEDIAtoVIRCON](02-installing.es.md#paso-3-herramientas-opcionales), define `MEDIACONV` o convierte tú el archivo a PNG o WAV. |
| `warning: cannot find the texture file "gone.png"`, luego `png2vircon: error: cannot open input file "gone.png"` y `BUILD FAILED` | La ruta es relativa al archivo que contiene el `%texture`, no a la carpeta de tu shell; revisa cómo está escrita y los `..`. El ensamblador solo avisa; el fallo llega en el paso de conversión. |
| el programa muestra la imagen equivocada | El número de una textura es su posición entre las líneas `%texture`. Usa el `NAME`, nunca un `0` o `1` literal. Un `%texture` nuevo en medio de la lista renumera los que van detrás, así que recompílalo todo. |
| `packrom: error: ...` sobre un `.vtex` que falta | El `.vtex` debe estar **junto al XML**. Convierte en la misma carpeta que el XML (`png2vircon x.png -o obj/x.vtex` para `obj/main.xml`). |
| `cannot write 'bin/main.v32'` de `packrom` | `packrom` no crea `bin/`. `mkdir -p bin`, o usa el script generado. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | Tienes un `Make.sh` sin el marcador. Es lo esperado si tomaste el control; añade `--no-build-scripts` para ocultar el aviso. |
| `Make.sh` compila *otro* programa | Un nombre de script por carpeta: gana el último `--build-scripts`. Dale a cada programa su propia carpeta, o compila con tus propios scripts. |
| cambiaste `%title`, pero el cartucho sigue teniendo el título antiguo | Ejecutaste `packrom` sobre un XML antiguo. El XML lo reescribe el paso de **ensamblado**, así que recompila con `Make.sh`, o con `make`, que depende de él. |
| `BUILD FAILED` con un mensaje que no ves | El mensaje de la herramienta que falla está *encima* de `BUILD FAILED`. Desplázate hacia arriba. |
| el cartucho Opt se comporta de forma distinta | Consulta [la compilación optimizada](#la-compilación-optimizada-opt): fíate del normal y compara. |
| `Permission denied` en `./Make.sh` | Se perdió el permiso de ejecución al copiar; `chmod +x Make.sh` o `bash Make.sh`. |

Siguiente: el preprocesador y las macros, que hicieron más cortos los programas de los últimos capítulos: [capítulo 6](06-preprocessor-and-macros.es.md).

---

← [4. Lo esencial del ensamblador](04-assembly-essentials.es.md) · [Índice](README.es.md) · [6. El preprocesador y las macros](06-preprocessor-and-macros.es.md) →

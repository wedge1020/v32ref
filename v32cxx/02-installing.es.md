[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo deja una cadena de herramientas funcionando en tu ordenador: las Dev Tools y el emulador oficiales de Vircon32, el propio `v32cxx` (`v32c++` y `v32c`), y los extras opcionales. Termina con una lista de comprobación que demuestra que todo está en su sitio, y una sección de solución de problemas.

No necesitas instalar nada para probar la serie: el IDE de [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) ya trae las herramientas, y [Seguir los tutoriales en el IDE de v32emu](../v32emu-ide.es.md) explica qué cambia. Este capítulo es para compilar en tu propio ordenador.

La instalación es la parte menos portable de cualquier tutorial, así que este capítulo deja claro qué se ha verificado. Los comandos de compilación e instalación de `v32cxx`, la búsqueda de cabeceras, los pasos de verificación y los mensajes de error de abajo se ejecutaron en Linux. Donde algo no se ejecutó (macOS, Windows, BSD, los instaladores oficiales, un zip de versión), el texto dice "no probado". La parte de las herramientas oficiales es la misma que en la [serie de ensamblador](../v32as/02-installing.es.md#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32), con la que este capítulo se mantiene coherente.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas oficiales de Vircon32 y el emulador](#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)
- [Paso 2: v32cxx](#paso-2-v32cxx)
  - [Opción A: un zip de versión](#opción-a-un-zip-de-versión)
  - [Opción B: compilar desde el código fuente con make](#opción-b-compilar-desde-el-código-fuente-con-make)
  - [Opción C: compilar desde el código fuente con CMake](#opción-c-compilar-desde-el-código-fuente-con-cmake)
  - [Windows: compilar con MSYS2 y MinGW](#windows-compilar-con-msys2-y-mingw)
  - [Dónde encuentra v32cxx sus cabeceras](#dónde-encuentra-v32cxx-sus-cabeceras)
  - [Dónde encuentra v32cxx las cabeceras del SDK](#dónde-encuentra-v32cxx-las-cabeceras-del-sdk)
- [Paso 3: elegir el compilador de C](#paso-3-elegir-el-compilador-de-c)
- [Paso 4: herramientas opcionales](#paso-4-herramientas-opcionales)
- [Paso 5: pon todo en tu PATH](#paso-5-pon-todo-en-tu-path)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Para qué | ¿Obligatoria? |
|---|---|---|
| **`v32c++`** (y `v32c`) | transpilar C++ o C a C de Vircon32, escribir el XML del cartucho y los scripts de compilación | sí |
| **`compile`** | el compilador de C oficial (Dev Tools) | sí, o `v32cc` en su lugar |
| **`assemble`** | el ensamblador oficial (Dev Tools) | sí, o `v32as` en su lugar |
| **`packrom`** | empaquetar el cartucho (Dev Tools) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (Dev Tools) | si el cartucho tiene texturas o sonidos, así que en la práctica sí |
| **Un emulador de Vircon32** | ejecutar el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para las pruebas |
| **`v32sim`** | depurador en modo texto y ejecutor sin interfaz con capturas de pantalla | opcional, muy útil |
| **`v32opt`** | un gemelo optimizado de tu cartucho | opcional |
| **`MEDIAtoVIRCON`** | convertir imágenes y sonidos en otros formatos (de la comunidad) | solo para texturas y sonidos que no sean PNG ni WAV |
| **`v32cc`**, **`v32as`** | un compilador de C más completo y su ensamblador | opcional |

**No** necesitas `flex` ni `bison` para compilar `v32cxx`: el analizador sintáctico y el léxico generados están en el árbol de código fuente. Basta con un compilador de C (`gcc` o `clang`) y `make`.

> [!NOTE]
> Por convención, las herramientas de la comunidad se instalan en una carpeta llamada `v32tools`, junto a la carpeta oficial `DevTools`: `/usr/local/Vircon32/v32tools` en Linux y macOS, `C:\Program Files\Vircon32\v32tools` en Windows. Este capítulo sigue esa convención, pero nada la exige.

## Paso 1: las herramientas oficiales de Vircon32 y el emulador

El software oficial se obtiene de las [versiones de ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) del proyecto Vircon32; la página principal es [vircon32.com](http://www.vircon32.com/). La versión actual de las Dev Tools es la **v26.11.05** (etiqueta `devtools-v26.11.05`): las herramientas de línea de comandos `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` y otras. El **Emulator** de escritorio tiene sus propias versiones.

Los archivos siguen el patrón `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64 y arm64 y Raspberry Pi 4 como `.deb`, macOS arm64 como `.tar.gz`, Windows x86_64 y arm64 como `.zip`), y lo mismo con `Emulator` en lugar de `DevTools`. Los nombres cambian entre versiones: si la página es distinta, toma de ella el archivo para tu sistema. La [serie de ensamblador](../v32as/02-installing.es.md#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32) los enumera completos y tiene los pasos de instalación por plataforma (instala primero el emulador y luego las Dev Tools; `sudo dpkg -i` en Linux de la familia Debian; `SDL2` y `libpng` de Homebrew en macOS). Los paquetes no se descargaron para esta serie, así que su contenido no se verifica aquí.

Ubicaciones típicas: `/usr/local/Vircon32/DevTools` y `/usr/local/Vircon32/Emulator` en Linux y macOS, `C:\Program Files\Vircon32\DevTools` y `...\Emulator` en Windows. El paquete del emulador incluye la BIOS, `StandardBios.v32`.

**Las cabeceras del SDK le importan a v32cxx.** Las Dev Tools vienen con una carpeta `include/` (`video.h`, `input.h`, `audio.h`, `time.h`, `math.h`, `misc.h`, `string.h`, `memcard.h`) junto al compilador. `compile` la necesita, y `v32c++` también la lee ([más abajo](#dónde-encuentra-v32cxx-las-cabeceras-del-sdk)).

**Ejecutar un cartucho.** Arranca el emulador, elige *Cartridge, Load cartridge...* (Ctrl+L) y luego *Console, Power ON* (Ctrl+P), o pásale el archivo: `Vircon32 game.v32`. Por defecto solo está configurado el mando 1, en el teclado: las flechas para la cruceta, Z y X para B y A, A y S para Y y X, Q y W para L y R, Return para Start. Todo lo de esta serie se ejecutó en `v32sim`, no en el emulador oficial.

## Paso 2: v32cxx

`v32cxx` está alojado en [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx). Es un programa en C (un *front end* de flex/bison con los fuentes generados incluidos) que genera dos programas, `v32c++` y `v32c`.

### Opción A: un zip de versión

El flujo de publicación del proyecto genera un zip por sistema, con el nombre `v32c++-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi), y OpenBSD y Haiku cuando esas compilaciones opcionales salen bien, con un `SHA256SUMS.txt`. No se comprobó si hay una versión publicada cuando leas esto: mira la [página de Releases](https://github.com/wedge1020/v32cxx/releases), y si no aparece ninguna, usa la opción B o la C. Cada zip se descomprime directamente en tu carpeta `v32tools`:

```text
v32c++  v32c                      (v32c++.exe, v32c.exe on Windows)
include/v32c++/v32/*.hpp          the C++ headers for the Vircon32 API
include/v32c++/libc/              the small C library for C input
docs/v32c++/                      documents, man1/ and man3/ manual pages
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32c++-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

En Windows, descomprímelo en `C:\Program Files\Vircon32\v32tools` (hace falta una consola con privilegios elevados o el Explorador) y luego pon la carpeta en tu `PATH` ([Paso 5](#paso-5-pon-todo-en-tu-path)). En macOS es posible que un programa descargado se rechace la primera vez; `xattr -d com.apple.quarantine v32c++ v32c` quita la marca. No probado.

### Opción B: compilar desde el código fuente con make

```sh
git clone https://github.com/wedge1020/v32cxx v32c++
cd v32c++
make                  # escribe bin/v32c++ y bin/v32c
bin/v32c++ --version
```

```text
v32c++ 20261224-dev
```

(Esto se ejecutó sobre una copia del código fuente: la compilación tardó unos tres segundos. La serie describe v32cxx `20270101-release`.) `make test` transpila cada ejemplo de `tests/`; `make realcheck` va más allá y pasa la salida por la cadena de herramientas real de Vircon32.

Instálalo con uno de estos:

| Comando | Qué hace |
|---|---|
| `make install` | copia solo el binario a `~/bin` |
| `sudo make sysinstall` | para todo el sistema, bajo `/usr/local` |
| `make sysinstall PREFIX=/opt/vircon32` | bajo otro prefijo |
| `make sysinstall DESTDIR=/tmp/stage` | prepara el árbol en otro sitio, para empaquetarlo |
| `sudo make sysuninstall` | elimina lo que se instaló |

Ejecuté `make sysinstall PREFIX=/tmp/prefix` y obtuve este árbol (sin los documentos ni las páginas de manual):

```text
/tmp/prefix/bin/v32c++, v32c
/tmp/prefix/Vircon32/v32tools/include/v32c++/v32/*.hpp   (audio, input, keyboard, math, memcard, memory, misc, mouse, string, time, v32io, video)
/tmp/prefix/Vircon32/v32tools/include/v32c++/libc/
/tmp/prefix/Vircon32/v32tools/docs/v32c++/
/tmp/prefix/share/man/man1, man3
```

### Opción C: compilar desde el código fuente con CMake

CMake 3.10 o posterior compila el mismo programa; el Makefile sigue siendo el método de compilación principal.

```sh
cmake -S . -B build
cmake --build build              # build/v32c++
ctest --test-dir build           # opcional
sudo cmake --install build       # /usr/local, o C:/Program Files/Vircon32 en Windows
```

Elige otra ubicación al configurar con `-DCMAKE_INSTALL_PREFIX=...`; el transpilador buscará entonces allí sus cabeceras. `cmake --build build --target uninstall` elimina lo que se instaló. La compilación con CMake no se ejecutó para este capítulo.

### Windows: compilar con MSYS2 y MinGW

Visual C++ no está soportado (los fuentes usan `getopt_long` y `<unistd.h>`). Compila con MinGW-w64 de [MSYS2](https://www.msys2.org/): en una consola UCRT64 de MSYS2, `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc`, y luego `make` (o la compilación con CMake con `-G "MinGW Makefiles"`). Las pocas llamadas POSIX que necesita el código tienen ramas para Windows en `src/compat.c`. El flujo de publicación compila los zips de Windows y les pasa una prueba de humo, pero los comandos de arriba no se ejecutaron en Windows. Añade `C:\Program Files\Vircon32\v32tools` a tu `PATH`.

### Dónde encuentra v32cxx sus cabeceras

Tus propios archivos `.hpp` y `.cpp` se encuentran como cabría esperar: `#include "x.hpp"` busca junto al archivo que lo incluye, luego en cada directorio `-I` y luego en el directorio actual. `#include <v32/video.hpp>` (con corchetes angulares) busca en los directorios `-I` y después en estos sitios:

1. la carpeta indicada por la variable de entorno **`V32CXX_INCLUDE`**;
2. las cabeceras instaladas, `/usr/local/Vircon32/v32tools/include/v32c++` por defecto (fijado al compilar; con `make sysinstall PREFIX=...` es `PREFIX/Vircon32/v32tools/include/v32c++`, que se encuentra de forma relativa al binario);
3. junto al binario: `<carpeta del binario>/../v32`, que es donde están en un árbol de compilación (la carpeta `v32/` está en la raíz del árbol de código fuente, junto a `bin/`). `v32c` también busca en `../libc`.

Así que tanto un v32cxx instalado como una copia del repositorio que compilaste con `make` encuentran por sí solos las cabeceras `<v32/...>`, desde cualquier directorio, sin `-I`:

```sh
$ v32c++ -o obj/t.c t.cpp                                    # funciona: las cabeceras se encuentran junto al binario
```

`-I` y `V32CXX_INCLUDE` siguen existiendo para una copia de las cabeceras en otro sitio (un binario que sacaste de su árbol). Un `-I` o un `V32CXX_INCLUDE` que indiques se repite en el `Make.sh` generado, para que el script encuentre las mismas cabeceras.

### Dónde encuentra v32cxx las cabeceras del SDK

`#include "video.h"` es otra cosa: las cabeceras de C propias del SDK **se pasan tal cual** al C generado, donde las resuelve `compile`. Pero `v32c++` también las *lee* cuando puede, para que las macros del SDK como `screen_width` o `color_red` funcionen en tamaños de array y en `#if`, y para conocer los nombres de los structs del SDK. Busca, por orden, en `$V32CXX_SDK_INCLUDE`, en la carpeta `include/` junto al `compile` que encuentre en tu `PATH`, y en `/usr/local/Vircon32/DevTools/include`. `-v` muestra los sitios:

```sh
$ v32c++ -v -o obj/t.c t.cpp
SDK header search: /home/claude/oracle/include
SDK header search: /usr/local/Vircon32/DevTools/include
stage 1: running lexer/parser
...
```

Si no encuentra ninguna, sigue funcionando, pero avisa de que una declaración como `malloc_block *b;` podría interpretarse mal como una expresión:

```text
t.cpp:2: warning: SDK header "time.h" not found: v32c++ cannot see its types and macros, ... [-Wsdk-header-missing]
```

La solución es poner las Dev Tools en tu `PATH` (para que se encuentren `compile` y su `include/`) o definir `V32CXX_SDK_INCLUDE`.

## Paso 3: elegir el compilador de C

Por defecto, los scripts de compilación llaman a los oficiales **`compile`** y **`assemble`**, que son la referencia y contra los que se comprueba el proyecto. `--compiler=v32cc` selecciona en su lugar el compilador de C de la comunidad (el capítulo [4](04-the-build-pipeline.es.md#elegir-el-compilador-de-c) muestra cómo, y el único inconveniente: necesita el ensamblador de la comunidad `v32as`). Puedes cambiar los valores por defecto para tu shell con `V32CXX_COMPILER` y `V32CXX_ASSEMBLER`. Para esta serie, instala las herramientas oficiales; `v32cc` y `v32as` son opcionales.

## Paso 4: herramientas opcionales

**v32sim, el simulador y depurador** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modelo de la máquina en modo texto que ejecuta un cartucho sin ventana, puede avanzar paso a paso, poner puntos de ruptura, pulsar botones desde un script y hacer **capturas de pantalla**. Todas las capturas de esta serie se hicieron con él.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # escribe bin/v32sim
sudo make sysinstall        # /usr/local/bin y /usr/local/Vircon32/v32tools/v32sim
```

Para la BIOS, `v32sim` busca (sin `-B`) en `$V32BIOS`, luego en `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, y luego usa su propio sustituto incluido. Los scripts de la serie pasan `-B /path/to/StandardBios.v32`.

**v32opt, el optimizador de ensamblador** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). El `Make.sh` generado lo usa automáticamente cuando está en tu `PATH`, y compila un gemelo optimizado del cartucho; sin él, una nota lo indica y solo se compila el cartucho normal (capítulo [4](04-the-build-pipeline.es.md#la-compilación-optimizada)). Se compila igual (`make`, `sudo make sysinstall`).

**MEDIAtoVIRCON, el conversor multimedia** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un complemento de la comunidad a `png2vircon` y `wav2vircon` para otros formatos: JPEG, GIF, BMP, TGA, WebP y más a `.vtex`; MP3, Ogg, FLAC y más a `.vsnd`. Los scripts de compilación generados lo llaman para esos archivos (capítulo [4](04-the-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon)). Necesita un compilador de C, `pkg-config` y FFmpeg 5.1 o posterior con sus archivos de desarrollo; en Debian y Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (su README enumera los paquetes para otros sistemas, y una compilación con CMake). Los recursos de esta serie son todos PNG y WAV, así que puedes saltártelo.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # escribe bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  o bien:  sudo make sysinstall   (/usr/local)
```

**v32cc y v32as** ([v32cc](https://github.com/wedge1020/v32cc), [v32as](https://github.com/wedge1020/v32as)) son el compilador de C y el ensamblador de la comunidad. Solo los necesitas para `--compiler=v32cc` y para depurar a nivel de código fuente por línea de C++ (capítulo [17](17-debugging.es.md#depurar-con-v32sim)).

## Paso 5: pon todo en tu PATH

Un programa se encuentra cuando su carpeta está en tu `PATH`. Necesitas las carpetas que contienen `v32c++`, las Dev Tools (`compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon`) y, opcionalmente, el resto.

**Linux y macOS.** Añade una línea al archivo de inicio de tu shell y abre un terminal nuevo (los programas instalados con `sysinstall` en `/usr/local/bin` ya se encuentran):

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

**Windows.** *Inicio*, busca *Editar las variables de entorno del sistema*, *Variables de entorno*, selecciona `Path` en *Variables de usuario*, *Editar*, *Nuevo*, y añade `C:\Program Files\Vircon32\DevTools` y `C:\Program Files\Vircon32\v32tools`. Después abre un terminal **nuevo**. Solo para una sesión: `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Usa mejor el diálogo que `setx PATH ...`: `setx` puede recortar sin avisar un `PATH` largo.

> [!NOTE]
> Una entrada que falta en el `PATH` es la razón más común de que falle una primera compilación. Si una herramienta "no se encuentra", comprueba esto primero.

## Comprueba tu instalación

Ejecuta esto en un terminal **nuevo**. Cada comprobación debería salir bien.

1. **v32c++ se ejecuta.**

   ```sh
   $ v32c++ --version
   v32c++ 20261224-dev
   C/C++ Transpiler for Vircon32 (v32cxx) by Matthew Haas
     github: https://github.com/wedge1020/v32cxx
   ```

   Tu versión puede ser más reciente que la `20261224-dev` que describe esta serie.

2. **Las herramientas están en el PATH.**

   ```sh
   # Linux, macOS
   for t in v32c++ v32c compile assemble packrom png2vircon wav2vircon v32cc v32as v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32c++ compile assemble packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32c++
   ok       v32c
   ok       compile
   ok       assemble
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       v32cc
   ok       v32as
   ok       v32opt
   ok       v32sim
   ```

   En mi máquina se encuentran las once; `v32cc`, `v32as`, `v32opt` y `v32sim` son opcionales. Las herramientas oficiales indican su versión con `--version`; la serie se ejecutó con la `v26.11.05`:

   ```sh
   $ compile --version
   compile v26.11.05
   Vircon32 C compiler by Javier Carracedo
   ```

3. **Se encuentran las cabeceras de C++.** En una carpeta de pruebas vacía:

   ```sh
   printf '%s\n' '#include <v32/video.hpp>' '#include "time.h"' 'void main() {' \
       '    while( true ) { v32::clear_screen_rgb( 0, 0, 255 ); end_frame(); }' '}' > t.cpp
   v32c++ -x -o obj/t.c t.cpp && echo found
   ```

   Muestra `found`. `cannot find #include <v32/video.hpp>` significa que las cabeceras no están donde busca `v32c++` ([más arriba](#dónde-encuentra-v32cxx-sus-cabeceras)): ocurre cuando el binario se movió lejos de su carpeta `v32/`; añade `-I` o define `V32CXX_INCLUDE`. (`-x` no escribe ni XML ni script de compilación, así que la carpeta queda limpia.)

4. **El compilador de C funciona.**

   ```sh
   printf '%s\n' 'void main( void )' '{' '}' > e.c
   v32c++ -x -o obj/e.c e.c && compile obj/e.c -o obj/e.asm && echo compiled
   ```

   `compiled`, y nada más, cuando todo va bien. Un mensaje sobre un include que falta significa que `compile` no encuentra las cabeceras del SDK.

5. **El emulador arranca** y puede abrir un archivo `.v32` (tendrás uno en pocos minutos). `v32sim --version` debería mostrar su versión.

6. **La cadena completa funciona.** Esta es la prueba de verdad, y es lo primero que hace el capítulo [3](03-hello-world.es.md).

## Solución de problemas

| Síntoma | Causa y solución |
|---|---|
| `v32c++: command not found` | La carpeta que lo contiene no está en el `PATH`, o el terminal se abrió antes de que lo cambiaras. Abre un terminal nuevo; compruébalo con `echo $PATH` (`echo %PATH%` en Windows). |
| `ERROR: compile is needed to build, but was not found in PATH`, y luego `BUILD FAILED` | `Make.sh` comprueba primero sus herramientas (`v32c++`, `compile`, `assemble`, `packrom`, y un conversor cuando el programa tiene texturas o sonidos: `png2vircon` / `wav2vircon`, con MEDIAtoVIRCON como sustituto). Faltan las Dev Tools o no están en el `PATH` ([Paso 1](#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador), [Paso 5](#paso-5-pon-todo-en-tu-path)). |
| `---- error: cannot find #include <v32/video.hpp> (from t.cpp:1) ----` | `v32c++` no encuentra sus cabeceras: instálalas (`make sysinstall`), o indica `-I dir` (la carpeta que contiene `v32/`), o define `V32CXX_INCLUDE` ([más arriba](#dónde-encuentra-v32cxx-sus-cabeceras)). |
| `warning: SDK header "video.h" not found ... [-Wsdk-header-missing]` | `v32c++` no puede leer las cabeceras del SDK ([más arriba](#dónde-encuentra-v32cxx-las-cabeceras-del-sdk)): pon el `compile` de las Dev Tools en el `PATH`, o define `V32CXX_SDK_INCLUDE`. |
| `obj/e3.c:1:10: fatal error: cannot open include file "nothere.h"` | Un `#include "x.h"` de un archivo que no es una cabecera del SDK ni una tuya: los includes `.h` se pasan al compilador de C, que no lo encuentra. Corrige el nombre, o usa un archivo `.hpp`, que `v32c++` encuentra por sí mismo. |
| `---- error: no 'main' function found in nm.cpp ----` | El programa no tiene `main`. Un fragmento de biblioteca se compila con `-c` (capítulo [18](18-advanced-features.es.md#bibliotecas)). |
| `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone ... [-Wbuild-script]` | Un aviso, no un error: un `Make.sh` que no escribió `v32c++` nunca se sobrescribe ([capítulo 4](04-the-build-pipeline.es.md#scripts-de-compilación-generados)). Añade `--no-build-scripts` para silenciarlo. |
| `Permission denied` al ejecutar `./Make.sh` | Se perdió el bit de ejecución (un zip, otro sistema de archivos). Ejecuta `chmod +x Make.sh`, o `bash Make.sh`. |
| `png2vircon: error: cannot open input file "assets/ship.png"` | La ruta de `#texture` es relativa a la carpeta del archivo fuente que la nombra, y el archivo no está ahí ([capítulo 4](04-the-build-pipeline.es.md#las-directivas-de-cartucho)). |
| `obj/x.asm:15: lexer error: character '.' is not a valid identifier start` | El ensamblador lo generó `v32cc` pero lo ensambló el `assemble` oficial. `--compiler=v32cc` ahora implica `--assembler=v32as`, así que esto solo ocurre si nombras otro ensamblador (`--assembler=assemble`, o `$V32CXX_ASSEMBLER`) ([capítulo 4](04-the-build-pipeline.es.md#elegir-el-compilador-de-c)). |
| `error: ... has been declared but not fully defined` | Le diste a `v32c++` solo algunos de tus archivos `.cpp`: pásalos todos en una misma ejecución ([capítulo 4](04-the-build-pipeline.es.md#estructuras-de-proyecto)). |
| `make` falla al compilar v32cxx | Necesitas un compilador de C y GNU `make` (en OpenBSD, `gmake`). `flex` y `bison` no hacen falta. |
| `cmake` se queja de MSVC | Visual C++ no está soportado: usa MinGW-w64 de MSYS2. |
| El emulador no puede cargar el cartucho o la BIOS | Pásale un `.v32` (no un `.vbin` ni un `.c`) y comprueba que la configuración de BIOS del emulador apunta a `StandardBios.v32`. |

Si te encuentras con algo que esta tabla no cubre, vuelve a ejecutar el comando de `v32c++` que falla con `-v`, y abre una incidencia en el [repositorio de v32cxx](https://github.com/wedge1020/v32cxx/issues) con la salida.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hola, mundo](03-hello-world.es.md) →

[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo deja una cadena de herramientas funcionando en tu ordenador: las DevTools oficiales de Vircon32 y el emulador, el propio `v32cc`, el ensamblador para el que escribe y los extras opcionales. Termina con una lista de comprobación que demuestra que todo está en su sitio, y una tabla de solución de problemas construida a partir de los fallos con los que es más probable que te encuentres (cada mensaje que aparece en ella se provocó y se copió de una ejecución real).

No necesitas instalar nada para probar la serie: el IDE de [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) ya trae las herramientas, y [Seguir los tutoriales en el IDE de v32emu](../v32emu-ide.es.md) explica qué cambia. Este capítulo es para compilar en tu propio ordenador.

Necesitas un terminal y, para compilar algo desde el código fuente, un compilador de C y `make`. La parte de las herramientas oficiales es la misma que en la [serie de ensamblador](../v32as/02-installing.es.md#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32), con la que este capítulo se mantiene coherente.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas oficiales de Vircon32 y el emulador](#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)
- [Paso 2: v32cc](#paso-2-v32cc)
  - [Opción A: un zip de versión publicada](#opción-a-un-zip-de-versión-publicada)
  - [Opción B: compilar desde el código fuente con make](#opción-b-compilar-desde-el-código-fuente-con-make)
  - [Opción C: compilar desde el código fuente con CMake](#opción-c-compilar-desde-el-código-fuente-con-cmake)
  - [Windows: compilar con MSYS2 y MinGW](#windows-compilar-con-msys2-y-mingw)
  - [Dónde encuentra v32cc sus cabeceras y bibliotecas](#dónde-encuentra-v32cc-sus-cabeceras-y-bibliotecas)
- [Paso 3: el ensamblador](#paso-3-el-ensamblador)
- [Paso 4: herramientas opcionales](#paso-4-herramientas-opcionales)
  - [El metaproyecto v32tools](#el-metaproyecto-v32tools)
- [Paso 5: pon todo en tu PATH](#paso-5-pon-todo-en-tu-path)
- [Las páginas de manual](#las-páginas-de-manual)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Para qué | ¿Obligatoria? |
|---|---|---|
| **`v32cc`** | compilar y enlazar C; escribir el XML del cartucho y los scripts de compilación | sí |
| **`v32as`** | el ensamblador para el que escribe v32cc por defecto | sí, o `assemble` |
| **`assemble`** | el ensamblador oficial (DevTools), con `v32cc --standard` | en lugar de `v32as` |
| **`packrom`** | empaquetar el cartucho (DevTools) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (DevTools) | si el cartucho tiene texturas o sonidos, así que en la práctica sí |
| **Un emulador de Vircon32** | ejecutar el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para pruebas |
| **`v32sim`** | simulador y depurador en modo texto con ejecución sin interfaz y capturas de pantalla | opcional, muy útil |
| **`v32opt`** | un gemelo optimizado de tu cartucho | opcional |
| **`MEDIAtoVIRCON`** | convertir imágenes y sonidos en otros formatos (comunidad) | solo para texturas y sonidos que no sean PNG o WAV |
| **`compile`** | el compilador de C oficial, al que v32cc sustituye | no |

**No** necesitas el `compile` oficial, `flex`, `bison` ni Python para usar v32cc. Para compilarlo basta con un compilador de C99 (`gcc`, `clang`) y `make`: su analizador léxico y su analizador sintáctico están escritos a mano, y Python 3 solo lo usa su batería de pruebas.

> [!NOTE]
> Por convención, las herramientas de la comunidad se instalan en una carpeta llamada `v32tools`, junto a la carpeta oficial `DevTools`: `/usr/local/Vircon32/v32tools` en Linux y macOS, `C:\Program Files\Vircon32\v32tools` en Windows. Este capítulo sigue esa convención, pero nada la exige: v32cc encuentra sus propias cabeceras junto a sí mismo, lo pongas donde lo pongas.

## Paso 1: las herramientas oficiales de Vircon32 y el emulador

El software oficial se obtiene de las [publicaciones de ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) del proyecto Vircon32; la página principal es [vircon32.com](http://www.vircon32.com/). La versión actual de las Dev Tools es la **v26.11.05** (etiqueta `devtools-v26.11.05`). El **Emulator** de escritorio tiene sus propias publicaciones.

Qué es cada pieza oficial, y cuáles usa una compilación con v32cc:

| Programa | Qué hace | En una compilación con v32cc |
|---|---|---|
| `packrom` | lee el XML del cartucho y empaqueta los `.vbin`, `.vtex` y `.vsnd` en un `.v32` | siempre |
| `png2vircon` | imagen PNG a textura `.vtex` | para cada `#texture` |
| `wav2vircon` | sonido WAV a `.vsnd` | para cada `#sound` |
| `assemble` | ensamblador a `.vbin` | solo si lo eliges en lugar de `v32as` ([Paso 3](#paso-3-el-ensamblador)) |
| `compile` | el compilador de C oficial | nunca: v32cc lo sustituye |
| `tiled2vircon`, `joinpngs`, las herramientas inversas (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`) | ayudantes para mapas e imágenes; herramientas que desmontan un cartucho | la compilación no las usa |
| **Emulator** | ejecuta un cartucho `.v32` en una ventana, con sonido y mandos | para jugar a tu juego |

Los archivos de las publicaciones siguen el patrón `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64, arm64 y Raspberry Pi 4 como `.deb`; macOS arm64 como `.tar.gz`; Windows x86_64 y arm64 como `.zip`), y lo mismo con `Emulator` en lugar de `DevTools`. Los nombres cambian entre versiones: si la página es distinta, coge de ella el archivo para tu sistema. La [serie de ensamblador](../v32as/02-installing.es.md#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32) los enumera todos.

Instala **primero el emulador** (trae las dependencias que también necesitan las Dev Tools) y luego las Dev Tools:

- **Windows**: extrae el ZIP en cualquier carpeta; los archivos DLL necesarios están incluidos.
- **Linux** (familia Debian): `sudo dpkg -i <package>` y después `sudo apt-get install -f` para obtener las dependencias.
- **macOS**: extrae el archivo en una carpeta en la que puedas escribir y después `brew install SDL2 libpng`.
- **Raspberry Pi 4**: como en Linux.
- **En cualquier otro sitio**: el mismo repositorio contiene el código fuente (C++, compilado con CMake; el emulador necesita SDL2, OpenGL y libpng, y las Dev Tools solo un compilador de C++). El [proyecto v32tools](#el-metaproyecto-v32tools) también incluye un parche que compila las Dev Tools sin SDL2.

Las Dev Tools son programas de línea de órdenes y tienen que estar [en tu `PATH`](#paso-5-pon-todo-en-tu-path). Las ubicaciones habituales son `/usr/local/Vircon32/DevTools` y `/usr/local/Vircon32/Emulator` en Linux y macOS, y `C:\Program Files\Vircon32\DevTools` y `...\Emulator` en Windows. El programa del emulador se llama `Vircon32` y su paquete incluye la BIOS, `StandardBios.v32`.

**Ejecutar un cartucho.** Arranca el emulador, elige *Cartridge, Load cartridge...* (Ctrl+L) y luego *Console, Power ON* (Ctrl+P), o pasa el archivo en la línea de órdenes: `Vircon32 game.v32`. Por defecto solo está configurado el mando 1, en el teclado: las flechas para la cruceta, Z y X para B y A, A y S para Y y X, Q y W para L y R, Return para Start.

## Paso 2: v32cc

`v32cc` está alojado en [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). Es un programa en C sin dependencias, y compila un único programa, `v32cc`, más las bibliotecas de C que enlaza `--hosted` ([capítulo 15](15-the-c-library.es.md)). Hay tres formas de conseguirlo.

### Opción A: un zip de versión publicada

El flujo de publicación del proyecto genera un zip por sistema, llamado `v32cc-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi) y, cuando esas compilaciones opcionales salen bien, OpenBSD y Haiku, con un `SHA256SUMS.txt` para verificarlos. Coge el zip para tu sistema de la [página de Releases](https://github.com/wedge1020/v32cc/releases); si todavía no aparece ninguno, usa la opción B o C.

Cada zip se descomprime directamente en tu carpeta `v32tools`, la que contiene las DevTools oficiales, y todo lo que añade lleva el nombre de v32cc, de modo que convive con las demás herramientas de la comunidad sin tocarlas:

```text
v32tools/
    v32cc[.exe]
    include/v32cc/          headers: freestanding (stdint.h, ...), hosted/ (the C library), vircon32/ (the stock headers)
    library/v32cc/          libc.v32a  libc-std.v32a  libc-v32nix.v32a  libc-v32nix-std.v32a
    docs/v32cc/             the README, docs/*.md, and the man pages under man/man1 and man/man3
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32cc-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

En Windows, descomprímelo en `C:\Program Files\Vircon32\v32tools` (hace falta un terminal con privilegios elevados, o el Explorador, para escribir ahí). Después pon la carpeta en tu `PATH` ([Paso 5](#paso-5-pon-todo-en-tu-path)). En macOS, un programa descargado puede ser rechazado la primera vez; `xattr -d com.apple.quarantine v32cc` quita la marca.

Los zips de las demás herramientas de la comunidad (v32as, v32opt, v32lua, v32cxx) usan la misma estructura, así que descomprimirlos todos en una sola carpeta `v32tools` te deja una única carpeta que poner en tu `PATH`.

### Opción B: compilar desde el código fuente con make

```sh
git clone https://github.com/wedge1020/v32cc
cd v32cc
make                  # bin/v32cc y la biblioteca de C, bin/lib/libc*.v32a
make check            # la autoprueba rápida (necesita python3; ni consola ni herramientas oficiales)
bin/v32cc --version
```

La compilación de la herramienta y de sus cuatro bibliotecas tardó unos cinco segundos en la máquina usada para esta serie. `make` imprime cada orden que ejecuta; las últimas líneas son las bibliotecas, compiladas con el compilador que acabas de generar:

```text
$ make
...
cc -O2 -ffunction-sections -fdata-sections -std=c99 -Wall -Wextra ... -o bin/v32cc build/obj/util.o ...
bin/v32cc -c --hosted --null 0 -w libc/arena.c -o build/libc/enhanced/arena.v32o
...
bin/v32cc --archive -o bin/lib/libc-v32nix-std.v32a build/libc/standard/arena.v32o ...
$ bin/v32cc --version
v32cc 20270101-release
Vircon32 C compiler
```

`bin/v32cc` funciona donde está: encuentra `inc/` y `bin/lib/` junto a sí mismo ([más abajo](#dónde-encuentra-v32cc-sus-cabeceras-y-bibliotecas)), así que puedes usarlo desde el árbol de código fuente sin instalar nada. `make check` ejecuta la autoprueba del compilador (las etapas, los diagnósticos del enlazado, las indicaciones para el optimizador, los marcadores de depuración, las comprobaciones de compatibilidad con el oficial y las páginas de manual) y termina con:

```text
...
ok    const object, scalars and a const initialized from one: --stock-mode
ok    stock syntax (L b = {...}): --stock-mode
ok    the same, v32cc run as `compile`
ok    const object as an array size is an error (default)
ok    const object as an array size is an error (--stock-mode)
--- all passed
```

Los objetivos que le importan a un usuario (el comentario de cabecera del `Makefile` enumera el resto):

| Orden | Qué hace |
|---|---|
| `make` | compila `bin/v32cc` y la biblioteca de C (`bin/lib/libc*.v32a`: cuatro bibliotecas, consola desnuda y v32nix, cada una en la sintaxis mejorada y en la `--standard`) |
| `make compiler` / `make libc` | solo el compilador / solo las bibliotecas |
| `make check` | la autoprueba rápida: necesita `python3`, ni consola ni herramientas oficiales |
| `make install` | **por usuario**: el árbol bajo `~/.local/lib/v32cc` (`bin/v32cc`, `bin/lib/`, `inc/`), un enlace `~/bin/v32cc` hacia él, las páginas de manual en `~/.local/share/man` |
| `sudo make sysinstall` | **para todo el sistema**: `/usr/local/bin/v32cc`, cabeceras en `/usr/local/Vircon32/v32tools/include/v32cc`, bibliotecas en `/usr/local/Vircon32/v32tools/library/v32cc`, documentos en `/usr/local/share/doc/v32cc`, páginas de manual en `/usr/local/share/man` |
| `make uninstall` / `make sysuninstall` | quitan lo que puso la instalación correspondiente |
| `make man-install` | solo las páginas de manual |
| `make test`, `make realcheck` | las baterías de pruebas completas; necesitan el `assemble` oficial, el `vrun` de v32sim y, para `realcheck`, una copia de ComputerSoftware (consulta el README) |
| `make clean` | elimina `build/` y `bin/` |

Las variables que cambian dónde van las cosas, para `install` y `sysinstall`:

| Variable | Valor por defecto | Significado |
|---|---|---|
| `PREFIX` | `/usr/local` | la raíz de una instalación de sistema: el compilador va en `$(PREFIX)/bin` |
| `VROOT` | `$(PREFIX)/Vircon32/v32tools` | dónde van `include/v32cc/` y `library/v32cc/` |
| `MANDIR` | `$(PREFIX)/share/man` | dónde van las páginas de manual (`make install` usa `~/.local/share/man`) |
| `DESTDIR` | vacía | una raíz de preparación que se antepone a cada ruta instalada, para empaquetar |
| `DEST_LANG` | `en` | `en`, `es` o `fr`: el idioma de los documentos instalados y de las páginas de manual de la sección 1, con sus nombres habituales ([páginas de manual](#las-páginas-de-manual)) |

`make -n sysinstall PREFIX=/opt/v DESTDIR=/tmp/stage` muestra lo que hace una instalación preparada sin hacerlo (los pasos de compilación y después):

```text
install -d "/tmp/stage/opt/v/bin" "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc" "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc" ...
install -m 755 bin/v32cc "/tmp/stage/opt/v/bin/v32cc"
cp -R inc/. "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc/"
install -m 644 bin/lib/libc.v32a bin/lib/libc-std.v32a bin/lib/libc-v32nix.v32a bin/lib/libc-v32nix-std.v32a "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc/"
...
```

> [!NOTE]
> Los directorios de cabeceras y de bibliotecas se compilan dentro de `v32cc` como último recurso (`/usr/local/Vircon32/v32tools/include/v32cc` y `.../library/v32cc`). Si cambias `PREFIX` o `VROOT`, el `Makefile` lo detecta y vuelve a compilar el compilador, para que la copia instalada sepa dónde vive. Siempre busca primero junto a su propio ejecutable.

### Opción C: compilar desde el código fuente con CMake

CMake 3.13 o posterior compila el mismo programa e instala la misma estructura. Compila en un directorio propio, **no** en `./build`, que el `Makefile` usa para sus objetos:

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake          # --prefix DIR o -DCMAKE_INSTALL_PREFIX=DIR para elegir dónde
```

La configuración y la compilación tardan unos segundos. Instalado en un prefijo de pruebas (`cmake --install build-cmake --prefix /tmp/prefix`), da este árbol (documentos recortados):

```text
/tmp/prefix/bin/v32cc
/tmp/prefix/Vircon32/v32tools/include/v32cc/        float.h stdint.h ... hosted/ vircon32/  (video.h input.h audio.h ...)
/tmp/prefix/Vircon32/v32tools/library/v32cc/        libc.v32a libc-std.v32a libc-v32nix.v32a libc-v32nix-std.v32a
/tmp/prefix/share/man/man1/                         v32cc.1 v32cc1.1 v32cpp.1 v32ld.1
/tmp/prefix/share/man/man3/                         v32cc-libc.3 v32term.3 vircon32-video.3 ...
/tmp/prefix/share/man/es/man1/, fr/man1/            the Spanish and French pages
/tmp/prefix/share/doc/v32cc/                        README, USAGE (en, es, fr), design notes
```

Es la estructura de `make sysinstall`, con una diferencia: CMake instala las páginas de manual en español y francés *junto a* las inglesas, en `share/man/es` y `share/man/fr`, donde `man` las elige según tu idioma, mientras que `make sysinstall DEST_LANG=es` sustituye las páginas inglesas con los nombres habituales. `cmake --build build-cmake --target uninstall` elimina lo instalado, y `ctest --test-dir build-cmake` ejecuta las comprobaciones.

El compilador instalado así encuentra sus cabeceras por sí mismo; `-MD` muestra cuáles ha leído:

```sh
$ /tmp/prefix/bin/v32cc -MD t.c -o t.asm && cat t.d
t.asm: t.c /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

### Windows: compilar con MSYS2 y MinGW

Visual C++ no está soportado: v32cc necesita una cadena de herramientas al estilo de GCC o Clang con `<unistd.h>`, y CMake se detiene con un error que lo dice. Compila con MinGW-w64 de [MSYS2](https://www.msys2.org/), el entorno que usan las herramientas oficiales y las demás herramientas de la comunidad. En un terminal UCRT64 de MSYS2:

```sh
pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake
git clone https://github.com/wedge1020/v32cc && cd v32cc
cmake -S . -B build-cmake -G "MSYS Makefiles"
cmake --build build-cmake
cmake --install build-cmake
```

La compilación con CMake es la pensada para Windows: por defecto instala `v32cc.exe` en `C:\Program Files\Vircon32\v32tools`, con `include\v32cc\`, `library\v32cc\` y `docs\v32cc\` debajo, exactamente la estructura del zip publicado; y enlaza el entorno de ejecución de MinGW de forma estática, así que el `.exe` instalado no necesita DLL. Pasa `-DCMAKE_INSTALL_PREFIX=...` para instalarlo en otro sitio. Aun así, la vía más fácil en Windows es el zip publicado ([Opción A](#opción-a-un-zip-de-versión-publicada)).

### Dónde encuentra v32cc sus cabeceras y bibliotecas

v32cc no necesita ninguna variable de entorno ni ninguna opción para encontrar sus archivos: busca junto a su propio ejecutable (tras seguir los enlaces simbólicos) y después en los directorios compilados dentro al construirlo. Relativo al directorio `<dir>` que contiene el ejecutable:

| Se busca | en, por este orden |
|---|---|
| cabeceras | `<dir>/inc`, `<dir>/../inc`, el directorio de inclusión compilado dentro, `<dir>/../Vircon32/v32tools/include/v32cc`, `<dir>/include/v32cc` |
| lo mismo, con `--hosted` | cada uno de ellos seguido de `/hosted` (las cabeceras de la biblioteca de C, buscadas primero) |
| lo mismo, salvo con `--freestanding` | cada uno de ellos seguido de `/vircon32` (las cabeceras oficiales) |
| bibliotecas (`--hosted`) | `<dir>/lib`, `<dir>/../lib`, el directorio de bibliotecas compilado dentro, `<dir>/../Vircon32/v32tools/library/v32cc`, `<dir>/library/v32cc` |

Estas son las estructuras que producen las tres formas de instalar, y todas funcionan:

| Estructura | Compilador | Cabeceras | Biblioteca |
|---|---|---|---|
| en el árbol de código fuente (`make`) | `bin/v32cc` | `inc/` | `bin/lib/` |
| `make install` | `~/.local/lib/v32cc/bin/v32cc`, enlazado desde `~/bin/v32cc` | `~/.local/lib/v32cc/inc/` | `~/.local/lib/v32cc/bin/lib/` |
| `make sysinstall`, `cmake --install` (Unix) | `/usr/local/bin/v32cc` | `/usr/local/Vircon32/v32tools/include/v32cc/` | `/usr/local/Vircon32/v32tools/library/v32cc/` |
| zip publicado, instalación con CMake en Windows | `v32tools/v32cc[.exe]` | `v32tools/include/v32cc/` | `v32tools/library/v32cc/` |

En la línea de órdenes, `-I dir` añade un directorio al **principio** de la ruta de cabeceras, y `--nostdinc` elimina toda la lista (incluidas las cabeceras oficiales, así que un programa que incluya `video.h` deja de compilar). `--freestanding` deja fuera solo las cabeceras oficiales de `vircon32/` y las de la biblioteca de C. Las cabeceras oficiales están en la ruta por defecto, y por eso `#include "video.h"` funciona igual que con el compilador oficial.

Para ver qué se ha leído realmente, pide un archivo de dependencias: `-MD` escribe una regla de Make que enumera cada cabecera que abrió la compilación (y `-MMD` omite las del propio compilador):

```sh
$ v32cc -MD game.c -o obj/game.asm && cat obj/game.d
obj/game.asm: game.c /usr/local/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /usr/local/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

> [!NOTE]
> La opción `-v` solo nombra cada archivo fuente a medida que se compila (`compiling game.c`); no enumera los directorios de cabeceras. Usa `-MD` para eso.

Los archivos tienen que estar juntos. Si copias solo el binario `v32cc` a otro sitio, no encuentra nada:

```sh
$ cp bin/v32cc /tmp/moved/ && /tmp/moved/v32cc game.c -o game.asm
game.c:1:10: fatal error: cannot open include file "video.h"
v32cc: error: compilation terminated
```

En su lugar, copia la carpeta entera (el binario con sus `inc/` y `lib/`, o `include/v32cc/` y `library/v32cc/`), o instálalo.

## Paso 3: el ensamblador

`v32cc` escribe ensamblador, así que necesitas un ensamblador. Hay dos, y la elección se hace con una opción, una sola vez.

| | v32as (el predeterminado) | el `assemble` oficial |
|---|---|---|
| De dónde viene | comunidad, [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) | las DevTools oficiales |
| Opción de v32cc | ninguna | `--standard` |
| Sintaxis de ensamblador | **mejorada**: etiquetas `.local`, operandos `label+N` | **estándar**: solo lo que lee `assemble` |
| Resultado | el mismo programa: para el mismo C, el `.vbin` de ambos es idéntico byte a byte | |

**v32as** (el predeterminado) es el ensamblador del que trata la [serie de v32as](../v32as/README.es.md), y es el que usa esta serie. Sustituto directo de `assemble`, también lee lo que usa la salida predeterminada de v32cc, y puede escribir el mapa de depuración `-g` para `v32sim`. Instálalo desde su zip publicado, que se descomprime en la misma carpeta `v32tools`, o compílalo. Es un programa en C cuyo analizador léxico y sintáctico generan `flex` y `bison`, así que compilarlo desde el código fuente requiere esos dos:

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # bin/v32as y el enlazador bin/v32asld
make install          # ~/bin, las bibliotecas de macros en ~/share/v32as/lib, páginas de manual en ~/man
# o bien:  sudo make sysinstall    # lo mismo que make install PREFIX=/usr/local
```

`make install` acepta `PREFIX`, `DESTDIR` y `DEST_LANG` como el de v32cc, y `make uninstall` lo deshace; también funciona una compilación con CMake. La [serie de ensamblador](../v32as/02-installing.es.md#paso-2-v32as) recorre las opciones, los paquetes de Linux y macOS necesarios para compilar y los pasos de MSYS2; nada de eso es específico de v32cc.

**El `assemble` oficial** necesita la sintaxis oficial, que es un lenguaje más pequeño: sin `--standard` se detiene en la primera construcción mejorada. Pídesela a v32cc:

```sh
v32cc --standard game.c -o game.asm        # o --asm-syntax=standard
assemble game.asm -o game.vbin
```

Los scripts de compilación generados siguen la misma regla, y aquí es donde se elige por ellos. El script ejecuta `v32as` salvo que se le indique otra cosa:

- **`--assembler=CMD`** nombra el ensamblador que ejecutan los scripts, y lo mismo hace la variable de entorno **`V32CC_ASSEMBLER`** (gana la opción). El valor por defecto es `v32as`. El nombre va en `Make.sh` y `Make.bat` como el programa cuya presencia se comprueba y al que se llama.
- **`--standard`** va en la línea de compilación del script y decide en qué sintaxis se escribe el ensamblador. Con el ensamblador predeterminado, el script ejecuta entonces `v32as -c --standard`, así que el propio `v32as` comprueba que no se use nada más que la sintaxis oficial.

Las dos son independientes, y necesitas ambas para usar el ensamblador oficial: `--assembler=assemble --standard`. Solo con `--assembler=assemble`, el script ejecutaría `assemble` sobre sintaxis mejorada y fallaría, así que v32cc avisa al escribir el script (`$V32CC_ASSEMBLER` con valor `assemble` hace lo mismo):

```text
v32cc: warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax v32cc writes by default: add --standard (or use v32as) [-Wbuild-script]
```

Con ambas opciones no dice nada ([Solución de problemas](#solución-de-problemas)):

```sh
$ v32cc --standard game.c -o obj/game.asm --rom-xml obj/game.xml --assembler=assemble
$ grep -n 'assemble\|game\.c' Make.sh
23:need_tool assemble
47:"$V32CC" --standard game.c -o obj/game.asm --rom-xml obj/game.xml --no-build-scripts || abort_build
55:assemble  obj/game.asm -o obj/game.vbin || abort_build
57:    assemble  obj/gameOpt.asm -o obj/gameOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
```

El capítulo [4](04-the-build-pipeline.es.md) recorre `Make.sh` línea a línea, y qué hace el gemelo optimizado con cada ensamblador.

## Paso 4: herramientas opcionales

**v32sim, el simulador y depurador** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modelo de la máquina en modo texto que ejecuta un cartucho sin ventana, puede avanzar paso a paso, poner puntos de ruptura (en líneas de C, cuando compilas con `-g`), pulsar botones desde un script y hacer **capturas de pantalla**. Todas las capturas de esta serie se hicieron con él. Se ejecuta sin interfaz (`-r -x --max-frames=N`) con entrada de mando programada y capturas, que es como esta serie comprueba que sus programas hacen lo que dice el texto. Compílalo con `make` e instálalo con `make install` o `sudo make sysinstall`; la [serie de ensamblador](../v32as/02-installing.es.md#paso-3-herramientas-opcionales) tiene los detalles. Para la BIOS, sin ninguna opción, busca en `$V32BIOS`, después en `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` (donde la deja el paquete oficial del Emulator) y después en su propio sustituto incluido.

**v32opt, el optimizador de ensamblador** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). El `Make.sh` generado lo usa automáticamente cuando está en tu `PATH`, y construye un gemelo optimizado del cartucho junto al normal; sin él, una nota lo indica y solo se construye el cartucho normal:

```text
note: v32opt not used -- skipping the optimized (Opt) build
```

Compílalo de la misma forma (`make`, `make install`), o coge su zip publicado. El capítulo [18](18-advanced-features.es.md) explica cuándo fiarse de él.

**MEDIAtoVIRCON, el conversor de medios** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un compañero de la comunidad para `png2vircon` y `wav2vircon` que acepta otros formatos: JPEG, GIF, BMP, TGA, WebP y más a `.vtex`; MP3, Ogg, FLAC y más a `.vsnd`. Los scripts de compilación generados lo llaman para esos archivos ([capítulo 4](04-the-build-pipeline.es.md#otros-formatos-de-medios-mediatovircon)). Necesita un compilador de C, `pkg-config` y FFmpeg 5.1 o posterior con sus archivos de desarrollo; en Debian y Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (su README enumera los paquetes para otros sistemas, y una compilación con CMake).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # genera bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  o bien:  sudo make sysinstall   (/usr/local)
```

Todos los recursos de esta serie son PNG y WAV, así que puedes saltártelo.

Las otras herramientas de la familia son [v32lua](../v32lua/README.es.md) y [v32cxx](../v32cxx/README.es.md); no las necesitas para esta serie, aunque v32cxx escribe C que compila v32cc.

### El metaproyecto v32tools

Compilar e instalar siete u ocho herramientas una a una se vuelve tedioso. **v32tools** (`github.com/wedge1020/v32tools`) es un metarrepositorio que lo hace todo junto. No contiene el código de las herramientas: **las descarga** en `tools/` (como submódulos de git donde v32tools los tiene registrados, como clones normales en los demás casos), y te da un único sitio para compilar, probar, instalar y desinstalar cualquier selección de ellas, en Linux, BSD, macOS y Windows (MSYS2/MinGW), mediante un `Makefile` o CMake. Las herramientas que conoce están en un único manifiesto, `tools.list`, en orden de compilación:

| Herramienta | Qué es | Necesita, para compilar |
|---|---|---|
| `v32as` | ensamblador y enlazador | compilador de C, flex, bison |
| `v32opt` | optimizador de ensamblador | compilador de C |
| `v32sim` | depurador y simulador en modo texto | compilador de C, flex, bison, readline |
| `v32cc` | compilador de C y biblioteca de C | compilador de C |
| `v32lua` | traductor de un subconjunto de Lua | compilador de C |
| `v32cxx` | transpilador de un subconjunto de C++ (`v32c++`, `v32c`) | compilador de C |
| `v32io` | las bibliotecas v32io / v32dev, manuales, demos | nada |
| `MEDIAtoVIRCON` | conversor de medios (imágenes y sonidos a `.vtex` / `.vsnd`) | compilador de C, pkg-config, FFmpeg |

Una sesión típica, según el README del proyecto:

```sh
git clone <the v32tools repository> v32tools && cd v32tools
make bootstrap            # descarga cada herramienta de tools.list: git submodule init, o git clone
make doctor               # ¿qué falta en esta máquina?
make build                # compilarlo todo
make test                 # ejecutar los objetivos de prueba de cada herramienta
make install              # instalación por usuario  (~/bin, ...)
sudo make sysinstall      # o para todo el sistema (/usr/local)
```

`make doctor` es el primer paso útil: informa de qué programas de la máquina (`cc`, `make`, `cmake`, `git`, `bison`, `flex`, `m4`, `python3`, `unzip`) existen y, para cada herramienta, qué falta. Si tu máquina no tiene `flex`, v32tools compila la copia que incluye (lo que requiere `m4`) sin tocar el sistema. Las herramientas se seleccionan por nombre:

```sh
make build TOOLS="v32as v32opt v32cc v32sim"      # solo estas
make v32cc                                          # una herramienta
make v32cc-sysinstall                               # un paso de una herramienta
make build SKIP=v32io                               # todas menos una
cmake -S . -B build && cmake --build build --target v32t-build      # lo mismo con CMake
```

Los pasos son `build`, `test`, `clean`, `install` (por usuario), `uninstall`, `sysinstall` (para todo el sistema, `/usr/local` salvo que `PREFIX` diga otra cosa) y `sysuninstall`. `PREFIX`, `DESTDIR`, `DEST_LANG` y similares llegan a cada herramienta a través del entorno. Cada herramienta conserva su propio sistema de compilación; v32tools solo los dirige, de uno en uno, en el orden de `tools.list`, deteniéndose en el primer fallo (`make -k` sigue adelante). Los documentos del propio metaproyecto son la referencia: `docs/USAGE.md` (cada objetivo y variable, y dónde se instala cada herramienta), `docs/PLATFORMS.md` (requisitos previos por sistema) y `docs/DESIGN.md`.

También incluye un parche, `patches/devtools-no-sdl2.diff`, que compila las DevTools oficiales sin la dependencia de SDL2 (en realidad solo la usaba `wav2vircon`), de modo que todas las herramientas oficiales se compilan con un compilador de C++17, CMake y libpng.

> [!TIP]
> Si quieres toda la cadena de herramientas con el menor esfuerzo, este es el camino: `make doctor`, `make build`, `sudo make sysinstall`, y entonces la única entrada de `PATH` que necesitas es la de las DevTools oficiales.

## Paso 5: pon todo en tu PATH

Un programa se encuentra cuando su carpeta está en tu `PATH`. Necesitas las carpetas que contienen `v32cc`, `v32as`, las Dev Tools (`packrom`, `png2vircon`, `wav2vircon`, y `assemble` si lo usas) y, opcionalmente, el resto. Una instalación de sistema (`sysinstall`) pone los programas en `/usr/local/bin`, que ya está en el `PATH`; un `make install` por usuario los enlaza desde `~/bin`, que muchos sistemas añaden al `PATH` cuando la carpeta existe.

**Linux y macOS.** Añade una línea al archivo de arranque de tu shell (`~/.bashrc` o `~/.profile` para bash, `~/.zshrc` para zsh, el predeterminado en macOS) y abre un terminal nuevo:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Usa las carpetas donde hayas puesto realmente las cosas.

**Windows.** *Start*, busca *Edit the system environment variables*, *Environment Variables*, selecciona `Path` en *User variables*, *Edit*, *New*, y añade `C:\Program Files\Vircon32\DevTools` y `C:\Program Files\Vircon32\v32tools`. Después abre un terminal **nuevo**: los programas en ejecución no ven el cambio. Solo para una sesión, en el Símbolo del sistema: `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Prefiere el cuadro de diálogo a `setx PATH ...`: `setx` puede recortar en silencio un `PATH` largo.

> [!NOTE]
> Una entrada que falta en el `PATH` es la razón más habitual de que falle una primera compilación. Los scripts de compilación comprueban cada herramienta antes de empezar y dicen cuál falta ([Solución de problemas](#solución-de-problemas)).

## Las páginas de manual

Todas las opciones de v32cc están en su página de manual, que es la referencia a partir de la cual enseña esta serie. Las páginas se instalan con la herramienta (`make install`, `make sysinstall`, `cmake --install`), y lo que se instala es:

| Páginas | Sección | Qué |
|---|---|---|
| `v32cc`, `v32cpp`, `v32cc1`, `v32ld` | 1 | el compilador, y sus tres etapas como programas separados |
| `v32cc-libc`, `v32term`, `v32card`, `v32-stdio`, `v32-curses`, `v32-heap`, `v32-arena`, `v32-main`, `v32-yield` | 3 | la biblioteca de C |
| `vircon32-video`, `-audio`, `-input`, `-time`, `-memcard`, `-misc`, `-math`, `-string` | 3 | las cabeceras oficiales, función a función |

Para leer una sin instalar, desde el árbol de código fuente o desde un zip publicado descomprimido:

```sh
man -l man/man1/v32cc.1                       # en el árbol de código fuente
man -l docs/v32cc/man/man1/v32cc.1            # en un zip publicado descomprimido (bajo v32tools/)
```

Para leerlas por nombre, pon la carpeta en tu `MANPATH`; para un zip, es la carpeta que contiene `man1` y `man3`:

```sh
export MANPATH="$MANPATH:/usr/local/Vircon32/v32tools/docs/v32cc/man"
man v32cc
man vircon32-video            # select_texture, define_region, draw_region_at, print_at, ...
```

(Cuando `MANPATH` está vacía, `man` usa solo tus propias carpetas; empiézala con dos puntos al final, `MANPATH="/your/folder:"`, para conservar también las páginas del sistema.)

**Español y francés.** Las páginas de la sección 1, el README y la guía de usuario (`docs/USAGE.md`) también existen en español y en francés, en `man/es/man1` y `man/fr/man1` del árbol de código fuente y en las carpetas `es/` y `fr/` de un zip publicado. Lee una con `man -l man/es/man1/v32cc.1`, o instálalas con los nombres habituales mediante `DEST_LANG`:

```sh
sudo make sysinstall DEST_LANG=es            # las páginas y documentos en español sustituyen a los ingleses
sudo make sysinstall DEST_LANG=fr
```

Una instalación con CMake, en cambio, las pone en `share/man/es` y `share/man/fr`, junto a las páginas inglesas. Las páginas de la biblioteca (sección 3) y los documentos de diseño están solo en inglés, así que lo que no tiene traducción se instala en inglés.

## Comprueba tu instalación

Ejecuta esto en un terminal **nuevo**. Cada comprobación debería salir bien.

1. **v32cc se ejecuta.**

   ```sh
   $ v32cc --version
   v32cc 20270101-release
   Vircon32 C compiler
   ```

   Tu versión puede ser más reciente que la `20261224-dev` que describe esta serie.

2. **El ensamblador se ejecuta.**

   ```sh
   $ v32as --version
   v32as 20270101-release
   ```

   Si usas el ensamblador oficial, `assemble --version` imprime `assemble v26.11.05`.

3. **El empaquetador y los conversores están en el PATH.**

   ```sh
   # Linux, macOS
   for t in v32cc v32as packrom png2vircon wav2vircon assemble v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32cc v32as packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32cc
   ok       v32as
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       assemble
   ok       v32opt
   ok       v32sim
   ```

   `v32cc`, `v32as` (o `assemble`), `packrom`, `png2vircon` y `wav2vircon` son obligatorios; `v32opt` y `v32sim` son opcionales. Las herramientas oficiales informan de su versión:

   ```sh
   $ packrom --version
   packrom v26.11.05
   Vircon32 ROM packer by Javier Carracedo
   $ png2vircon --version
   png2vircon v26.11.05
   Vircon32 PNG file importer by Javier Carracedo
   ```

4. **Se encuentran las cabeceras.** En una carpeta de pruebas vacía, escribe un programa de 10 líneas, `check.c`:

   ```c
   #include "video.h"
   #include "time.h"
   int main( void )
   {
       while( 1 ) {
           clear_screen( color_blue );
           print_at( 100, 100, "v32cc works" );
           end_frame();
       }
   }
   ```

   ```sh
   $ v32cc check.c -o obj/check.asm && echo compiled
   compiled
   ```

   `compiled`, y nada más, cuando todo va bien. `cannot open include file "video.h"` significa que v32cc no encuentra sus cabeceras ([más arriba](#dónde-encuentra-v32cc-sus-cabeceras-y-bibliotecas)).

5. **Toda la cadena funciona.** Añade `--rom-xml`, que además escribe los scripts de compilación, y ejecuta el script:

   ```sh
   $ v32cc check.c -o obj/check.asm --rom-xml obj/check.xml
   $ ls
   Make.bat  Make.sh  check.c  obj
   $ ./Make.sh

   Compile the C code
   --------------------------

   Assemble the ASM code
   --------------------------

   Pack the ROM
   --------------------------

   BUILD SUCCESSFUL
   $ ls -l bin
   -rw-r--r-- 1 me me 828 Dec  5 11:55 check.v32
   -rw-r--r-- 1 me me 636 Dec  5 11:55 checkOpt.v32
   ```

   `bin/check.v32` es el cartucho. `bin/checkOpt.v32` es su gemelo optimizado, que solo aparece cuando `v32opt` está en el `PATH`. La definición de la ROM a partir de la cual empaquetó el script, `obj/check.xml`, es la que escribió el compilador (un programa sin `#texture` ni `#sound` tiene listas vacías, pero `packrom` exige que estén):

   ```xml
   <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
   <rom-definition version="1.0">
       <rom type="cartridge" title="check" version="1.0" />
       <binary path="check.vbin" />
       <textures>
       </textures>
       <sounds>
       </sounds>
   </rom-definition>
   ```

6. **Se ejecuta.** Carga `bin/check.v32` en el emulador (`Vircon32 bin/check.v32`): tras el logotipo de la BIOS, una pantalla azul con el texto arriba a la izquierda. Sin ventana, v32sim lo ejecuta sin interfaz y escribe una captura del fotograma 30 del cartucho (`--max-frames` cuenta desde el encendido, incluido el logotipo de la BIOS, y `-B` nombra la BIOS):

   ```sh
   $ BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32
   $ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/check.v32 </dev/null
   [screenshot] frame 30: wrote shot-30.png
   ```

   ![El cartucho de prueba: una pantalla azul con el texto v32cc works cerca de la esquina superior izquierda](images/ch02-verify.png)

Si las seis comprobaciones salen bien, la cadena de herramientas está completa. El capítulo [3](03-hello-world.es.md) es donde construyes un primer programa a propósito, herramienta a herramienta.

## Solución de problemas

Cada mensaje de aquí se provocó a propósito y se copió de una ejecución real.

| Síntoma | Causa y solución |
|---|---|
| `v32cc: command not found` | La carpeta que lo contiene no está en el `PATH`, o el terminal se abrió antes de cambiarlo. Abre un terminal nuevo; compruébalo con `echo $PATH` (`echo %PATH%` en Windows). |
| `ERROR: v32as is needed to build, but was not found in PATH`, y luego `BUILD FAILED` | `Make.sh` comprueba primero sus herramientas: `v32cc`, el ensamblador, `packrom` y un conversor cuando el programa tiene texturas o sonidos (`png2vircon` / `wav2vircon`, con MEDIAtoVIRCON como sustituto). La que se nombra falta o no está en el `PATH` ([Paso 5](#paso-5-pon-todo-en-tu-path)). El mismo mensaje nombra `png2vircon` o `packrom` cuando son esos los que faltan. |
| `ERROR: nosuchasm is needed to build, ...` | El ensamblador nombrado por `--assembler` o por `$V32CC_ASSEMBLER` no está instalado ([Paso 3](#paso-3-el-ensamblador)). Elimina la variable para volver a `v32as`. |
| `note: v32opt not used -- skipping the optimized (Opt) build` | No es un error: `v32opt` es opcional, y solo se construye `bin/NAME.v32`. Instálalo ([Paso 4](#paso-4-herramientas-opcionales)) para obtener también `bin/NAMEOpt.v32`. |
| `obj/t.asm:12: lexer error: character '.' is not a valid identifier start`, `assemble: error: assembly terminated` | El `assemble` oficial se encontró con sintaxis mejorada (una etiqueta `.local`). Compila con `--standard`, o ensambla con `v32as` ([Paso 3](#paso-3-el-ensamblador)). |
| `warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax ... [-Wbuild-script]`, y el mismo error del analizador léxico desde `Make.sh` si lo ignoras | `--assembler` solo cambia qué programa ejecuta el script; la sintaxis es una elección aparte. Da las dos: `--assembler=assemble --standard`. |
| `h.c:1:10: fatal error: cannot open include file "nothere.h"`, `v32cc: error: compilation terminated` | La inclusión no está en la ruta de búsqueda. Para tus propias cabeceras, añade la carpeta con `-I dir` (o incluye con una ruta relativa al archivo, `"inc/mine.h"`). Sin `-I`, `"mine.h"` se busca junto al archivo que lo incluye y después en los directorios del propio compilador. |
| el mismo mensaje para una cabecera oficial (`video.h`) | v32cc no encuentra sus propias cabeceras. O bien `--nostdinc` o `--freestanding` está en la orden, o el binario se movió lejos de su carpeta `inc/` (o `include/v32cc/`). Quita la opción, copia la carpeta entera o instálalo ([dónde encuentra v32cc sus cabeceras](#dónde-encuentra-v32cc-sus-cabeceras-y-bibliotecas)). |
| `v32cc: error: --hosted needs libc.v32a in lib/ or library/v32cc/ next to the compiler (in the source tree: `make libc`)` | Faltan las bibliotecas de C. Un `make` normal las compila; una copia solo del binario no las tiene. Mantén `lib/` (o `library/v32cc/`) junto al compilador. |
| `v32cc: error: cannot open input file "check.c"` desde `Make.sh` | El script se ejecutó desde otra carpeta. Ejecútalo desde su propio directorio (haz `cd` ahí primero): las rutas que contiene son relativas. |
| `png2vircon: error: cannot open input file "nofile.png"` | La ruta de un `#texture` se busca de forma relativa al archivo que lo nombra y después en los directorios de `-I`, y la imagen no está ahí. Corrige la ruta. v32cc solo comprueba la imagen cuando el script ejecuta el conversor. |
| `Permission denied` al ejecutar `./Make.sh` | Se perdió el bit de ejecución (un zip, otro sistema de archivos). Ejecuta `chmod +x Make.sh`, o `bash Make.sh`. |
| `ex.c:5:19: fatal error: character '?' is not a valid identifier start`, y luego `compile: error: compilation terminated` | El mensaje es del `compile` **oficial**, no de v32cc: lo ejecutaste tú, o un script, sobre un programa que usa C estándar (aquí `?:`). Usa `v32cc`, o haz que v32cc sea el `compile` de tu `PATH` ([capítulo 16](16-replacing-the-stock-compiler.es.md)). |
| `ex3.c:1:9: error: in this compiler, function "main" cannot return any value` | La misma causa: el compilador oficial quiere `void main`. v32cc acepta `int main`. |
| `warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]` | Un aviso, no un error: `long long` es de 32 bits aquí. Usa `int`, o siléncialo con `-Wno-long-long` una vez que sepas lo que haces ([capítulo 5](05-c-on-vircon32.es.md)). |
| `make` falla al compilar v32cc | Necesitas un compilador de C99 y GNU `make` (en los BSD, `gmake`). No hacen falta `flex` ni `bison`. |
| CMake se detiene con un mensaje sobre `<unistd.h>` o MSVC | Visual C++ no está soportado: usa MinGW-w64 de MSYS2 ([más arriba](#windows-compilar-con-msys2-y-mingw)). |
| El emulador no puede cargar el cartucho o la BIOS | Pasa un `.v32` (no un `.vbin` ni un `.asm`), y comprueba que el ajuste de BIOS del emulador apunta a `StandardBios.v32`. |

Si te encuentras con algo que esta tabla no cubre, vuelve a ejecutar la orden que falla con `-v` (que nombra cada archivo a medida que se compila) y abre una incidencia en el [repositorio de v32cc](https://github.com/wedge1020/v32cc/issues) con la salida y el programa más pequeño que lo muestre.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hola, mundo](03-hello-world.es.md) →

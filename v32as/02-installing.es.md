[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo deja una cadena de herramientas funcionando en tu ordenador: las Dev Tools y el emulador oficiales de Vircon32, el propio `v32as` y los extras opcionales (`v32opt`, `v32sim`). Termina con una lista de comprobación que demuestra que todo está en su sitio y una sección de solución de problemas.

No necesitas instalar nada para probar la serie: el IDE de [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) ya trae las herramientas, y [Seguir los tutoriales en el IDE de v32emu](../v32emu-ide.es.md) explica qué cambia. Este capítulo es para compilar en tu propio ordenador.

La instalación es la parte menos portable de cualquier tutorial, así que este capítulo deja claro qué se ha verificado. Las páginas de versiones y los nombres de los paquetes se contrastaron con las páginas web en vivo; los comandos de `v32as`, `v32opt`, `v32sim` y los pasos de verificación se ejecutaron en Linux. Donde no he podido ejecutar o comprobar algo (macOS, Windows, BSD, los instaladores oficiales), el texto lo dice con palabras como "no probado". Tómalo como punto de partida, no como una promesa.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas y el emulador oficiales de Vircon32](#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32)
- [Paso 2: v32as](#paso-2-v32as)
  - [Opción A: un zip de una versión publicada](#opción-a-un-zip-de-una-versión-publicada)
  - [Opción B: compilar desde el código fuente con make](#opción-b-compilar-desde-el-código-fuente-con-make)
  - [Opción C: compilar desde el código fuente con CMake](#opción-c-compilar-desde-el-código-fuente-con-cmake)
  - [Linux: paquetes para la compilación](#linux-paquetes-para-la-compilación)
  - [macOS: flex y un bison más reciente](#macos-flex-y-un-bison-más-reciente)
  - [Windows: compilar con MSYS2 y MinGW](#windows-compilar-con-msys2-y-mingw)
  - [BSD y otros sistemas](#bsd-y-otros-sistemas)
  - [Dónde encuentra v32as sus bibliotecas de macros](#dónde-encuentra-v32as-sus-bibliotecas-de-macros)
- [Paso 3: herramientas opcionales](#paso-3-herramientas-opcionales)
- [Paso 4: pon todo en tu PATH](#paso-4-pon-todo-en-tu-path)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Se necesita para | ¿Obligatoria? |
|---|---|---|
| **`v32as`** | pasar de ensamblador a `.vbin`, la definición de ROM y los scripts de compilación | sí |
| **`packrom`** | empaquetar el cartucho (Dev Tools oficiales) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (Dev Tools oficiales) | si el cartucho tiene texturas o sonidos, así que en la práctica sí |
| **Un emulador de Vircon32** | ejecutar el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para las pruebas |
| **`v32opt`** | un gemelo optimizado de tu cartucho | opcional |
| **`MEDIAtoVIRCON`** | convertir imágenes y sonidos en otros formatos (comunidad) | solo para texturas y sonidos que no sean PNG o WAV |
| **`v32sim`** | depurador en modo texto y ejecutor sin ventana con capturas de pantalla | opcional, muy útil |
| **`assemble`** | el ensamblador oficial, al que sustituye `v32as` | no (útil para comparar) |

**No** necesitas un compilador de C, `flex` ni `bison` para *usar* `v32as` desde un zip de una versión publicada. Solo los necesitas para compilarlo desde el código fuente.

> [!NOTE]
> Por convención, las herramientas de la comunidad (`v32as`, `v32opt`, `v32sim`, `v32lua`, ...) se instalan en una carpeta llamada `v32tools`, junto a la carpeta oficial `DevTools`: `/usr/local/Vircon32/v32tools` en Linux y macOS, `C:\Program Files\Vircon32\v32tools` en Windows. Este capítulo sigue esa convención, pero nada la exige: todas las herramientas funcionan también desde cualquier carpeta de tu `PATH`.

## Paso 1: las herramientas y el emulador oficiales de Vircon32

El software oficial procede de las [versiones de ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) del proyecto Vircon32. La página principal del proyecto es [vircon32.com](http://www.vircon32.com/). La versión oficial actual de las Dev Tools es la **v26.11.05** (etiqueta `devtools-v26.11.05`): las herramientas de compilación de línea de comandos, entre ellas `assemble`, `compile`, `packrom`, `png2vircon`, `wav2vircon`, `tiled2vircon`, `joinpngs` y las herramientas "inversas" (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`). El **Emulator** de escritorio tiene sus propias versiones y necesita OpenGL Core 3.0 u OpenGL ES 2/3.

> [!NOTE]
> Cuando se consultó la lista de versiones para esta serie, todavía mostraba Dev Tools v26.04.24 como la entrada más reciente y Emulator v26.2.18 como el emulador más reciente; los mantenedores confirman que la v26.11.05 está publicada (etiquetas `devtools-v26.11.05` y `emulator-v26.11.05`), y el código fuente desde el que compilé informa de 26.11.05 para ambos. Consulta tú mismo la lista para ver qué es lo actual.

Los archivos de las versiones v26.11.05, tal como los enumeran las páginas de las etiquetas (las Dev Tools y el Emulator siguen el mismo patrón; se muestran con las Dev Tools):

| Plataforma | Archivo |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` tiene las mismas seis terminaciones). Las versiones anteriores usaban otros nombres (`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip`, etc.), y los nombres cambian entre versiones, así que si la página no coincide con esta tabla, toma de la página el archivo para tu sistema. La [serie de Lua](../v32lua/02-installing.es.md#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador) enumera los mismos nombres.

Las notas de la versión (las de la v26.04.24 lo dicen explícitamente; de la página de la v26.11.05 solo se leyó un resumen) indican que hay que **instalar primero el emulador** (trae las dependencias que también necesitan las Dev Tools) y luego las Dev Tools.

Los pasos de instalación de las notas son:

- **Windows**: extrae el ZIP en cualquier carpeta; los archivos DLL necesarios están incluidos.
- **Linux**: instala el paquete DEB (familia Debian) con `sudo dpkg -i <package>` y luego `sudo apt-get install -f` para obtener las dependencias. Las notas también mencionan un paquete RPM y `sudo yum localinstall <package>`, pero los archivos de la v26.11.05 de arriba son solo paquetes DEB; en un sistema de la familia Red Hat, o en cualquier sistema sin DEB, compila desde el código fuente (ver más abajo). No probado aquí.
- **macOS**: extrae el archivo en una carpeta en la que tengas permiso de escritura y luego instala las dependencias con Homebrew: `brew install SDL2` y `brew install libpng` (los comandos son los de las notas de la versión; los nombres de las fórmulas no se comprobaron en formulae.brew.sh para esta serie). No probado en macOS.
- **Raspberry Pi 4**: igual que Linux, familia Debian (las notas de las versiones anteriores añaden que las Raspberry Pi más antiguas no están soportadas).
- Las Dev Tools son herramientas de línea de comandos. **Añade su carpeta a tu `PATH`**, para que los scripts puedan encontrar `assemble`, `packrom` y las demás ([Paso 4](#paso-4-pon-todo-en-tu-path)).

Las páginas de versiones se leyeron, pero los paquetes no se descargaron ni se instalaron para esta serie, así que su contenido no está verificado.

Las ubicaciones de instalación habituales, que también buscan las herramientas de la comunidad, son `/usr/local/Vircon32/DevTools` y `/usr/local/Vircon32/Emulator` en Linux y macOS, y `C:\Program Files\Vircon32\DevTools` y `...\Emulator` en Windows. (Para Linux, esto sale de leer el script de CMake oficial, que instala en `Vircon32/DevTools` bajo `/usr/local`; no instalé el `.deb`). El programa del emulador se llama `Vircon32` (`Vircon32.exe` en Windows), y el paquete del emulador incluye la BIOS de Vircon32, `StandardBios.v32`.

**Compilar las herramientas oficiales desde el código fuente.** Si no hay paquete para tu sistema, el mismo repositorio contiene el código fuente, una base de código en C++ que se compila con CMake y necesita SDL2, OpenGL y libpng (el emulador) y, para las Dev Tools, solo un compilador de C++. El [Readme](https://github.com/vircon32/ComputerSoftware) del repositorio da la receta: crea una carpeta de compilación, ejecuta `cmake ..` (en Windows con MSYS2 y MinGW: `cmake -G 'MSYS Makefiles' ..`), `make` y luego `cmake --install .`. Las herramientas usadas para escribir esta serie se compilaron así a partir del código fuente de noviembre de 2026 (versión 26.11.05, la versión actual de las Dev Tools). No compilé el emulador, porque necesita una pantalla.

**Ejecutar un cartucho.** Inicia el emulador, elige *Cartridge, Load cartridge...* (Ctrl+L) y luego *Console, Power ON* (Ctrl+P). Pasar el cartucho en la línea de comandos (`Vircon32 game.v32`) lo carga y enciende la consola. Por defecto solo está configurado el mando 1, en el teclado: las flechas son la cruceta, Z y X son B y A, A y S son Y y X, Q y W son L y R, y Return es Start. (Esto sale del texto de ayuda integrado del emulador en el código fuente; aquí no pude ejecutar el emulador).

> [!NOTE]
> El capítulo [3](03-hello-world.es.md#ejecútalo) explica cómo ejecutar el primer cartucho tanto en el emulador oficial como, como alternativa que no necesita ventana, en `v32sim`.

## Paso 2: v32as

`v32as` está alojado en [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as). Es un programa en C: el analizador léxico lo genera `flex` y el analizador sintáctico `bison`, y el programa también compila `v32asld`, el enlazador (capítulo [16](16-advanced-features.es.md#archivos-objeto-y-el-enlazador)).

### Opción A: un zip de una versión publicada

El proyecto v32as está preparado para generar un zip por sistema, llamado `v32as-<version>-<os>-<arch>.zip`: Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi armv7 y armv8), y OpenBSD y Haiku cuando esas compilaciones tienen éxito. **En el momento de escribir esto, la [página de versiones](https://github.com/wedge1020/v32as/releases) no muestra ninguna versión**, así que si no encuentras nada allí, usa la opción B o la C. Cuando la haya, la estructura de cada zip reproduce la estructura de instalación de Windows:

```text
v32as  v32asld                  (v32as.exe, v32asld.exe on Windows)
include/v32as/v32as.inc         the %include libraries
include/v32as/control.inc
docs/v32as/README.md            with CHANGES.md, LICENSE, docs/*.md
docs/v32as/man/man1 man3 man7   the manual pages
```

Descomprímelo donde quieras, **manteniendo juntos el programa y su carpeta `include/`**: `v32as` busca `include/v32as/` junto a sí mismo ([más abajo](#dónde-encuentra-v32as-sus-bibliotecas-de-macros)). Un buen sitio es la carpeta compartida de herramientas:

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32as-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

En Windows, descomprímelo en `C:\Program Files\Vircon32\v32tools` (para escribir ahí hace falta una consola con privilegios elevados o el Explorador), o en cualquier otro sitio. Luego pon la carpeta en tu `PATH` ([Paso 4](#paso-4-pon-todo-en-tu-path)). Para leer las páginas de manual desde el árbol descomprimido, apunta `MANPATH` a `docs/v32as/man`.

> [!NOTE]
> En **macOS**, un programa descargado puede ser rechazado la primera vez ("cannot be opened because the developer cannot be verified"). `xattr -d com.apple.quarantine v32as v32asld` elimina el indicador de cuarentena (o apruébalo en System Settings, Privacy and Security). No probado en macOS.

### Opción B: compilar desde el código fuente con make

Necesitas un compilador de C (`gcc` o `clang`), GNU `make`, **`flex` y `bison`**. GNU `readline` se usa para la edición de línea en el modo interactivo (`-i`) cuando se encuentran sus archivos de desarrollo; sin él todo funciona, simplemente `-i` no tiene historial ni teclas de cursor (`make READLINE=0` fuerza esa opción).

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # escribe bin/v32as y bin/v32asld
make test             # opcional: las pruebas de regresión
bin/v32as --version
```

```text
v32as 20261224-dev
```

Instálalo con uno de estos:

| Comando | Qué hace |
|---|---|
| `make install` | instalación en el directorio personal: `v32as` y `v32asld` en `~/bin`, las bibliotecas de macros en `~/share/v32as/lib`, las páginas de manual y los documentos bajo tu directorio personal |
| `sudo make sysinstall` | lo mismo que `make install PREFIX=/usr/local` |
| `make install PREFIX=/opt/vircon32` | cualquier otro prefijo: `PREFIX/bin`, `PREFIX/share/v32as/lib`, `PREFIX/share/man`, `PREFIX/share/doc/v32as` |
| `make install DESTDIR=/tmp/stage` | prepara el árbol en otro lugar, para empaquetar |
| `sudo make sysinstall DEST_LANG=es` | instala los documentos y las páginas de manual en español (`es`) o francés (`fr`) en lugar de en inglés |
| `sudo make uninstall` | elimina lo instalado (mismos `PREFIX` y `DESTDIR`) |

Ejecuté `make install PREFIX=/tmp/prefix` sobre una copia del código fuente y obtuve exactamente este árbol (el analizador léxico generado ya estaba en la copia, ya que `flex` no está instalado en mi máquina; consulta la nota de abajo):

```text
/tmp/prefix/bin/v32as
/tmp/prefix/bin/v32asld
/tmp/prefix/share/doc/v32as/...            (README.md, CHANGES.md, docs/*.md)
/tmp/prefix/share/man/man1/v32as.1, v32asld.1
/tmp/prefix/share/man/man3/v32as-control.3, v32as-inc.3
/tmp/prefix/share/man/man7/v32as-language.7
/tmp/prefix/share/v32as/lib/control.inc, v32as.inc
```

El directorio de las bibliotecas de macros queda compilado dentro de `v32as`, así que `%include <v32as.inc>` funciona dondequiera que lo instales.

> [!NOTE]
> Para este capítulo no se hizo una compilación de `flex` desde cero, porque `flex` no está instalado en la máquina usada para escribirlo (bison 3.8.2 sí). Los pasos de compilación e instalación de arriba se ejecutaron sobre un árbol que ya contenía el analizador léxico generado.

### Opción C: compilar desde el código fuente con CMake

CMake 3.13 o posterior compila las mismas herramientas. Compila en un directorio aparte, y **no** en `./build`, que el Makefile usa para sus propios objetos. Una compilación de CMake dentro del árbol fuente se rechaza, porque sobrescribiría el Makefile escrito a mano.

```sh
cmake -S . -B build-cmake        # Release por defecto
cmake --build build-cmake
ctest --test-dir build-cmake     # opcional
sudo cmake --install build-cmake
```

Las ubicaciones de instalación por defecto son `/usr/local/bin` para los programas, `/usr/local/share/v32as/lib` para las bibliotecas de macros y `/usr/local/Vircon32/v32tools/docs/v32as` para los documentos en Linux y macOS, y `C:\Program Files\Vircon32\v32tools` (programas, `include\v32as\`, `docs\v32as\`) en Windows. Cambia la raíz con `-DCMAKE_INSTALL_PREFIX=...` al *configurar*. `cmake --build build-cmake --target uninstall` elimina lo instalado, y `cpack --config build-cmake/CPackConfig.cmake` genera un `.tar.gz` (además de `.deb` y `.rpm` donde existan las herramientas, o un `.zip` en Windows). No ejecuté la compilación con CMake.

### Linux: paquetes para la compilación

Nombres de paquete estándar (no probados aquí, salvo por tener instalados `gcc`, `make` y `bison`):

```sh
# Debian, Ubuntu y derivadas
sudo apt install build-essential flex bison libreadline-dev
# Fedora y familia Red Hat
sudo dnf install gcc make flex bison readline-devel
# Arch
sudo pacman -S base-devel flex bison readline
```

### macOS: flex y un bison más reciente

macOS incluye versiones antiguas de `flex` y `bison` (el `bison` de serie es la versión 2.3). La gramática de v32as usa `%define api.pure full` y `%define api.location.type`, opciones del analizador sintáctico que llegaron con Bison 2.7 y 3.0, y no declara ninguna línea `%require`, así que el fallo aparece como un error de `bison` sobre la opción desconocida y no como un mensaje de versión. **El bison de serie es demasiado antiguo para v32as**; necesitas Bison 3.0 o posterior (la versión con la que se desarrolló es la 3.8.2). Instala ambos desde Homebrew, que los mantiene apartados ("keg-only"), y ponlos los primeros en el `PATH` para la compilación:

```sh
brew install bison flex
export PATH="$(brew --prefix bison)/bin:$(brew --prefix flex)/bin:$PATH"
bison --version                  # debe decir 3.x
make
```

O indícaselos a `make` sin tocar el `PATH`: `make BISON=$(brew --prefix bison)/bin/bison FLEX=$(brew --prefix flex)/bin/flex` (el Makefile tiene las variables `BISON` y `FLEX`). **No probado en macOS.** (v32sim, en cambio, evita las directivas de gramática específicas de una versión y su README dice que el bison y el flex de serie le sirven). Un zip precompilado te ahorra todo esto.

### Windows: compilar con MSYS2 y MinGW

Visual C++ no está soportado: v32as usa cabeceras POSIX. Compila con MinGW-w64 desde [MSYS2](https://www.msys2.org/). El propio flujo de publicación del proyecto v32as genera los zips de Windows en una consola MSYS2 UCRT64 con los paquetes `mingw-w64-ucrt-x86_64-gcc` y `mingw-w64-ucrt-x86_64-make` y ejecuta `mingw32-make`. Para compilar tú mismo desde una copia nueva del repositorio también necesitas `flex` y `bison`, que MSYS2 ofrece como paquetes MSYS normales. Abre la consola **MSYS2 UCRT64** e instala:

```sh
pacman -S --needed git bison flex mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-make
# opcional, para la edición de línea en el modo interactivo:
pacman -S --needed mingw-w64-ucrt-x86_64-readline
```

En una consola **MINGW64** usa los mismos nombres con `mingw-w64-x86_64-` en lugar de `mingw-w64-ucrt-x86_64-` (por ejemplo `mingw-w64-x86_64-gcc`); `bison`, `flex`, `git` y `make` no llevan prefijo porque son programas de MSYS. Comprobé en packages.msys2.org que existen `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-make`, `mingw-w64-ucrt-x86_64-readline`, `mingw-w64-x86_64-gcc`, `mingw-w64-x86_64-readline`, `bison`, `flex` y `make`. El paquete de MinGW que proporciona GNU make es `mingw-w64-ucrt-x86_64-make`, cuyo programa se llama `mingw32-make`, así que o bien ejecutas `mingw32-make`, o bien instalas el paquete MSYS `make` y usas ese. Luego:

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
mingw32-make                 # escribe bin/v32as.exe y bin/v32asld.exe
```

o la compilación con CMake con `-G "MSYS Makefiles"` (`pacman -S mingw-w64-ucrt-x86_64-cmake`). **No probado en Windows**; los comandos de arriba son los que usa el flujo de trabajo del proyecto más el paso de flex y bison que hace en otro sitio. Instálalo copiando `v32as.exe`, `v32asld.exe` y la carpeta de bibliotecas `lib\` (como `include\v32as\`) en `C:\Program Files\Vircon32\v32tools`, o con `cmake --install` desde una consola con privilegios elevados. Los zips de las versiones publicadas para Windows te ahorrarían todo esto.

### BSD y otros sistemas

No hay paquete para BSD. El Makefile necesita **GNU make** (en OpenBSD es el paquete `gmake`; el `make` del sistema base no sirve), además de `flex` y `bison`. El propio flujo de trabajo del proyecto compila OpenBSD 7.9 y Haiku en una máquina virtual compilando los fuentes directamente, lo cual también funciona a mano una vez que `bison` y `flex` han generado `build/parser.tab.c` y `build/lexer.c`. Estas son las opciones que usa; no lo he ejecutado en un BSD:

```sh
mkdir -p build bin
bison -d -o build/parser.tab.c src/parser.y
flex -o build/lexer.c src/lexer.l
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc -Ibuild \
   -Wno-sign-compare -Wno-unused-function \
   build/parser.tab.c build/lexer.c src/asm.c src/tables.c src/heapstat.c \
   src/pp.c src/ppexpr.c src/buildscript.c src/main.c -o bin/v32as -lm
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc src/ld.c -o bin/v32asld
```

Las herramientas oficiales tampoco tienen paquete para BSD; compilarlas desde el código fuente de ComputerSoftware es el camino, y `v32sim` ([más abajo](#paso-3-herramientas-opcionales)) puede ejecutar cartuchos sin el emulador gráfico.

### Dónde encuentra v32as sus bibliotecas de macros

`%include <v32as.inc>` (con corchetes angulares) nombra un archivo de la biblioteca de macros incluida, y la forma con comillas dobles `%include "file"` nombra un archivo junto a tu propio código fuente. Para una inclusión con corchetes angulares, `v32as` busca, por orden:

1. en cada directorio indicado con **`-I DIR`**, en el orden indicado;
2. en el directorio compilado dentro en tiempo de compilación (el `share/v32as/lib` de la instalación), si existe;
3. en los lugares junto al programa: `lib`, `../lib`, `../share/v32as/lib`, `../Vircon32/v32tools/include/v32as` e `include/v32as`, relativos a la ubicación real del ejecutable `v32as`; solo se usan los que existen. Así es como un zip descomprimido de una versión publicada, o una instalación bajo otro prefijo, encuentra su propia biblioteca.

Lo probé: una copia de `v32as` con `include/v32as/*.inc` al lado encuentra `v32as.inc` sin ninguna opción, y la misma copia sin esa carpeta se detiene con `error: cannot open include file "v32as.inc"`. (`--standard` no tiene nada de esto: no conoce las inclusiones `<...>`). Los programas de esta serie apenas usan la forma con corchetes angulares; incluyen los archivos compartidos de `examples/lib/` mediante una ruta relativa, `%include "../lib/hw.inc"`.

## Paso 3: herramientas opcionales

Ninguna de estas se necesita para los capítulos 3 a 5. Cada una es un pequeño programa en C que se compila igual que `v32as`.

**v32sim, el simulador y depurador** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modelo de la máquina en modo texto que ejecuta un cartucho sin ventana, puede avanzar paso a paso, poner puntos de ruptura, pulsar botones desde un script y tomar **capturas de pantalla** (no reproduce sonido ni muestra ninguna ventana). Todas las capturas de esta serie se hicieron con él. Necesita un compilador de C y GNU readline; `flex` y `bison` son opcionales porque su salida está incluida en el repositorio (su README dice que la gramática evita directivas específicas de una versión, así que el bison y el flex de serie de macOS funcionan).

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # escribe bin/v32sim
make install                # binario en ~/bin/, BIOS y herramientas en ~/.local/lib/v32sim
# o bien:  sudo make sysinstall # /usr/local/bin y /usr/local/Vircon32/v32tools/v32sim
```

Para la BIOS, `v32sim` busca (sin `--biosfile`) en `$V32BIOS`, luego en `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` y luego en su propio `StubBios.v32` incluido. Así que, tras instalar el emulador oficial, encuentra la BIOS real por sí solo; si no, usa la BIOS mínima, que no tiene logotipo y cede el control a tu cartucho tras dos fotogramas. En esta serie, los scripts pasan `-B /path/to/StandardBios.v32` explícitamente, y el "fotograma 0" de una captura es el primer fotograma de tu cartucho en ambos casos.

**v32opt, el optimizador de ensamblador** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). Reescribe el ensamblador para que el resultado pueda ser más pequeño o más rápido. Los scripts de compilación que escribe `v32as` lo usan automáticamente cuando está en tu `PATH`; el capítulo [5](05-build-pipeline.es.md#la-compilación-optimizada-opt) dice cuándo fiarse de él.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make                        # escribe bin/v32opt
make install                # ~/bin/bin.<arch>/ o ~/bin/
# o bien:  sudo make sysinstall # /usr/local/bin y la página de manual
```

También funciona una compilación con CMake; en Windows (MSYS2 y MinGW, no Visual C++) se instala en `C:\Program Files\Vircon32\v32tools\v32opt.exe`.

**MEDIAtoVIRCON, el conversor de medios** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un complemento de la comunidad para `png2vircon` y `wav2vircon`: convierte JPEG, GIF, BMP, TGA, WebP y otras imágenes en `.vtex`, y MP3, Ogg, FLAC y otros sonidos en `.vsnd`. Los scripts de compilación que escribe `v32as` lo llaman para esos archivos ([capítulo 5](05-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon)). Necesita un compilador de C, `pkg-config` y FFmpeg 5.1 o posterior con sus archivos de desarrollo; en Debian y Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (su README enumera los paquetes para otros sistemas, y una compilación con CMake).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # escribe bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  o bien:  sudo make sysinstall   (/usr/local)
```

`MEDIAtoVIRCON --version` muestra su versión y la de FFmpeg con la que se compiló. Los recursos de esta serie son todos PNG y WAV, así que puedes saltártelo.

Las demás herramientas de la comunidad (**v32lua**, **v32cc**, **v32cxx**) son las otras interfaces de la misma cadena de herramientas; aquí no las necesitas.

## Paso 4: pon todo en tu PATH

Un programa se encuentra cuando su carpeta está en tu `PATH`, la lista de carpetas en las que tu shell busca los comandos. Necesitas las carpetas que contienen `v32as`, las Dev Tools (`packrom`, `png2vircon`, `wav2vircon`), el emulador si quieres iniciarlo desde una consola y, opcionalmente, `v32opt` y `v32sim`.

**Linux y macOS.** Añade una línea al archivo de inicio de tu shell (`~/.bashrc` o `~/.profile` para bash, `~/.zshrc` para zsh, que es el predeterminado en macOS) y abre una terminal nueva:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Usa las carpetas donde hayas instalado realmente las cosas. Los programas instalados con `sysinstall` en `/usr/local/bin` ya se encuentran.

**Windows.** Abre *Start*, busca *Edit the system environment variables*, elige *Environment Variables*, selecciona `Path` en *User variables*, pulsa *Edit*, luego *New*, y añade cada carpeta, por ejemplo `C:\Program Files\Vircon32\DevTools` y `C:\Program Files\Vircon32\v32tools`. Después abre una terminal **nueva**; los programas que ya están en marcha no ven el cambio. Para probar una carpeta solo durante una sesión, en el Símbolo del sistema ejecuta `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`, o en PowerShell `$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Es preferible el cuadro de diálogo a `setx PATH ...`: `setx` puede recortar sin avisar un `PATH` largo y sustituye el valor del usuario por el combinado.

> [!NOTE]
> Una entrada que falta en el `PATH` es el motivo más común por el que falla una primera compilación. Si una herramienta "no se encuentra", comprueba esto primero.

## Comprueba tu instalación

Ejecuta esto en una terminal **nueva**. Cada comprobación debería tener éxito.

1. **v32as se ejecuta.**

   ```sh
   v32as --version
   ```

   ```text
   v32as 20261224-dev
   ```

   (Tu versión puede ser más reciente que la que describe esta serie: `20261224-dev`).

2. **Las herramientas de compilación están en el PATH.**

   ```sh
   # Linux, macOS
   for t in v32as v32asld assemble packrom png2vircon wav2vircon v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32as packrom png2vircon wav2vircon
   ```

   Cada nombre que hayas instalado debería imprimir `ok` (o una ruta en Windows). En mi máquina lo hacen los ocho. `assemble`, `v32opt` y `v32sim` son opcionales.

3. **Se encuentra la biblioteca de macros.** En una carpeta de pruebas vacía:

   ```sh
   printf '%s\n' '%include <v32as.inc>' '_main:' '    INC R0' '    hlt' > inc.asm
   v32as -E -P inc.asm | grep -v '^ *;' | grep -v '^$'
   ```

   ```text
   _main:
       iadd  R0, 1
       hlt
   ```

   `-E -P` imprime el código fuente tras el preprocesado; `INC R0` se ha convertido en `iadd R0, 1`. Un error que diga `cannot open include file "v32as.inc"` significa que la biblioteca no está donde la busca `v32as` ([arriba](#dónde-encuentra-v32as-sus-bibliotecas-de-macros)).

4. **El ensamblador funciona.**

   ```sh
   printf '%s\n' '_main:' '    hlt' > t.asm
   v32as t.asm && ls -l t.vbin
   ```

   No imprime nada cuando todo va bien y deja un `t.vbin` de 16 bytes.

5. **El emulador arranca** y puede abrir un archivo `.v32`. Tendrás uno en unos minutos. `v32sim --version` debería imprimir su versión (la mía: `v32sim 20261224-dev`).

6. **La cadena completa funciona.** Esta es la prueba de verdad, y es lo primero que hace el capítulo [3](03-hello-world.es.md).

## Solución de problemas

| Síntoma | Causa y solución |
|---|---|
| `v32as: command not found` (`'v32as' is not recognized...` en Windows) | La carpeta que lo contiene no está en el `PATH`, o la terminal se abrió antes de cambiarlo. Abre una terminal nueva; compruébalo con `echo $PATH` (`echo %PATH%` en Windows). |
| `packrom: command not found`, `png2vircon: command not found` | Las Dev Tools oficiales no están instaladas, o su carpeta no está en el `PATH` ([Paso 1](#paso-1-las-herramientas-y-el-emulador-oficiales-de-vircon32)). Un `Make.sh` generado dice `ERROR: packrom is needed to build, but was not found in PATH`. |
| `error: cannot open include file "v32as.inc"` | La biblioteca no está junto al programa ni en un lugar en el que busque `v32as`. Mantén `include/v32as/` junto al ejecutable, o indica `-I /path/to/lib` ([arriba](#dónde-encuentra-v32as-sus-bibliotecas-de-macros)). |
| `error: label 'main' must start with an underscore` | No es un problema de instalación: toda etiqueta del ensamblador de Vircon32 empieza por `_`. Escribe `_main:`. |
| `v32as: cannot write 'obj/main.vbin': No such file or directory` | Los v32as antiguos (anteriores a 20261128-dev) no crean las carpetas de salida: ejecuta antes `mkdir obj`, o actualiza. Las herramientas oficiales nunca las crean (`packrom -o bin/x.v32` necesita que exista `bin/`); el `Make.sh` generado sí las crea. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | Un aviso, no un error: un `Make.sh` sin la marca de v32as nunca se sobrescribe ([capítulo 5](05-build-pipeline.es.md#reglas-de-regeneración)). Añade `--no-build-scripts` para silenciarlo. |
| `Permission denied` al ejecutar `./Make.sh` | Se perdió el bit de ejecución (un zip u otro sistema de archivos). Ejecuta `chmod +x Make.sh`, o `bash Make.sh`. |
| `v32as` parece colgarse | Sin nombre de archivo, lee su entrada estándar cuando está redirigida o viene de una tubería. Dale un nombre de archivo; pulsa Ctrl-D para terminar la entrada. (Escrito en una terminal sin argumentos, imprime en cambio el texto de uso). |
| `make` falla con un mensaje sobre `flex` o `bison` | Son necesarios para compilar desde el código fuente. Instálalos ([Linux](#linux-paquetes-para-la-compilación), [macOS](#macos-flex-y-un-bison-más-reciente), [Windows](#windows-compilar-con-msys2-y-mingw)). |
| `bison` se queja de una variable `%define` desconocida o de `api.pure full` | Tu bison es demasiado antiguo (macOS incluye la 2.3). Instala Bison 3.x y ponlo el primero en el `PATH`. |
| `cmake` dice que las compilaciones dentro del árbol fuente no están soportadas | Ejecuta `cmake -S . -B build-cmake` desde la raíz del proyecto. Borra los `CMakeCache.txt` y `CMakeFiles/` que se acaban de crear en la raíz. |
| `make` en OpenBSD dice "don't know how to make" o algo parecido | El Makefile necesita GNU make: instala `gmake` y ejecuta ese. |
| El emulador informa de que no puede cargar el cartucho o la BIOS | Comprueba que pasas un `.v32` (no un `.vbin` ni un `.asm`) y que la configuración de BIOS del emulador apunta a `StandardBios.v32` (la configuración por defecto es ese archivo junto al emulador). |
| La cadena de versión difiere de la de esta serie (`20261224-dev`) | Los documentos describen esa versión; las compilaciones más recientes pueden diferir en pequeños detalles. Consulta los [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md). |

Si te encuentras con algo que esta tabla no cubre, vuelve a ejecutar el comando que falla con `-v` (v32as traza entonces la codificación de cada instrucción) y abre una incidencia en el [repositorio de v32as](https://github.com/wedge1020/v32as/issues) con la salida.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hola, mundo](03-hello-world.es.md) →

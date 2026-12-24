[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalar las herramientas

Este capítulo deja una cadena de herramientas funcionando en tu
ordenador: las DevTools oficiales de Vircon32 y el emulador, el propio
v32lua y los extras opcionales (`v32opt`, `v32sim`, `v32as`). Termina con
una lista de comprobación que demuestra que todo está en su sitio, y una
sección de solución de problemas.

No necesitas instalar nada para probar la serie: el IDE de
[wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/)
ya trae las herramientas, y [Seguir los tutoriales en el IDE de
v32emu](../v32emu-ide.es.md) explica qué cambia. Este capítulo es para
compilar en tu propio ordenador.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas oficiales de Vircon32 y el emulador](#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)
- [Paso 2: v32lua](#paso-2-v32lua)
  - [Opción A: un zip de versión](#opción-a-un-zip-de-versión)
  - [Opción B: compilar desde el código fuente con make](#opción-b-compilar-desde-el-código-fuente-con-make)
  - [Opción C: compilar desde el código fuente con CMake](#opción-c-compilar-desde-el-código-fuente-con-cmake)
  - [Windows: compilar con MSYS2 y MinGW](#windows-compilar-con-msys2-y-mingw)
  - [Dónde encuentra v32lua su biblioteca de inclusión](#dónde-encuentra-v32lua-su-biblioteca-de-inclusión)
  - [Elegir el idioma de la documentación](#elegir-el-idioma-de-la-documentación)
- [Paso 3: herramientas opcionales](#paso-3-herramientas-opcionales)
- [Paso 4: pon todo en tu PATH](#paso-4-pon-todo-en-tu-path)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Para qué | ¿Obligatoria? |
|---|---|---|
| **v32lua** | compilar Lua a ensamblador | sí |
| **`assemble`** | de ensamblador a `.vbin` (DevTools oficiales) | sí (o `v32as`) |
| **`packrom`** | empaquetar el cartucho (DevTools oficiales) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (DevTools oficiales) | si el cartucho tiene texturas o sonidos, así que en la práctica sí |
| **Un emulador de Vircon32** | ejecutar el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para hacer pruebas |
| **`v32opt`** | código potencialmente más rápido: un gemelo optimizado de tu cartucho | opcional |
| **`v32sim`** | depurador en modo texto y ejecutor sin interfaz | opcional |
| **`v32as`** | ensamblador alternativo, sustituto directo de `assemble` | opcional |
| **`MEDIAtoVIRCON`** | convertir imágenes y sonidos en otros formatos (de la comunidad) | solo para texturas y sonidos que no sean PNG o WAV |

**No** necesitas tener Lua instalado, ni un compilador de C (salvo que
compiles desde el código fuente), ni `flex` ni `bison`. v32lua es un único
ejecutable autónomo.

> [!NOTE]
> Las ExtendedDevTools/v32tools de esta lista (v32lua, v32opt, v32as,
> v32cc, v32cxx, v32sim) se instalan en una carpeta llamada `v32tools`,
> junto a la carpeta `DevTools` oficial, para que sea fácil encontrarlas
> juntas: `/usr/local/Vircon32/v32tools` en Linux y macOS,
> `C:\Program Files\Vircon32\v32tools` en Windows. Este capítulo sigue
> esa convención, pero nada la exige: todas las herramientas funcionan
> también desde cualquier carpeta de tu `PATH`.

## Paso 1: las herramientas oficiales de Vircon32 y el emulador

Las herramientas oficiales salen de las [versiones de
ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) del proyecto Vircon32. La
página principal del proyecto es [vircon32.com](http://www.vircon32.com/).
Allí se publican dos cosas, cada una con su propia etiqueta: las **Dev
Tools** (las herramientas de compilación de línea de comandos: `compile`,
`assemble`, `packrom`, `png2vircon`, `wav2vircon`, `tiled2vircon`,
`joinpngs` y las herramientas "inversas" `disassemble`, `unpackrom`,
`vircon2png` y `vircon2wav`) y el **Emulador** de escritorio. El emulador
necesita OpenGL Core 3.0 u OpenGL ES 2/3. La versión actual de las
Dev Tools es la **v26.11.05** (etiqueta `devtools-v26.11.05`); el emulador
tiene una versión con el mismo número (etiqueta `emulator-v26.11.05`).

> [!NOTE]
> Cuando se consultó la lista de versiones para esta serie, todavía
> mostraba las Dev Tools v26.04.24 como la entrada más reciente y el
> Emulator v26.2.18 como el emulador más reciente; el mantenedor confirma
> que la v26.11.05 está publicada, y existen sus propias páginas de
> versión (ambas con fecha del 8 de noviembre). Consulta tú mismo la
> lista para ver qué es lo actual.

Los archivos de las versiones v26.11.05, tal como los enumeran las
páginas de versión (las Dev Tools y el Emulator siguen el mismo patrón,
que se muestra aquí con las Dev Tools):

| Plataforma | Archivo |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` tiene las mismas seis terminaciones.)
Las versiones anteriores usaban otros nombres
(`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip`, etc.), y los
nombres cambian de una versión a otra, así que, si la página no coincide
con esta tabla, toma el archivo para tu sistema de la página: el zip,
archivo comprimido o paquete de las Dev Tools para tu sistema, y lo mismo
para el emulador.

Las notas de la versión (las de la v26.04.24 lo dicen explícitamente; la
página de la v26.11.05 solo se consultó resumida) te dicen que **instales
primero el emulador**, ya que trae las dependencias que también necesitan
las Dev Tools, y después las Dev Tools, y dan estos pasos:

- **Windows:** extrae el ZIP en cualquier carpeta; los archivos DLL
  necesarios van incluidos.
- **Linux:** instala el paquete DEB (familia Debian) con `sudo dpkg -i
  <package>`, y luego `sudo apt-get install -f` para obtener las
  dependencias. Las notas también mencionan un paquete RPM y `sudo yum localinstall
  <package>`, pero los archivos de la v26.11.05 enumerados arriba son solo
  paquetes DEB; en un sistema de la familia Red Hat, o en cualquier
  sistema sin DEB, compila desde el código fuente (ver más abajo). No se
  ha probado aquí.
- **macOS:** extrae el archivo comprimido en una carpeta en la que tengas
  permiso de escritura, y luego instala las dependencias con Homebrew:
  `brew install SDL2` y `brew install libpng` (los comandos son los de
  las notas de la versión; los nombres de las fórmulas no se buscaron en
  formulae.brew.sh para esta serie). No se ha probado en macOS.
- **Raspberry Pi 4:** igual que Linux, familia Debian (las notas de las
  versiones anteriores añaden que las Raspberry Pi más antiguas no están
  soportadas).
- Las Dev Tools son herramientas de línea de comandos. **Añade su carpeta
  a tu `PATH`**, para que los scripts puedan encontrar `assemble`,
  `packrom` y las demás ([Paso 4](#paso-4-pon-todo-en-tu-path)).

Las páginas de versión se leyeron, pero los paquetes no se descargaron
ni se instalaron para esta serie, así que su contenido no está
verificado. Las ubicaciones de instalación habituales, que también buscan
otras herramientas de la comunidad, son `/usr/local/Vircon32/DevTools` y
`/usr/local/Vircon32/Emulator` en Linux y macOS, y
`C:\Program Files\Vircon32\DevTools` y `...\Emulator` en Windows. (En
Linux esto sale del script de CMake oficial, que empaqueta con el prefijo
de instalación `/usr/local` y pone las herramientas bajo
`Vircon32/DevTools`.) El programa del emulador se llama `Vircon32`
(`Vircon32.exe` en Windows), y el paquete del emulador incluye la BIOS de
Vircon32 (`StandardBios.v32`).

Si no hay paquete para tu sistema, el mismo repositorio contiene el
código fuente (una base de código en C++ que se compila con CMake). En
**BSD y otros sistemas**, compilar desde ese código fuente es la forma de
obtener las DevTools y el emulador; sigue las notas de compilación de su
README. Las DevTools por sí solas bastan para compilar cartuchos, y
`v32sim` (ver más abajo) puede ejecutarlos sin el emulador gráfico.

> [!NOTE]
> **Teclado y ratón.** El emulador oficial solo lee mandos. Si quieres un
> programa que use `key()` o `mouse()`, también necesitas un adaptador
> v32io o una compilación modificada del emulador. Sáltate esto por
> ahora; el capítulo [8](08-input.es.md) lo explica. Todo lo de los primeros
> capítulos funciona con el emulador oficial.

## Paso 2: v32lua

v32lua está alojado en
[github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua). El
camino más sencillo es una versión precompilada; compilar desde el código
fuente también es directo, ya que v32lua solo necesita un compilador de C.

### Opción A: un zip de versión

La página de [Releases](https://github.com/wedge1020/v32lua/releases)
ofrece zips con el nombre `v32lua-<version>-<os>-<arch>.zip`. En el
momento de escribir esto, las compilaciones son:

| Sistema | Arquitecturas |
|---|---|
| Windows | x86_64, arm64 |
| macOS | x86_64, arm64 (Apple Silicon) |
| Linux | x86_64, arm64, Raspberry Pi (armv7, armv8) |
| OpenBSD, Haiku | se publican cuando esas compilaciones salen bien |

Todos los zips tienen la misma estructura, que refleja un v32lua instalado:

```text
v32lua              (v32lua.exe on Windows)
include/v32lua/     the --#include library (lib/*.lua)
docs/v32lua/        README, doc/*.md and the man page, in every language
```

**Linux y macOS.** Descomprime el zip donde quieras, manteniendo juntos
el binario y su carpeta `include/`. Un buen sitio es la carpeta de
herramientas compartida:

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32lua-20261224-dev-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

> [!IMPORTANT]
> El recolector de basura (`--gc marksweep`), el modo entero (`--int`) y
> `--assembler` llegaron después de `20261207-release`. Si la versión más
> reciente que encuentras es esa, [compila v32lua desde el código fuente](#opción-b-compilar-desde-el-código-fuente-con-make)
> para usarlos.

Después pon `v32tools` en tu `PATH` ([Paso
4](#paso-4-pon-todo-en-tu-path)), o enlaza el binario en una
carpeta que ya lo esté:

```sh
sudo ln -s /usr/local/Vircon32/v32tools/v32lua /usr/local/bin/v32lua
```

> [!TIP]
> v32lua encuentra `include/v32lua` *junto al ejecutable real*. En Linux,
> el compilador le pide al sistema la ruta real del programa en
> ejecución, así que un enlace simbólico en `/usr/local/bin` sigue
> funcionando. Si en cambio *copias* solo el binario a otra carpeta, copia
> `include/` con él (o define `V32LUA_INCLUDE`, ver
> [más abajo](#dónde-encuentra-v32lua-su-biblioteca-de-inclusión)).

> [!NOTE]
> En **macOS**, un binario que has descargado puede quedar bloqueado la
> primera vez ("cannot be opened because the developer cannot be
> verified"). Quita la marca de cuarentena una vez con `xattr  -d com.apple.quarantine
> v32lua` (o apruébalo en Ajustes del Sistema, Privacidad y seguridad).
> No se ha probado en macOS.

**Windows.** Descomprime el zip en `C:\Program Files\Vircon32\v32tools`.
Escribir ahí requiere permisos de administrador: extrae desde un
Explorador de archivos o una shell elevados, o descomprime en otro sitio
y copia el contenido. Deberías acabar con `...\v32tools\v32lua.exe` y
`...\v32tools\include\v32lua\*.lua`. Después añade `C:\Program
Files\Vircon32\v32tools` a tu `PATH`.

**BSD y otros.** Las compilaciones para OpenBSD son un objetivo
frecuente, así que, salvo circunstancias atenuantes, estarán disponibles
con las demás versiones binarias. Por eso, usar estas herramientas en
otros BSD debería ser solo cuestión de compilar desde el código fuente
(ver más abajo).

### Opción B: compilar desde el código fuente con make

Necesitas un compilador de C (`gcc` o `clang`) y `make`. `flex` y `bison`
**no** hacen falta: el analizador léxico y el sintáctico generados están
en el repositorio, y solo se regeneran si editas la gramática.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
make                 # escribe bin/v32lua
bin/v32lua --version
```

Instálalo con uno de estos:

| Comando | Qué hace |
|---|---|
| `make install` | copia solo el binario a `~/bin/bin.<arch>/` si esa carpeta existe, o si no a `~/bin/` |
| `sudo make sysinstall` | para todo el sistema: el binario en `/usr/local/bin/`, la página de manual en `/usr/local/share/man/man1/`, la biblioteca de inclusión en `/usr/local/Vircon32/v32tools/include/v32lua/`, los documentos en `/usr/local/Vircon32/v32tools/docs/v32lua/` |
| `sudo make sysinstall PREFIX=/opt/vircon32` | lo mismo con otro prefijo. El binario va a `/opt/vircon32/bin` y la biblioteca a `/opt/vircon32/Vircon32/v32tools/include/v32lua`; el compilador la encuentra ahí sin recompilar (ver más abajo) |
| `make sysinstall DESTDIR=/tmp/stage` | preparar el árbol en otro sitio, para empaquetarlo |
| `sudo make sysinstall DEST_LANG=es` | instalar los documentos en español (`es`) o en francés (`fr`) en lugar de todos los idiomas |
| `sudo make sysuninstall` | eliminar lo que instaló `sysinstall` |

Otros objetivos que puedes encontrarte: `make tests` (compila, ensambla,
empaqueta y ejecuta cada prueba en `v32sim`; necesita las DevTools y
v32sim), `make demos` y `make clean`. En macOS y Linux no hace falta nada
más.

> [!IMPORTANT]
> `make install` (la instalación en el directorio personal) copia **solo
> el binario**. Si usas `--#include` con la biblioteca estándar
> (`--#include  "string.lua"`), o bien usa `sysinstall`, o bien indica al
> compilador dónde está la biblioteca con la variable de entorno
> `V32LUA_INCLUDE`: `export V32LUA_INCLUDE=$HOME/src/v32lua/lib`.

### Opción C: compilar desde el código fuente con CMake

CMake 3.13 o posterior compila el mismo compilador. Compila en un
directorio aparte; una compilación dentro del árbol de código se rechaza,
porque sobrescribiría el Makefile escrito a mano.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
cmake -S . -B build              # Release por defecto
cmake --build build              # escribe build/v32lua
ctest --test-dir build           # opcional: compila todos los programas de prueba
sudo cmake --install build       # instalar, ver más abajo
```

Las ubicaciones de instalación son:

| | Linux / macOS | Windows |
|---|---|---|
| compilador | `/usr/local/bin/v32lua` | `C:\Program Files\Vircon32\v32tools\v32lua.exe` |
| página de manual | `/usr/local/share/man/man1/v32lua.1.gz` | `...\v32tools\docs\v32lua\v32lua.1` |
| biblioteca de `--#include` | `/usr/local/Vircon32/v32tools/include/v32lua` | `...\v32tools\include\v32lua` |
| documentos | `/usr/local/Vircon32/v32tools/docs/v32lua` | `...\v32tools\docs\v32lua` |

Para instalar en otro sitio, indícalo al *configurar*, porque la
ubicación de la biblioteca queda compilada dentro del programa:

```sh
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/opt/vircon32
```

`-DV32LUA_INSTALL_INCLUDEDIR=...` (y `BINDIR`, `MANDIR`, `DOCDIR`) mueven
una sola parte. `sudo cmake --build build --target uninstall` elimina lo
que se instaló. `cpack --config build/CPackConfig.cmake` genera un
`.tar.gz` (más `.deb` y `.rpm` donde existan las herramientas), o un
`.zip` en Windows.

### Windows: compilar con MSYS2 y MinGW

Visual C++ no está soportado: v32lua usa cabeceras POSIX y la sintaxis
del ensamblador de GNU. Compila con MinGW-w64 de 64 bits, igual que se
compilan las DevTools oficiales.

1. Instala [MSYS2](https://www.msys2.org/).
2. Abre una shell **MSYS2 UCRT64** (la que usan las compilaciones de las
   versiones) e instala las herramientas:
   `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake`.
   En una shell **MINGW64** usa los mismos nombres con `mingw-w64-x86_64-`
   en lugar de `mingw-w64-ucrt-x86_64-`. En packages.msys2.org comprobé
   que existen `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-cmake`,
   `mingw-w64-x86_64-gcc` y `mingw-w64-x86_64-cmake`; `git` y `make` son
   paquetes normales de MSYS (sin prefijo), y `make` lo comprobó la
   [serie de v32as](../v32as/02-installing.es.md#windows-compilar-con-msys2-y-mingw),
   mientras que `git` no se buscó. El paquete de MinGW que proporciona GNU
   make es `mingw-w64-ucrt-x86_64-make`, cuyo programa se llama
   `mingw32-make`; el flujo de trabajo de las versiones instala ese. No se
   ha probado en Windows.
3. Compila con `make`, que escribe `bin/v32lua.exe`, o con CMake:

   ```sh
   cmake -S . -B build -G "MSYS Makefiles"
   cmake --build build
   ```

4. Instala desde una shell elevada (`cmake --install build`), o copia
   `v32lua.exe` y `lib/` como `include/v32lua/` en
   `C:\Program Files\Vircon32\v32tools`.

Los zips de las versiones para Windows se compilan de la misma manera
(MSYS2 con UCRT64 para x86_64 y CLANGARM64 para arm64; el flujo de
trabajo instala `mingw-w64-ucrt-x86_64-gcc` y `mingw-w64-ucrt-x86_64-make`,
y ejecuta `mingw32-make`), así que es preferible una versión publicada
salvo que quieras modificar el compilador.

### Dónde encuentra v32lua su biblioteca de inclusión

`--#include  "file.lua"` pega otro archivo Lua en tu programa al
compilar (capítulo [15](15-libraries-and-structure.es.md)). Las adaptaciones
de la biblioteca estándar que hay en `lib/` (`string.lua`, `math.lua`,
`time.lua`, ...) se encuentran sin ruta. Para un nombre de inclusión
dado, el compilador busca, en este orden:

1. el directorio del archivo que contiene el `--#include`;
2. el directorio de trabajo actual del compilador;
3. cada entrada de la variable de entorno **`V32LUA_INCLUDE`**, si está
   definida (separadas por `:`, o por `;` en Windows);
4. el **valor por defecto integrado**: `/usr/local/Vircon32/v32tools/include/v32lua`
   (en Windows, `C:/Program Files/Vircon32/v32tools/include/v32lua`);
5. `include/v32lua` y `../Vircon32/v32tools/include/v32lua`, cada uno
   *relativo al ejecutable de v32lua*: así es como un zip de versión
   descomprimido, o una instalación con otro prefijo, encuentra su propia
   biblioteca.

Una ruta absoluta se usa tal como está escrita. Si no coincide nada, el
error enumera todos los sitios donde buscó.

### Elegir el idioma de la documentación

Los documentos propios de v32lua están en inglés, español y francés. Una
instalación por defecto incluye los tres. `DEST_LANG=es` o `DEST_LANG=fr`
(para `make sysinstall`) o `-DDEST_LANG=es` (para CMake) instalan en su
lugar el README, la guía de la API y la guía de uso de ese idioma con los
nombres normales, y su página de manual. `DEST_LANG=en` instala solo el
inglés.

## Paso 3: herramientas opcionales

Ninguna de estas hace falta para los primeros capítulos. Cada una es un
pequeño programa en C que se compila igual que v32lua.

**v32opt, el optimizador de ensamblador**
([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)).
Reescribe el ensamblador del compilador creando oportunidades para que el
código resultante pueda ejecutarse más rápido u ocupar menos espacio; los
scripts de compilación que escribe v32lua lo usan automáticamente cuando
está en tu `PATH`.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make
make install                # ~/bin/bin.<arch>/ o ~/bin/
# o bien:  sudo make sysinstall # /usr/local/bin y la página de manual
```

Una compilación con CMake (`mkdir  build  &&   cd  build  &&  cmake  ..  &&  cmake
--build  .`) también funciona; en Windows se instala en `C:\Program
Files\Vircon32\v32tools\v32opt.exe`. Allí, compílalo con MSYS2 y MinGW.
El capítulo [16](16-advanced-features.es.md) explica cómo usarlo.

**MEDIAtoVIRCON, el conversor multimedia** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un complemento de la comunidad para `png2vircon` y `wav2vircon` para otros formatos: JPEG, GIF, BMP, TGA, WebP y más a `.vtex`, MP3, Ogg, FLAC y más a `.vsnd`. Los scripts de compilación que escribe v32lua lo llaman para esos archivos ([capítulo 4](04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon)). Necesita un compilador de C, `pkg-config` y FFmpeg 5.1 o posterior con sus archivos de desarrollo; en Debian y Ubuntu: `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (su README enumera los paquetes para otros sistemas, y una compilación con CMake). Todos los recursos de esta serie son PNG y WAV, así que puedes saltártelo.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # escribe bin/MEDIAtoVIRCON (BSD: gmake)
make install                # ~/bin;  o bien:  sudo make sysinstall   (/usr/local)
```

**v32sim, el simulador y depurador**
([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un
modelo de la máquina en modo texto para ejecutar un cartucho sin
ventana, avanzar instrucción a instrucción, poner puntos de ruptura,
hacer capturas de pantalla y probar automáticamente. No reproduce sonido
ni muestra ninguna ventana. Necesita un compilador de C y GNU readline;
`flex` y `bison` son opcionales porque su salida está incluida en el
repositorio.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # escribe bin/v32sim
make install                # el binario en ~/bin/, las herramientas auxiliares en ~/.local/lib/v32sim/tools
# o bien:  sudo make sysinstall # /usr/local/bin y /usr/local/Vircon32/v32tools/v32sim
```

v32sim busca una BIOS en `$V32BIOS`, luego en
`/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` y luego en su propia
`StubBios.v32` incluida, así que normalmente funciona en cuanto se
instala. Pruébalo con `v32sim -r game.v32`.

**v32as, el ensamblador**
([github.com/wedge1020/v32as](https://github.com/wedge1020/v32as)). Lee
el mismo ensamblador que el `assemble` oficial y escribe los mismos bytes
(`--standard` desactiva sus extensiones para coincidir exactamente), y
añade macros, un enlazador y una salida de depuración más rica. Necesita
`flex` y `bison` para compilarse.

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make
make install PREFIX=$HOME/.local    # o bien: sudo make sysinstall
```

El `Make.sh` generado llama a `assemble`. Para usar `v32as` en su lugar,
pasa `--v32as` al compilar, o pon `--#assembler "v32as"` en el código
fuente, o ejecuta `ASSEMBLER=v32as ./Make.sh` (capítulo
[4](04-build-pipeline.es.md#elegir-el-ensamblador)).

Los compiladores de C, **v32cc** y **v32cxx**, no hacen falta para
compilar Lua; son los otros front ends de la misma cadena de herramientas.

## Paso 4: pon todo en tu PATH

Un programa se encuentra cuando su carpeta está en tu `PATH`, la lista de
carpetas en las que tu shell busca los comandos. Necesitas las carpetas
que contienen `v32lua`, las DevTools (`assemble`, `packrom`,
`png2vircon`, `wav2vircon`), el emulador si quieres arrancarlo desde una
shell y, opcionalmente, `v32opt` y `v32sim`.

**Linux y macOS.** Añade una línea al archivo de arranque de tu shell
(`~/.bashrc` o `~/.profile` para bash, `~/.zshrc` para zsh, que es la
predeterminada en macOS) y abre un terminal nuevo:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Usa las carpetas donde hayas instalado las cosas de verdad. Los programas
instalados con `sysinstall` en `/usr/local/bin` ya se encuentran.

**Windows.** Abre *Start*, busca *Edit the system environment
variables*, elige *Environment Variables*, selecciona `Path` en *User
variables* (o en *System variables* para todos los usuarios), pulsa
*Edit*, luego *New*, y añade cada carpeta, por ejemplo `C:\Program
Files\Vircon32\DevTools` y `C:\Program  Files\Vircon32\v32tools`. Abre
después un terminal **nuevo**; los programas que ya están en marcha no
ven el cambio. Para probar una carpeta solo durante una sesión, ejecuta
en el Símbolo del sistema `set  PATH=%PATH%;C:\Program Files\Vircon32\v32tools`,
o en PowerShell `$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Es preferible el cuadro de diálogo a `setx  PATH ...`: `setx` puede
> cortar sin avisar un `PATH` largo y sustituye el valor del usuario por
> el combinado.

> [!NOTE]
> Por experiencia resolviendo problemas de instalación, configurar el
> PATH suele ser el problema más pasado por alto y el que más bloquea al
> intentar empezar.

## Comprueba tu instalación

Ejecuta esto en un terminal **nuevo**. Cada comprobación debería tener
éxito.

1. **v32lua se ejecuta.**

   ```sh
   v32lua --version
   ```

   ```text
   v32lua 20261224-dev
   Lua Compiler for Vircon32 (v32lua) by Matthew Haas
     github: https://github.com/wedge1020/v32lua
   ```

   (La primera línea muestra el nombre del comando que escribiste,
   seguido de la versión. Tu versión puede ser más reciente que la que
   describe esta serie.)

2. **Las herramientas de compilación están en el PATH.**

   ```sh
   # Linux, macOS
   for t in v32lua assemble packrom png2vircon wav2vircon; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32lua assemble packrom png2vircon wav2vircon
   ```

   Cada nombre debería imprimir `ok` (o una ruta en Windows). Opcional:
   repítelo para `v32opt` y `v32sim`.

3. **Se encuentra la biblioteca de inclusión.** En una carpeta de pruebas
   vacía:

   ```sh
   printf '%s\n' '--#include "string.lua"' 'function main() end' > inc.lua
   v32lua --no-build-scripts inc.lua
   ```

   Un aviso de que `main()` no tiene `WAIT` no es problema. Un error que
   empieza por `--#include: could  not find  'string.lua'` significa que
   la biblioteca no está donde busca el compilador ([más abajo](#solución-de-problemas)).

4. **El emulador arranca** y puede abrir un archivo `.v32`. Tendrás uno
   en unos minutos.

5. **La cadena completa funciona.** Esta es la prueba de verdad, y es lo
   primero que hace el capítulo [3](03-hello-world.es.md).

## Solución de problemas

| Síntoma | Causa y solución |
|---|---|
| `v32lua: command not found` (`'v32lua' is not recognized...` en Windows) | La carpeta que lo contiene no está en el `PATH`, o el terminal se abrió antes de cambiarlo. Abre un terminal nuevo; compruébalo con `echo $PATH` (`echo %PATH%` en Windows). |
| `Make.sh` se detiene con `ERROR: v32lua is needed to build, but was not found in PATH` | Lo mismo, visto desde el script generado: comprueba primero que existe `v32lua`. |
| `assemble: command not found`, `packrom: command not found` | Las DevTools oficiales no están instaladas, o su carpeta no está en el `PATH` ([Paso 1](#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)). |
| `--#include: could not find 'x.lua' ...` seguido de una lista de sitios | El archivo no está en ninguno de los sitios enumerados en [Dónde encuentra v32lua su biblioteca de inclusión](#dónde-encuentra-v32lua-su-biblioteca-de-inclusión). Para la biblioteca estándar, ejecuta `sudo make sysinstall`, descomprime un zip de versión con `include/` junto al binario, o define `V32LUA_INCLUDE` apuntando a la carpeta `lib/`. |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` o `Could not open output file ... for writing` | El compilador crea las carpetas de salida que faltan para `-o`, así que esto significa que no pudo: sin permisos, un archivo con ese nombre o un disco de solo lectura. El motivo aparece después de los dos puntos. (Las demás herramientas, `png2vircon`, `wav2vircon`, `assemble` y `packrom`, no crean carpetas; el `Make.sh` generado las crea antes.) |
| `Make.sh exists and was not generated by v32lua; leaving it alone` | Un aviso, no un error: un `Make.sh` sin la marca de v32lua nunca se sobrescribe ([capítulo 4](04-build-pipeline.es.md#reglas-de-regeneración)). Añade `--no-build-scripts` para silenciarlo. |
| `Permission denied` al ejecutar `./Make.sh` | Se perdió el bit de ejecución (un zip u otro sistema de archivos). Ejecuta `chmod +x Make.sh`, o `bash Make.sh`. |
| `make` falla con un mensaje sobre `flex` o `bison` | El analizador léxico y el sintáctico incluidos en el repositorio parecían más antiguos que sus fuentes (se perdieron las fechas de los archivos en una copia o un archivo comprimido). Ejecuta `touch src/parser.c inc/parser.h`, espera un segundo, luego `touch src/lexer.c`, y vuelve a ejecutar `make`; o instala `flex` y `bison`. |
| `cmake` dice que no se admiten compilaciones dentro del árbol de código | Ejecuta `cmake -S . -B build` desde la raíz del proyecto. Borra el `CMakeCache.txt` y el `CMakeFiles/` que se acaban de crear en la raíz. |
| CMake se queja del compilador en Windows | MSVC no está soportado. Usa una shell MSYS2 MINGW64 y `-G "MSYS Makefiles"` ([más arriba](#windows-compilar-con-msys2-y-mingw)). |
| Después de `cmake --install --prefix X`, `--#include` sigue buscando en `/usr/local/...` | La ruta de la biblioteca se fija al *configurar*. Vuelve a ejecutar `cmake` con `-DCMAKE_INSTALL_PREFIX=X`. |
| El emulador informa de que no puede cargar el cartucho o la BIOS | Comprueba que le pasas un `.v32` (no un `.vbin` ni un `.asm`), y que la ruta de la BIOS del emulador está configurada; consulta su propia documentación. |
| La cadena de versión difiere de la de esta serie (`20261216-dev`) | Los documentos describen esa versión; las compilaciones más recientes pueden diferir en detalles. El [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md) enumera lo que cambió. |

Si te encuentras con algo que esta tabla no cubre, ejecuta el comando que
falla con `-v` (v32lua imprime cada etapa a medida que se ejecuta) y abre
una incidencia en el [repositorio de v32lua](https://github.com/wedge1020/v32lua/issues)
con la salida.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hola, mundo](03-hello-world.es.md) →

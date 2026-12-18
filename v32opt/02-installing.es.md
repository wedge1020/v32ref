[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

> **Itinerario:** todos.

Este capítulo instala v32opt y comprueba que funciona. v32opt es un único programa pequeño sin dependencias, así que la mayor parte del capítulo trata de decisiones que tomas una sola vez: un zip ya hecho o compilar desde el código fuente, dónde ponerlo, los dos scripts auxiliares que lo acompañan, el manual en tres idiomas y los conjuntos de pruebas para quien quiera comprobar la propia herramienta.

Los comandos de compilación, instalación y pruebas se ejecutaron en Linux, con v32opt `20261207-release`. Los pasos de macOS, Windows y BSD provienen de los propios archivos de compilación del proyecto y de su flujo de publicación, y están marcados como *no probado* donde no pude ejecutarlos.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Opción A: un zip de versión publicada](#opción-a-un-zip-de-versión-publicada)
- [Opción B: compilar desde el código fuente](#opción-b-compilar-desde-el-código-fuente)
  - [Conseguir el código fuente](#conseguir-el-código-fuente)
  - [Con make](#con-make)
  - [Instalar lo que compilaste](#instalar-lo-que-compilaste)
  - [Con CMake](#con-cmake)
  - [Con nada más que un compilador de C](#con-nada-más-que-un-compilador-de-c)
- [Opción C: el metaproyecto v32tools](#opción-c-el-metaproyecto-v32tools)
- [Los scripts auxiliares](#los-scripts-auxiliares)
- [Ponlo en tu PATH](#ponlo-en-tu-path)
- [El manual](#el-manual)
- [Los conjuntos de pruebas](#los-conjuntos-de-pruebas)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| | Se necesita para | ¿Obligatorio? |
|---|---|---|
| **v32opt** | todo lo de esta serie | sí |
| un compilador de C (`gcc` o `clang`) y `make` | compilar desde el código fuente | solo para la opción B |
| CMake 3.x | la compilación con CMake y su conjunto de pruebas `ctest` | no: basta con `make` |
| Python 3 | los scripts auxiliares y los arneses de pruebas de rendimiento y de pruebas | solo para eso (capítulos 14, 18, 20) |
| un compilador, un ensamblador y `packrom` | convertir el ensamblador optimizado en un cartucho | a partir del capítulo 4; el capítulo 3 no necesita ninguno |
| v32sim | medir y comparar compilaciones | a partir del capítulo 5 |

> [!NOTE]
> Por convención, las herramientas de la comunidad viven en una carpeta llamada `v32tools` junto a las `DevTools` oficiales: `/usr/local/Vircon32/v32tools` en Linux y macOS, `C:\Program Files\Vircon32\v32tools` en Windows. Los zips de las versiones publicadas de v32opt se desempaquetan con esa estructura y su instalación con CMake en Windows la usa; nada más la exige.

## Opción A: un zip de versión publicada

El proyecto v32opt genera un zip por sistema, llamado `v32opt-<version>-<os>-<arch>.zip`: Windows (`x86_64`, `arm64`), macOS (`x86_64` para Intel, `arm64` para Apple silicon), Linux (`x86_64`, `arm64`, y `armv7`, `armv8` para la Raspberry Pi), y OpenBSD y Haiku cuando esas compilaciones opcionales salen bien. Un `SHA256SUMS.txt` junto a ellos te permite comprobar una descarga:

```sh
sha256sum -c --ignore-missing SHA256SUMS.txt      # Linux; en macOS: shasum -a 256 -c
```

Cada zip se desempaqueta directamente en tu carpeta `v32tools`:

```text
v32opt                 (v32opt.exe on Windows)
v32prof.py             the helper scripts (zips from 20261204-dev on)
v32srcmark.py
LICENSE
docs/v32opt/           README.md, README.es.md, README.fr.md, USAGE.md,
                       doc/*.md (the technical notes), v32opt.1, v32opt.es.1, v32opt.fr.1
```

Busca en la [página de versiones publicadas](https://github.com/wedge1020/v32opt/releases) la versión que describe esta serie, `20261207-release`. Si no hay zip para tu sistema, usa la opción B: todas las versiones están también disponibles como código fuente.

*No probado aquí:* descargar y ejecutar los zips. En macOS, Gatekeeper puede bloquear la primera vez un binario descargado con un navegador; compilar desde el código fuente lo evita.

## Opción B: compilar desde el código fuente

### Conseguir el código fuente

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
git switch dev          # las versiones -dev viven en la rama dev
```

(*No ejecutado aquí*: este capítulo se hizo a partir de una copia del código fuente). Cualquier instantánea del árbol de código fuente funciona igual, por ejemplo un zip de él.

### Con make

`make` compila el binario en `bin/`:

```sh
$ make
make -C src
make[1]: Entering directory '.../v32opt/src'
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -MMD -MP -c main.c -o main.o
...
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -o ../bin/v32opt main.o args.o ... -lm
make[1]: Leaving directory '.../v32opt/src'
$ bin/v32opt --version
bin/v32opt 20261207-release
Assembly Optimizer targeting Vircon32 (v32opt) by Matthew Haas
  github: https://github.com/wedge1020/v32opt
```

(Acortado: hay una línea de `gcc` por archivo fuente, 40 en total). Tarda unos segundos y no imprime avisos. En Windows el binario es `bin/v32opt.exe`, compilado desde una shell MinGW de MSYS2 (*no probado*). En los BSD usa `gmake` (*no probado*).

### Instalar lo que compilaste

Hay dos objetivos de instalación, como en las demás v32tools.

**Para ti:** `make install` copia el binario a tu propio `~/bin` (o a `~/bin/bin.<arch>` si allí tienes una carpeta por arquitectura), creando `~/bin` si no existe, y pone los dos scripts auxiliares a su lado:

```sh
$ make install
Installing v32opt to ~/bin/ (created)
  with the helper scripts: v32prof.py v32srcmark.py
```

`make uninstall` vuelve a eliminar los tres archivos.

**Para todos:** `sudo make sysinstall` instala en `/usr/local/bin`, con la página de manual en `/usr/local/share/man/man1`. `PREFIX=` cambia la raíz y `DESTDIR=` lo prepara para un paquete; `DEST_LANG=es` o `DEST_LANG=fr` instala la página de manual en español o en francés con el nombre normal, para que `man v32opt` la muestre. Aquí con otro prefijo, para que no haga falta `sudo`:

```sh
$ make sysinstall PREFIX=/tmp/inst/usr
install -d /tmp/inst/usr/bin /tmp/inst/usr/share/man/man1
install -m 755 bin/v32opt /tmp/inst/usr/bin/v32opt
install -m 755 scripts/v32prof.py scripts/v32srcmark.py /tmp/inst/usr/bin/
install -m 644 man/v32opt.1 /tmp/inst/usr/share/man/man1/v32opt.1
Installed v32opt and v32prof.py v32srcmark.py to /tmp/inst/usr/bin and its manual page (en) to /tmp/inst/usr/share/man/man1
```

`sudo make sysuninstall` (con el mismo `PREFIX`) los elimina.

> [!NOTE]
> La instalación de los scripts auxiliares es nueva en `20261204-dev`. Con un v32opt más antiguo se quedan en el árbol de código fuente, como `scripts/v32prof.py` y `scripts/v32srcmark.py`; ejecútalos desde allí.

### Con CMake

CMake compila fuera del árbol de código fuente, en una carpeta propia, y es la compilación que debes usar en Windows. Un `cmake .` dentro del código fuente se rechaza, porque sobrescribiría el Makefile escrito a mano:

```sh
$ cmake .
CMake Error at CMakeLists.txt:31 (message):
  v32opt: in-source CMake builds are not supported -- they would overwrite
  the base Makefile.  Build in a separate directory:

      mkdir build && cd build && cmake ..
```

Hecho como dice, el paso de configuración imprime un resumen de dónde irá cada cosa:

```sh
$ mkdir build && cd build && cmake ..
...
-- ******** v32opt ********
-- Version: 20261207-release
-- Target OS: linux 64bit
-- Compiler: /usr/bin/cc
-- Build type: Release
-- Install prefix: /usr/local
--  * executable  -> bin
--  * scripts     -> bin (v32prof.py, v32srcmark.py)
--  * manual page -> share/man/man1 (language: en)
-- Configuring done (0.5s)
-- Generating done (0.0s)
-- Build files have been written to: .../v32opt/build
$ cmake --build .
...
[100%] Built target v32opt
$ ctest
...
100% tests passed, 0 tests failed out of 216
$ sudo cmake --install .
```

`ctest` ejecuta las pruebas rápidas que no necesitan ninguna otra herramienta de Vircon32 (alrededor de medio minuto). `cmake --install . --prefix DIR` instala en otro sitio, y `cmake --build . --target uninstall` deshace la última instalación. En Windows, desde una shell MinGW de MSYS2, el generador es `-G "MSYS Makefiles"`, y la instalación va a `<Program Files>\Vircon32\v32tools\v32opt.exe`, con el README y la página de manual en `v32tools\docs\v32opt\` (*no probado*). Visual C++ no puede compilar v32opt: le falta `getopt_long`.

### Con nada más que un compilador de C

El código fuente es C simple sin paso de configuración, así que un solo comando lo compila en cualquier parte:

```sh
gcc -O2 -Wall -Wextra -Wno-format-truncation -Iinc src/*.c src/peephole/*.c -o v32opt -lm
```

(Sin `-Wno-format-truncation`, gcc imprime diez avisos sobre longitudes de `snprintf`; son inofensivos, y los Makefiles los desactivan).

## Opción C: el metaproyecto v32tools

Si usas varias de las herramientas de la comunidad, el proyecto [v32tools](https://github.com/wedge1020/v32tools) compila e instala cualquier selección de ellas de una vez, con make o CMake, en Linux, los BSD, macOS y Windows:

```sh
make bootstrap TOOLS="v32as v32opt v32sim"      # descarga el código fuente (submódulos de git)
make build TOOLS="v32as v32opt v32sim"          # los compila
sudo make sysinstall TOOLS="v32as v32opt v32sim"
```

(*No ejecutado aquí*). Un `make` a secas allí imprime su ayuda. Su propia documentación (`docs/USAGE.md`) tiene los detalles, incluido `make import` para una herramienta que solo tienes como archivo comprimido. El resultado es el mismo v32opt que con la opción B.

## Los scripts auxiliares

Con v32opt vienen dos scripts de Python 3. Ninguno es necesario para optimizar; ninguno necesita nada fuera de la biblioteca estándar de Python.

| Script | Qué hace | Capítulo |
|---|---|---|
| `v32prof.py` | ensambla un programa, lo ejecuta en v32sim con el perfilador activado y escribe un *perfil por líneas* (cuántas veces se ejecutó cada línea del `.asm`) para `v32opt --profile` | 18 |
| `v32srcmark.py` | añade marcadores de línea de código fuente a la salida del compilador oficial, para que una compilación optimizada de C oficial se pueda seguir depurando por línea de C | 19 |

`v32prof.py` encuentra v32as y v32sim mediante las variables de entorno `V32AS` y `V32SIM`, si no en carpetas hermanas del árbol de código fuente de v32opt, y si no en tu `PATH`.

El árbol de código fuente también contiene `testing/bench/bench.py`, la herramienta de pruebas de rendimiento del [capítulo 18](18-tuning-profiles-and-benchmarks.es.md#benchpy). No se instala: trabaja con carpetas de pruebas de rendimiento que viven a su lado.

## Ponlo en tu PATH

Los scripts de compilación y los capítulos llaman a `v32opt` por su nombre. Comprueba que tu shell encuentra el que instalaste:

```sh
$ command -v v32opt
/home/you/bin/v32opt
```

Si no imprime nada, añade la carpeta de instalación a `PATH` en el archivo de arranque de tu shell (`~/.bashrc`, `~/.zshrc`, ...), por ejemplo `export PATH="$HOME/bin:$PATH"`, y abre una terminal nueva. En Windows, añade `C:\Program Files\Vircon32\v32tools` (o donde desempaquetaras el zip) a la variable de entorno `Path`.

> [!TIP]
> Los scripts de compilación que generan v32as, v32cc, v32c++ y v32lua toman el optimizador de una variable, `V32OPT`, antes de buscarlo en el `PATH` ([capítulo 4](04-the-optimized-twin.es.md)). Así es como pruebas un v32opt que acabas de compilar sin instalarlo: `V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh`, ejecutado en la carpeta de tu juego.

## El manual

`man v32opt` es la referencia completa: cada opción, cada pasada, los códigos de salida y ejemplos. La página existe en inglés, español y francés (`man/v32opt.1`, `man/v32opt.es.1`, `man/v32opt.fr.1`), igual que el README; lee una página en su sitio, sin instalarla, con `man ./man/v32opt.es.1`. Los zips de las versiones publicadas llevan las tres en `docs/v32opt/`.

`v32opt --help` imprime un resumen de dos páginas, y lo mismo hace `v32opt` sin argumentos (que entonces sale con código 1, como con cualquier otro error de uso).

Conviene conocer pronto los demás documentos del proyecto:

| Archivo | Qué es |
|---|---|
| `README.md` | cada pasada, con ejemplos, y cada opción |
| `USAGE.md` | la guía en lenguaje llano del propio autor: niveles, comprobación, ajuste, perfilado, pruebas de rendimiento |
| `doc/*.md` | notas técnicas: el formato de las pistas, los marcadores de código fuente, las pasadas de bucle, el análisis de vida |
| `ISSUES` | los límites conocidos y los problemas abiertos |
| `CHANGES.md` | lo que cambió cada versión |

## Los conjuntos de pruebas

No necesitas probar el optimizador para usarlo. Si lo compilas tú, o lo modificas, hay dos conjuntos.

`ctest` (en una compilación con CMake) ejecuta 247 pruebas rápidas que no necesitan nada más que v32opt. `make tests` ejecuta el conjunto unitario completo, parte del cual ensambla y ejecuta programas y por eso necesita otras herramientas: las DevTools oficiales (`assemble`, `packrom`) para una parte, y v32as y v32sim para otra. Las partes cuyas herramientas faltan se saltan con una nota, y el resto se sigue ejecutando:

```sh
$ make tests
...
testing: skipped (assemble and packrom of the stock Vircon32 DevTools are not in PATH)
...
PASS: long-lines
PASS: output-folders (10 checks)
PASS: promote
...
PASS: callee-save lint (249 runs)
PASS: trigger-max (632 runs)
testing: skipped 15 simulator tests (v32as and v32sim not found: set V32AS and V32SIM, build them next to this project, or put them on the PATH)
PASS: zero-test-comment (2 checks)
...
```

(Acortado. Que se salten las pruebas del simulador es nuevo en `20261204-dev`; antes, la primera de esas pruebas fallaba y `make tests` se detenía ahí. También lo son los nombres `make test` y `make check` para lo mismo, que es a lo que llama el `make test` del metaproyecto v32tools). El conjunto de marcadores de código fuente, casi al final, tarda varios minutos. El [capítulo 20](20-inside-v32opt.es.md#las-pruebas) explica los tipos de prueba.

## Comprueba tu instalación

| Comprobación | Comando | Qué esperar |
|---|---|---|
| se ejecuta | `v32opt --version` | `v32opt 20261207-release` (o más reciente) en la primera línea |
| es el que crees | `command -v v32opt` | la carpeta en la que lo instalaste |
| lee y escribe | `v32opt --help \| head -3` | la línea de uso |
| el manual | `man v32opt` | la página, con `v32opt 20261207-release` en su pie |
| los scripts (opcional) | `command -v v32prof.py` | junto a `v32opt` |

La prueba de verdad es el capítulo siguiente, que no necesita nada más.

## Solución de problemas

| Síntoma | Causa | Solución |
|---|---|---|
| `v32opt: command not found` | la carpeta de instalación no está en el `PATH` | [Ponlo en tu PATH](#ponlo-en-tu-path), o ejecútalo con su ruta completa |
| la versión es más antigua que la que instalaste | otra copia aparece antes en el `PATH` | `command -v v32opt` muestra cuál; elimínala o cambia el orden |
| `v32opt: cannot open input file 'game.asm': No such file or directory` (código 1) | carpeta o nombre de archivo incorrectos | ejecútalo desde la carpeta del archivo, o da la ruta |
| `cannot open output file 'obj/gameOpt.asm'` | un v32opt anterior a `20261128-dev`, que no creaba las carpetas que faltaban | `mkdir -p obj`, o actualiza |
| `in-source CMake builds are not supported` | `cmake .` en el árbol de código fuente | `mkdir build && cd build && cmake ..` |
| la compilación falla en `getopt_long` | Visual C++ | usa MSYS2 con MinGW |
| `make tests` dice `skipped` | no se encuentran las DevTools, o v32as y v32sim | es lo esperado sin ellas; define `V32AS` y `V32SIM` para ejecutar esas pruebas |
| `v32prof.py: command not found` | un v32opt anterior a `20261204-dev`, que no lo instalaba | ejecuta `scripts/v32prof.py` desde el árbol de código fuente |
| `man v32opt` no encuentra nada | instalado con `make install` (que no instala página de manual) | `man ./man/v32opt.1` desde el código fuente, o `sysinstall` |

Anterior: [Introducción](01-introduction.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Una primera optimización](03-first-optimization.es.md)

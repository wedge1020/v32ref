[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo instala v32sim, se asegura de que encuentra una BIOS y comprueba que puede ejecutar un cartucho. v32sim es un único programa sin más dependencias que GNU readline, y trae su propia BIOS, así que es un capítulo corto; la mayor parte trata de decisiones que más adelante te convendrá conocer (qué BIOS, dónde van los scripts auxiliares, qué página de manual).

Las órdenes de compilación, instalación y comprobación se ejecutaron en Linux. Los pasos para macOS, Windows y BSD salen de los propios archivos de compilación del proyecto y de su flujo de publicación, y están marcados como "no probado" donde no pude ejecutarlos.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Opción A: un zip de versión publicada](#opción-a-un-zip-de-versión-publicada)
- [Opción B: compilar desde el código fuente](#opción-b-compilar-desde-el-código-fuente)
  - [Con o sin flex y bison](#con-o-sin-flex-y-bison)
  - [Instalar lo que has compilado](#instalar-lo-que-has-compilado)
  - [Linux, macOS, Windows, BSD](#linux-macos-windows-bsd)
- [Qué BIOS](#qué-bios)
- [Las herramientas que construyen cartuchos](#las-herramientas-que-construyen-cartuchos)
- [Ponlo en tu PATH](#ponlo-en-tu-path)
- [El manual](#el-manual)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| | Para qué | ¿Obligatorio? |
|---|---|---|
| **v32sim** | todo lo de esta serie | sí |
| **GNU readline** | la edición de línea y el historial del prompt; v32sim está enlazado con ella | sí (una biblioteca de ejecución si usas un zip; los archivos de desarrollo para compilar) |
| un compilador de C y `make` | compilar desde el código fuente | solo para la opción B |
| `flex` y `bison` | regenerar los analizadores de órdenes | no: se incluyen copias generadas |
| **una forma de construir cartuchos** | los ejemplos: v32as, v32cc, v32lua o v32cxx, más el `packrom` oficial | sí, a partir del capítulo 3 |
| `StandardBios.v32` | la BIOS oficial con el logotipo | no: v32sim incluye **StubBios** |
| Python 3 | los scripts auxiliares de `tools/` (capítulo 17) | solo para ellos |

> [!NOTE]
> Por convención, las herramientas de la comunidad viven en una carpeta llamada `v32tools` junto a las `DevTools` oficiales: `/usr/local/Vircon32/v32tools` en Linux y macOS, `C:\Program Files\Vircon32\v32tools` en Windows. Los zips de versión de v32sim y su objetivo `sysinstall` siguen esa convención; nada te obliga a ella.

## Opción A: un zip de versión publicada

El proyecto v32sim genera un zip por sistema, llamado `v32sim-<version>-<os>-<arch>.zip`: Linux (`x86_64`, `arm64`, y `armv7-rpi`, `armv8-rpi` para la Raspberry Pi), macOS (`x86_64`, `arm64`), OpenBSD y Haiku cuando esas compilaciones salen bien, y una compilación experimental de Windows `x86_64`. Busca en la [página de versiones](https://github.com/wedge1020/v32sim/releases) la `20261207-release`, la versión que describe esta serie; si no aparece nada para tu sistema, usa la [opción B](#opción-b-compilar-desde-el-código-fuente).

Un zip se descomprime directamente en la carpeta `v32tools`. Generado aquí con el propio `make dist` del proyecto, el de Linux contiene:

```text
v32sim                          the program (v32sim.exe and the MSYS2 DLLs on Windows)
StubBios.v32                    the bundled BIOS, and its debug file
StubBios.vbin.debug
LICENSE
docs/v32sim/                    README and USAGE (English, Spanish, French), the man pages v32sim.1 .es.1 .fr.1
tools/v32sim/                   the helper scripts (chapter 17)
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32sim-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

**Deja `StubBios.v32` junto a `v32sim`**: es uno de los sitios donde v32sim busca una BIOS ([más abajo](#qué-bios)). Los scripts auxiliares encuentran `v32sim` mediante `$V32SIM` o tu `PATH`.

El programa necesita GNU readline en tiempo de ejecución. Las notas de versión del proyecto nombran los paquetes: `libreadline8` en Debian y Ubuntu, `readline` en Fedora y `brew install readline` en macOS (no se usa la libedit del sistema). En Windows las DLL necesarias vienen en el zip; déjalas junto a `v32sim.exe`. Windows, macOS y los BSD no se probaron aquí.

> [!NOTE]
> En **macOS**, un programa descargado puede ser rechazado la primera vez ("cannot be opened because the developer cannot be verified"). `xattr -d com.apple.quarantine v32sim` quita la marca de cuarentena. No probado en macOS.

## Opción B: compilar desde el código fuente

Necesitas un compilador de C (`gcc` o `clang`), `make` y los archivos de desarrollo de GNU readline.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                    # escribe bin/v32sim
make test               # opcional: las pruebas que no necesitan otras herramientas
bin/v32sim --version
```

```text
v32sim 20261207-release
```

`make test` ejecuta las baterías de pruebas que no necesitan nada más que el propio v32sim (la línea de órdenes, la BIOS incluida, el host nativo de v32dev); en la máquina usada para este capítulo terminó con `cli tests: 184 passed, 0 failed` y las demás baterías aprobadas. El `make check` completo necesita toda una cadena de herramientas y se describe en el capítulo 17.

Otros objetivos que pueden interesarte:

| Objetivo | Qué compila |
|---|---|
| `make` | la compilación normal, `-O2` con optimización en tiempo de enlace cuando el compilador la tiene (`make LTO=` la desactiva) |
| `make debug` | `-g -O0`, para depurar el propio v32sim |
| `make asan` | con AddressSanitizer y UBSan |
| `make clean` | borra `obj/` y el binario; ejecútalo cuando cambies entre las tres compilaciones de arriba, porque los objetos no se recompilan cuando solo cambian las opciones |
| `make dist` | el zip de versión de la [opción A](#opción-a-un-zip-de-versión-publicada), a partir de lo que has compilado |

> [!IMPORTANT]
> No añadas `-ffast-math` ni `-march=native` a las opciones. La GPU y las instrucciones de coma flotante deben dar el mismo último bit en todos los hosts; esas opciones sacrifican eso.

### Con o sin flex y bison

v32sim lee sus órdenes con un analizador léxico y un analizador sintáctico generados por `flex` y `bison` (dos pares: uno para el prompt y otro para el ensamblador en vivo del capítulo 8). Los archivos C generados están incluidos en el repositorio, en `gen/`. Cuando `make` encuentra `flex` y `bison`, los regenera; cuando no, copia `gen/`:

```text
cp gen/parser.h obj/parser.h
cp gen/asm_parser.h obj/asm_parser.h
cp gen/lexer.c obj/lexer.c
cp gen/parser.c obj/parser.c
cp gen/asm_lexer.c obj/asm_lexer.c
```

(Ese es el comienzo de un `make` sobre una copia recién clonada sin `flex` en el `PATH`). Así que solo necesitas `flex` y `bison` para cambiar un archivo `.l` o `.y`, tras lo cual `make gen` actualiza `gen/`. La gramática evita directivas propias de una versión concreta; el README del proyecto dice que funcionan los antiguos `bison` 2.3 y `flex` 2.5.35 que vienen con macOS. Aquí se compiló de las dos maneras: con flex 2.6.4 compilado a partir de su tarball de versión y bison 3.8.2, y desde `gen/`.

Si tampoco tienes `make`, `tools/build-nogen.sh [OUT_DIR]` compila todo con una sola orden `cc` a partir de `gen/`; lo usan los proyectos que se preparan su propia copia de v32sim.

### Instalar lo que has compilado

| Orden | Dónde va cada cosa |
|---|---|
| `make install` | el programa a `~/bin/` (o a `~/bin/bin.<arch>/` si esa carpeta existe); la BIOS a `~/.local/lib/v32sim/bios/`; los scripts auxiliares a `~/.local/lib/v32sim/tools/`; la página de manual a `~/.local/share/man/man1/v32sim.1.gz` |
| `sudo make sysinstall` | el programa a `/usr/local/bin/`; la BIOS a `/usr/local/Vircon32/v32tools/v32sim/bios/`; los scripts a `/usr/local/Vircon32/v32tools/v32sim/tools/`; la página de manual a `/usr/local/share/man/man1/` |
| `sudo make sysinstall PREFIX=/opt/v32 DESTDIR=/tmp/stage` | otro prefijo, preparado para empaquetar (también se pueden fijar `VROOT` y `MANDIR`) |
| `make install DEST_LANG=es` | la página de manual en español (`es`) o en francés (`fr`), instalada como `v32sim.1` para que `man v32sim` la muestre |
| `make uninstall`, `sudo make sysuninstall` | los vuelven a quitar |

`make install` con un directorio personal de prueba dio exactamente este árbol (la lista de scripts está abreviada):

```text
~/bin/v32sim
~/.local/lib/v32sim/bios/StubBios.v32
~/.local/lib/v32sim/bios/StubBios.vbin.debug
~/.local/lib/v32sim/tools/v32mkcart.sh
~/.local/lib/v32sim/tools/v32sim-peek.sh
~/.local/lib/v32sim/tools/...
~/.local/share/man/man1/v32sim.1.gz
```

y el programa instalado encontró allí su BIOS sin ninguna opción.

### Linux, macOS, Windows, BSD

Nombres de los paquetes para compilar (no probados aquí, salvo `gcc`, `make` y readline en la familia Debian):

```sh
# Debian, Ubuntu y derivadas
sudo apt install build-essential libreadline-dev
# Fedora y la familia Red Hat
sudo dnf install gcc make readline-devel
# Arch
sudo pacman -S base-devel readline
# añade flex y bison a cualquiera de ellas solo si vas a cambiar la gramática
```

**macOS.** El Makefile se ocupa de la diferencia en las bibliotecas de readline (en macOS las funciones de historial forman parte de readline). La libedit del sistema no sirve: instala GNU readline desde Homebrew e indícala, como hace el flujo de publicación del proyecto:

```sh
brew install readline
make READLINE_PREFIX="$(brew --prefix readline)"
```

No probado en macOS.

**Windows.** El flujo de publicación del proyecto compila un `v32sim.exe` experimental en el entorno POSIX de MSYS2 (no MinGW, ni Visual C++), y distribuye con él las DLL del entorno de ejecución de MSYS. Para compilarlo tú, abre el shell **MSYS** a secas de [MSYS2](https://www.msys2.org/) e instala lo que instala ese flujo, y luego compila como en Linux:

```sh
pacman -S --needed gcc make libreadline-devel ncurses-devel
make
```

No probado en Windows. Si trabajas en WSL, sigue los pasos de Linux.

**BSD y otros.** El flujo de publicación compila OpenBSD y Haiku compilando directamente los fuentes; `tools/build-nogen.sh` hace lo mismo con cualquier `cc`. No probado aquí.

## Qué BIOS

Toda ejecución necesita una BIOS. Sin `-B` (`--biosfile`), v32sim toma la primera de estas que exista:

1. el archivo indicado por la variable de entorno **`V32BIOS`**;
2. la **StandardBios** oficial, donde la instala el paquete del emulador: `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`;
3. la **StubBios.v32** incluida: junto al programa (un zip de versión), en `../bios/` (el `bin/` de una copia del código fuente), en `~/.local/lib/v32sim/bios/` (`make install`) o en `/usr/local/Vircon32/v32tools/v32sim/bios/` (`make sysinstall`).

`-v` (`--verbose`) imprime cuál ha cargado, entre sus otros mensajes de arranque:

```sh
$ v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
[v32sim] BIOS: /usr/local/Vircon32/v32tools/StubBios.v32
```

(Eso es el zip de versión descomprimido en `/usr/local/Vircon32/v32tools`. El `-` en lugar de un cartucho significa "sin cartucho": la BIOS se ejecuta sola. Las demás opciones la convierten en una ejecución corta sin prompt; el capítulo 9 las explica).

Así que en una máquina sin el emulador oficial, v32sim funciona sin más. En una máquina **con** él, v32sim elige StandardBios, y su logotipo tarda unos 250 fotogramas antes de que arranque tu cartucho. Las dos cosas son correctas, y las órdenes de todos los capítulos siguientes funcionan con cualquiera de ellas, pero los números de fotograma de las sesiones de esta serie son números de fotograma de StubBios. Para obtener los mismos números, haz que StubBios sea la primera que encuentre v32sim, en el archivo de arranque de tu shell:

```sh
export V32BIOS=/usr/local/Vircon32/v32tools/StubBios.v32      # donde descomprimiste el zip
# o ~/.local/lib/v32sim/bios/StubBios.v32 tras make install
```

y pasa `-B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32` en las ejecuciones en que quieras la de verdad. El capítulo 1 [describe](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas) en qué se diferencian.

> [!TIP]
> Cuando una ejecución se comporte en tu máquina de forma distinta que en un capítulo, comprueba primero la BIOS: `-v` y `grep BIOS:` como arriba.

## Las herramientas que construyen cartuchos

v32sim ejecuta cartuchos; otra cosa tiene que crearlos. Los ejemplos de esta serie se construyen con **v32as** y el **`packrom`** oficial, usando el script de compilación que escribe v32as, así que para los primeros capítulos necesitas esos dos. La [serie de v32as](../v32as/02-installing.es.md) los instala; cualquiera de las herramientas de las otras series ([v32cc](../v32cc/02-installing.es.md), [v32lua](../v32lua/02-installing.es.md), [v32cxx](../v32cxx/02-installing.es.md)) puede sustituir a v32as a partir del capítulo 7, donde los ejemplos vienen en todos los lenguajes.

Lo que importa para depurar es que la compilación pida **archivos de depuración**: `-g` en v32as (y en v32cc, v32lua y v32c++, que lo transmiten). Sin ellos v32sim sigue ejecutándolo todo, pero no conoce ningún nombre.

## Ponlo en tu PATH

Un programa se encuentra cuando su carpeta está en tu `PATH`. Los programas instalados con `sysinstall` en `/usr/local/bin` ya se encuentran; para un zip descomprimido, añade su carpeta.

**Linux y macOS.** Añade una línea al archivo de arranque de tu shell (`~/.bashrc` o `~/.profile` para bash, `~/.zshrc` para zsh) y abre un terminal nuevo:

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

`make install` pone el programa en `~/bin`, que muchos sistemas ya incluyen en el `PATH` cuando la carpeta existe al iniciar sesión; si después no se encuentra `v32sim`, añade `$HOME/bin` de la misma forma.

**Windows.** Abre *Start*, busca *Edit the system environment variables*, elige *Environment Variables*, selecciona `Path` en *User variables*, pulsa *Edit* y luego *New*, añade `C:\Program Files\Vircon32\v32tools` y abre un terminal **nuevo**.

## El manual

v32sim tiene tres documentos propios, y esta serie se apoya en ellos:

- `man v32sim`: todas las opciones, las variables de entorno, los archivos y los códigos de salida (en inglés; en español y francés con `DEST_LANG`, o como `v32sim.es.1` y `v32sim.fr.1` en la carpeta `docs/v32sim/` de un zip). Desde un zip, `man -l docs/v32sim/v32sim.1` lo lee sin instalarlo.
- `v32sim --help`: la lista de opciones, una pantalla por tema.
- **`help` en el prompt**: todas las órdenes, y `help COMMAND` para una de ellas. El capítulo [3](03-first-session.es.md#obtener-ayuda) lo muestra.

El [README](https://github.com/wedge1020/v32sim/blob/main/README.md) y el [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md) del proyecto contienen lo mismo que la página de manual, con más ejemplos.

## Comprueba tu instalación

Ejecuta esto en un terminal **nuevo**.

1. **v32sim se ejecuta.**

   ```sh
   $ v32sim --version
   v32sim 20261207-release
   ```

   Tu versión puede ser más reciente que la que describe esta serie.

2. **Encuentra una BIOS, y la BIOS se ejecuta.** Sin cartucho, la BIOS muestra su pantalla de "no hay cartucho" y se detiene; `--console` imprime el texto que quedó en la pantalla:

   ```sh
   $ v32sim -q -r -x --fast --max-frames=10 --console - </dev/null


     NO CARTRIDGE FOUND


     To play a game, please power off
     your console and insert a game
     cartridge compatible with Vircon32.
   $ echo $?
   0
   ```

   El código de salida 0 significa que la ejecución terminó en el `hlt` de la BIOS, como debe ser. StandardBios muestra el mismo texto, después de su logotipo.

3. **Es la BIOS que esperas.**

   ```sh
   v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
   ```

   debería nombrar `StubBios.v32` si fijaste `V32BIOS` como [arriba](#qué-bios), o si no hay ninguna StandardBios instalada.

4. **El prompt funciona.** Escribe `v32sim -` y pulsa Return. Deberías ver un rótulo de bienvenida, dos líneas que describen la primera instrucción de la BIOS y un prompt `v32sim>`. Escribe `help` y luego `quit`.

5. **Las herramientas de cartuchos funcionan.** `v32as --version` y `command -v packrom` deberían responder las dos. El capítulo 3 construye el primer cartucho.

## Solución de problemas

| Síntoma | Causa y solución |
|---|---|
| `v32sim: command not found` | Su carpeta no está en el `PATH`, o el terminal se abrió antes de que lo cambiaras. Abre un terminal nuevo; compruébalo con `echo $PATH`. |
| `error while loading shared libraries: libreadline.so.8` | Falta el entorno de ejecución de readline. Instala `libreadline8` (Debian, Ubuntu), `readline` (Fedora) o `brew install readline` (macOS). |
| `readline/readline.h: No such file or directory` al compilar | Faltan los archivos de *desarrollo* de readline: `libreadline-dev`, `readline-devel` o el `readline` de Homebrew. |
| `[ERROR] Could not open '/usr/local/Vircon32/Emulator/Bios/StandardBios.v32' for reading`, código de salida 11 | No se encontró ninguna BIOS en ningún sitio: la StubBios no está donde la busca v32sim (por ejemplo, un programa copiado lejos de su carpeta `bios/`). Deja `StubBios.v32` junto al programa, fija `V32BIOS` o pasa `-B FILE`. |
| El cartucho solo arranca tras unos 250 fotogramas | v32sim encontró StandardBios. No es un error; fija `V32BIOS` a la StubBios para coincidir con esta serie ([Qué BIOS](#qué-bios)). |
| `[ERROR] Could not open 'FILE' for reading`, código de salida 11 | El nombre del cartucho (o del archivo de `-B`) está mal. El código 21, en cambio, significa que el archivo existe pero no es un `.v32`. |
| v32sim parece colgarse tras `-r` | Está ejecutando el cartucho en tiempo real, y un bucle de juego nunca termina. Pulsa Ctrl-C para volver a un prompt, o añade `--max-frames=N`; el capítulo [3](03-first-session.es.md#detener-un-programa-en-ejecución) tiene más. |
| Una compilación falla con un mensaje sobre `flex` o `bison` después de editar un archivo `.l` o `.y` | Instálalos y ejecuta `make gen`; si no, no toques esos archivos y `make` usará `gen/`. |
| Los objetos parecen no recoger una opción cambiada | Ejecuta `make clean` al cambiar entre `make`, `make debug` y `make asan`. |

Si te encuentras con algo que esta tabla no cubre, vuelve a ejecutar la orden con `-v` y abre una incidencia en el [repositorio de v32sim](https://github.com/wedge1020/v32sim/issues) con la salida.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Una primera sesión](03-first-session.es.md) →

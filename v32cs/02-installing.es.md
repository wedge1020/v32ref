[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo pone v32cs en marcha en tu ordenador. v32cs se apoya en la cadena de herramientas de C, así que la mayor parte del trabajo es instalar lo que instala la [serie de v32cc](../v32cc/02-installing.es.md) y, después, añadir un comando con su entorno de ejecución y su biblioteca. El capítulo termina con una lista de comprobación y una tabla de los fallos que es más probable que encuentres (cada mensaje se provocó y se copió de una ejecución real).

No necesitas instalar nada para probar la serie: el IDE de [wedge1020.github.io/v32ref/v32cs](https://wedge1020.github.io/v32ref/v32cs/) ya trae las herramientas, y [Seguir los tutoriales en el IDE de v32emu](../v32emu-ide.es.md) explica qué cambia. Este capítulo es para compilar en tu propio ordenador.

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas oficiales y v32cc](#paso-1-las-herramientas-oficiales-y-v32cc)
- [Paso 2: v32cs](#paso-2-v32cs)
  - [Opción A: un zip de versión](#opción-a-un-zip-de-versión)
  - [Opción B: compilar desde el código fuente](#opción-b-compilar-desde-el-código-fuente)
  - [Dónde encuentra v32cs su entorno de ejecución y sus herramientas](#dónde-encuentra-v32cs-su-entorno-de-ejecución-y-sus-herramientas)
- [Paso 3: añade todo a tu PATH](#paso-3-añade-todo-a-tu-path)
- [La página de manual](#la-página-de-manual)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Necesaria para | ¿Obligatoria? |
|---|---|---|
| **`v32cs`** | traducir C# a C; ejecutar v32cc y v32as; escribir los scripts de compilación | sí |
| **el entorno de ejecución y la biblioteca** (`csrt.h`, `csrt.c`, tres archivos `.cs`) | se compilan dentro de los cartuchos | sí, vienen con v32cs |
| **`v32cc`** (20261224-dev o posterior) | compilar el C con `--hosted`; escribir la definición del cartucho | sí |
| **`v32as`** | ensamblar | sí |
| **`packrom`** | empaquetar el cartucho (DevTools oficiales) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (DevTools oficiales) | si el programa tiene líneas `#texture`, `#sound` o `#tone` |
| **Un emulador de Vircon32** | jugar con el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para las pruebas |
| **`v32sim`** | un simulador sin interfaz con capturas de pantalla, estadísticas de fotogramas y un depurador | opcional, se usa en toda esta serie |
| **`v32opt`** | el optimizador: las opciones `-O` y un gemelo optimizado de cada cartucho | opcional |

v32cs está escrito en C y para compilarlo solo necesita un compilador de C99 y `make`: nada de .NET. Sus pruebas (`make check`) necesitan además v32cc, v32as, v32sim y Python 3.

## Paso 1: las herramientas oficiales y v32cc

Sigue el [capítulo 2 de la serie de v32cc](../v32cc/02-installing.es.md) hasta su lista de comprobación: instala las DevTools y el emulador oficiales de Vircon32 ([Paso 1](../v32cc/02-installing.es.md#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)), v32cc ([Paso 2](../v32cc/02-installing.es.md#paso-2-v32cc)), v32as ([Paso 3](../v32cc/02-installing.es.md#paso-3-el-ensamblador)) y las herramientas opcionales ([Paso 4](../v32cc/02-installing.es.md#paso-4-herramientas-opcionales)). Si la lista de comprobación de v32cc se cumple, v32cs tiene todo aquello en lo que se apoya.

> [!NOTE]
> v32cs usa el modo **hosted** de v32cc (`--hosted`), que enlaza la biblioteca de C de v32cc, y funciones de v32cc que las versiones antiguas no tienen. Necesita v32cc 20261224-dev o posterior.

## Paso 2: v32cs

### Opción A: un zip de versión

Una compilación publicada de v32cs es un zip llamado `v32cs-VERSION-OS-ARCH.zip`, uno por sistema. El flujo de publicación del proyecto los genera, y `make dist` genera uno para la máquina en la que compilas. Cada uno se descomprime directamente en tu carpeta `v32tools`:

```text
/usr/local/Vircon32/v32tools/          (C:\Program Files\Vircon32\v32tools on Windows)
├── v32cs                              the translator (v32cs.exe on Windows)
├── include/v32cs/                     csrt.h, csrt.c, System.cs, Collections.cs, Vircon32.cs
├── LICENSE
└── docs/v32cs/                        README.md, CHANGELOG.md, docs/, man/
```

```sh
$ sudo unzip v32cs-VERSION-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
$ /usr/local/Vircon32/v32tools/v32cs --version
v32cs 20261224-dev
```

v32cs encuentra el entorno de ejecución y la biblioteca en `include/v32cs/`, a su lado, así que mantén juntas las dos cosas.

### Opción B: compilar desde el código fuente

El código fuente viene como `v32cs-project-YYYYMMDD.zip`. Las partes que importan después de compilar:

```text
v32cs/
├── bin/v32cs                 the translator, after make
├── lib/v32cs/                the run time (csrt.h, csrt.c) and the library (.cs)
├── man/man1/v32cs.1          the manual page
├── docs/SUBSET.md            the language
├── docs/USAGE.md             the command and the workflow
├── samples/                  hello.cs, and catch.cs, a small game
└── tests/                    make check
```

En Linux, macOS y los BSD:

```sh
$ cd v32cs
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -Wno-missing-field-initializers -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/v32cs --version
v32cs 20261224-dev
```

(En los BSD, usa `gmake`.) Para instalarlo con su entorno de ejecución y su página de manual:

```sh
$ sudo make sysinstall      # /usr/local/bin/v32cs, the run time in /usr/local/Vircon32/v32tools/include/v32cs,
                            # the docs in /usr/local/Vircon32/v32tools/docs/v32cs, the manual page in /usr/local/share/man
$ make install              # or into your home folder: ~/bin/v32cs, ~/share/v32cs/lib, ~/man, ~/share/doc/v32cs
```

`make sysuninstall` y `make uninstall` los quitan de nuevo. CMake también funciona, en una carpeta de compilación distinta de `build/`, que es la que usa el Makefile:

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake      # the same layout as make sysinstall
```

En Windows, compila en la shell MinGW de MSYS2 como describe el [capítulo de v32cc](../v32cc/02-installing.es.md#windows-compilar-con-msys2-y-mingw) para v32cc: `make` produce `bin/v32cs.exe`. Deja `lib\v32cs\` y `bin\` en su sitio, o usa `make dist` y descomprime su zip como en la opción A.

Para comprobar la compilación contra la consola, ejecuta las pruebas. Construyen un cartucho con cada programa de prueba, lo ejecutan en v32sim y comparan la pantalla de texto con la esperada:

```sh
$ make check
...
42 passed, 0 failed
```

### Dónde encuentra v32cs su entorno de ejecución y sus herramientas

`v32cs` busca su entorno de ejecución y su biblioteca:

1. en la carpeta que nombra `$V32CS_LIB`, si está definida;
2. junto al programa `v32cs`, en la primera de `../lib/v32cs/` (el árbol de fuentes), `include/v32cs/` (un zip de versión), `../Vircon32/v32tools/include/v32cs/` (`make sysinstall`) y `../share/v32cs/lib/` (`make install`) que los contenga;
3. en la carpeta para cuya instalación se compiló.

`v32cs --print-runtime-dir` muestra la carpeta que usa.

Cuando ejecuta v32cc, v32as o v32opt, usa, por este orden: `--cc=PATH`, `--as=PATH` o `--opt=PATH` en la línea de órdenes; `$V32CC`, `$V32AS` o `$V32OPT`; un programa con ese nombre en la misma carpeta que `v32cs`; y por último `PATH`.

## Paso 3: añade todo a tu PATH

Los scripts que escribe `v32cs` llaman por su nombre a `v32cs`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` y, si está, `v32opt`. Añade a tu `PATH` las carpetas que los contienen. Con las ubicaciones convencionales:

```sh
# ~/.bashrc, ~/.zshrc or ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows: System Properties, Environment Variables, Path; or for this window only:
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

Un zip de versión pone `v32cs` en la propia `v32tools`, así que añade también esa carpeta (`/usr/local/Vircon32/v32tools`, o `C:\Program Files\Vircon32\v32tools`). `make sysinstall` lo pone en `/usr/local/bin` y `make install` en `~/bin`.

## La página de manual

```sh
$ man v32cs                          # after make sysinstall (or make install, with ~/man on MANPATH)
$ man ./man/man1/v32cs.1             # from the source folder
$ man docs/v32cs/man/man1/v32cs.1    # from the v32tools folder of a release zip
```

La página enumera las opciones y las líneas de cartucho. El lenguaje está en `docs/SUBSET.md`, y la forma de trabajar en `docs/USAGE.md`.

## Comprueba tu instalación

Ejecuta cada línea; el comentario dice qué esperar.

```sh
$ v32cs --version                    # v32cs 20261224-dev
$ v32cs --print-runtime-dir          # the folder that holds csrt.h
$ v32cc --version                    # v32cc 20261224-dev or later
$ v32as --version                    # a version line
$ command -v packrom png2vircon wav2vircon    # three paths
$ v32sim --version                   # optional
```

Después compila el primer ejemplo del [capítulo 3](03-hello-world.es.md) a partir de los ejemplos de la serie:

```sh
$ cd examples/hello
$ v32cs hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

(`helloOpt.v32` está cuando `v32opt` está instalado.) Abre `bin/hello.v32` en el emulador, o ejecútalo sin interfaz con v32sim y mira la pantalla de texto:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

## Solución de problemas

| Mensaje | Causa | Solución |
|---|---|---|
| `v32cs: command not found` | su carpeta no está en `PATH` | [Paso 3](#paso-3-añade-todo-a-tu-path) |
| `v32cs: cannot find the library (lib/v32cs/System.cs); set V32CS_LIB` | `v32cs` se copió lejos de su entorno de ejecución | instálalo con `make sysinstall` o `make install`, mantén juntos el programa y su entorno de ejecución como en el zip o en el árbol de fuentes, o define `V32CS_LIB` con la carpeta que contiene `csrt.h` |
| `v32cs: cannot run v32cc` | v32cc no está en `PATH` (o `--cc`/`$V32CC` nombran algo que no existe) | instala v32cc, o apunta a él con `--cc=` |
| `v32cs: cannot run v32as` | lo mismo, con v32as | instala v32as, o apunta a él con `--as=` |
| `ERROR: packrom is needed to build, but was not found in PATH` (de `Make.sh`) | las DevTools no están en `PATH` | [Paso 3](#paso-3-añade-todo-a-tu-path) |
| `png2vircon: error: cannot open input file "nothere.png"` (de `Make.sh`) | una línea `#texture` nombra un archivo que no está | corrige la ruta; es relativa a la carpeta del archivo `.cs` |
| `v32cs: error: the program has no static Main method` | ningún archivo de la línea de órdenes lo tiene | nombra el archivo que tiene `static void Main()` |
| `bounce.cs:17: error: 'Ball' is not defined here` | falta un archivo fuente en la línea de órdenes | nombra todos los archivos: `v32cs bounce.cs Ball.cs ...` |
| `tl.cs:2: error: expected a class, struct, interface, enum or delegate, found 'var' (top-level statements are not supported: put them in static void Main())` | instrucciones fuera de una clase | ponlas en `static void Main()`, dentro de una clase |
| `t.cs:2: error: try/catch needs exceptions, which are off: compile with --exceptions` | `try`/`catch` sin la opción | añade `--exceptions` ([capítulo 15](15-saves-and-errors.es.md)) |

Los errores de tu programa son `ARCHIVO:LÍNEA: error: ...`, y no se escribe nada hasta que se corrigen.

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hello, world](03-hello-world.es.md) →

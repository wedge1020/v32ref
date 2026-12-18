[English](02-installing.md) | **Español** | [Français](02-installing.fr.md)

# 2. Instalación

Este capítulo pone V32BASIC en marcha en tu ordenador. V32BASIC se apoya en la cadena de herramientas de C, así que la mayor parte del trabajo es instalar lo que instala la [serie de v32cc](../v32cc/02-installing.es.md) y, después, añadir un comando y su biblioteca de ejecución. El capítulo termina con una lista de comprobación y una tabla de los fallos que es más probable que encuentres (cada mensaje se provocó y se copió de una ejecución real).

## Contenido

- [Lo que necesitas](#lo-que-necesitas)
- [Paso 1: las herramientas oficiales y v32cc](#paso-1-las-herramientas-oficiales-y-v32cc)
- [Paso 2: V32BASIC](#paso-2-v32basic)
  - [Opción A: un zip de versión](#opción-a-un-zip-de-versión)
  - [Opción B: compilar desde el código fuente](#opción-b-compilar-desde-el-código-fuente)
  - [Dónde encuentra v32basic su entorno de ejecución y sus herramientas](#dónde-encuentra-v32basic-su-entorno-de-ejecución-y-sus-herramientas)
- [Paso 3: añade todo a tu PATH](#paso-3-añade-todo-a-tu-path)
- [La página de manual](#la-página-de-manual)
- [Comprueba tu instalación](#comprueba-tu-instalación)
- [Solución de problemas](#solución-de-problemas)

## Lo que necesitas

| Herramienta | Necesaria para | ¿Obligatoria? |
|---|---|---|
| **`v32basic`** | traducir BASIC a C; ejecutar v32cc y v32as; escribir los scripts de compilación | sí |
| **`lib/v32basic/`** (`basrt.h`, `basrt.c`) | el entorno de ejecución de BASIC, compilado en cada cartucho | sí, viene con v32basic |
| **`v32cc`** (20261208 o posterior) | compilar el C con `--hosted`; escribir la definición del cartucho | sí |
| **`v32as`** | ensamblar | sí |
| **`packrom`** | empaquetar el cartucho (DevTools oficiales) | sí |
| **`png2vircon`**, **`wav2vircon`** | convertir imágenes y sonidos (DevTools oficiales) | si el programa usa `TEXTURE` o `SOUNDFILE` |
| **Un emulador de Vircon32** | jugar con el `.v32` | sí, para jugar; `v32sim` puede sustituirlo para las pruebas |
| **`v32sim`** | un simulador sin interfaz con capturas de pantalla, estadísticas de fotogramas y un depurador | opcional, se usa en toda esta serie |
| **`v32opt`** | un gemelo optimizado de cada cartucho, creado por el script de compilación | opcional |

V32BASIC está escrito en C (`-std=gnu99`) y para compilarlo solo necesita un compilador de C y `make`. Sus pruebas (`make check`) necesitan además v32cc, v32as y v32sim, y Python 3.

## Paso 1: las herramientas oficiales y v32cc

Sigue el [capítulo 2 de la serie de v32cc](../v32cc/02-installing.es.md) hasta su lista de comprobación: instala las DevTools y el emulador oficiales de Vircon32 ([Paso 1](../v32cc/02-installing.es.md#paso-1-las-herramientas-oficiales-de-vircon32-y-el-emulador)), v32cc ([Paso 2](../v32cc/02-installing.es.md#paso-2-v32cc)), v32as ([Paso 3](../v32cc/02-installing.es.md#paso-3-el-ensamblador)) y las herramientas opcionales ([Paso 4](../v32cc/02-installing.es.md#paso-4-herramientas-opcionales)). Si la lista de comprobación de v32cc se cumple, V32BASIC tiene todo aquello en lo que se apoya.

> [!NOTE]
> V32BASIC usa el modo **hosted** de v32cc (`--hosted`), que enlaza la biblioteca de C de v32cc: `malloc` y `free` gestionan las cadenas y los arrays de BASIC, y `<v32card.h>` gestiona la tarjeta de memoria. Cualquier v32cc a partir de 20261208 tiene ambas cosas.

## Paso 2: V32BASIC

### Opción A: un zip de versión

Una versión publicada de V32BASIC es un zip llamado `v32basic-project-YYYYMMDD.zip`. Contiene el código fuente; compílalo como en la Opción B. Las partes que importan después de compilar:

```text
v32basic/
├── bin/v32basic              el traductor, tras make
├── lib/v32basic/basrt.h      el entorno de ejecución, compilado en cada cartucho
├── lib/v32basic/basrt.c
├── man/man1/v32basic.1       la página de manual
├── docs/USAGE.md             el dialecto, en una sola página
├── samples/                  programas pequeños: classic.bas, guess.bas, shapes.bas, sprites.bas, catch.bas
└── tests/                    make check, y mkcart.py (un pequeño empaquetador de cartuchos para las pruebas)
```

### Opción B: compilar desde el código fuente

En Linux, macOS y los BSD:

```sh
$ cd v32basic
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/v32basic --version
V32BASIC 20261217-dev
```

(En FreeBSD y OpenBSD, usa `gmake`). Para instalarlo con su entorno de ejecución y su página de manual:

```sh
$ sudo make install                         # /usr/local/bin, /usr/local/lib/v32basic, /usr/local/share/man
$ make install PREFIX=$HOME/.local          # o en tu carpeta personal
```

En Windows, compila en la shell MinGW de MSYS2 tal como el [capítulo de v32cc](../v32cc/02-installing.es.md#windows-compilar-con-msys2-y-mingw) lo describe para v32cc: `make` produce `bin/v32basic.exe`. Mantén `lib\v32basic\` junto a `bin\` (consulta la sección siguiente).

Para comprobar la compilación con la consola, ejecuta las pruebas. Compilan cada programa de prueba en un cartucho, lo ejecutan en v32sim y comparan la pantalla de texto con lo esperado:

```sh
$ make check
...
26 passed, 0 failed
```

### Dónde encuentra v32basic su entorno de ejecución y sus herramientas

`v32basic` busca `basrt.h` y `basrt.c`:

1. en la carpeta que indique `$V32BASIC_LIB`, si está definida;
2. en `../lib/v32basic/` junto al programa `v32basic` (es decir, `bin/` y `lib/` del árbol de código fuente, o `/usr/local/bin` y `/usr/local/lib/v32basic` tras `make install`).

Cuando ejecuta v32cc y v32as (para `-o x.asm` o `-o x.vbin`), usa, por este orden: `--cc=PATH` y `--as=PATH` en la línea de comandos; `$V32CC` y `$V32AS`; un `v32cc` y un `v32as` en la misma carpeta que `v32basic`; y, por último, `PATH`.

## Paso 3: añade todo a tu PATH

Los scripts que escribe `v32basic` llaman por su nombre a `v32basic`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` y, si está, `v32opt`. Añade a tu `PATH` las carpetas que los contienen. Con las ubicaciones habituales:

```sh
# ~/.bashrc, ~/.zshrc o ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows: Propiedades del sistema, Variables de entorno, Path; o solo para esta ventana:
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

Si instalas V32BASIC en otro sitio, añade también su carpeta `bin`.

## La página de manual

```sh
$ man v32basic                       # tras make install
$ man ./man/man1/v32basic.1          # desde la carpeta del código fuente
```

La página lista las opciones. El dialecto completo, sentencia por sentencia, está en `docs/USAGE.md`.

## Comprueba tu instalación

Ejecuta cada línea; el comentario dice qué esperar.

```sh
$ v32basic --version                 # V32BASIC 20261217-dev
$ v32cc --version                    # v32cc 20261208-dev o posterior
$ v32as --version                    # v32as 20261207-release o posterior
$ command -v packrom png2vircon wav2vircon    # tres rutas
$ v32sim --version                   # opcional: v32sim 20261212-dev o posterior
```

Después compila el primer ejemplo del [capítulo 3](03-hello-world.es.md) a partir de los ejemplos de la serie:

```sh
$ cd examples/hello
$ v32basic hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32
```

Abre `bin/hello.v32` en el emulador: dice "Hello, world!" y, al cabo de un momento, "Press any key to continue". O ejecútalo sin interfaz con v32sim y mira la pantalla de texto:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

## Solución de problemas

| Mensaje | Causa | Solución |
|---|---|---|
| `v32basic: command not found` | su carpeta `bin` no está en el `PATH` | [Paso 3](#paso-3-añade-todo-a-tu-path) |
| `v32basic: cannot find the run-time library (basrt.h); set V32BASIC_LIB` | se copió `v32basic` lejos de su `lib/v32basic/` | instálalo con `make install`, mantén juntos `bin/` y `lib/`, o define `V32BASIC_LIB` con la carpeta que contiene `basrt.h` |
| `v32basic: cannot run v32cc` | v32cc no está en el `PATH` (o `--cc`/`$V32CC` nombran algo que no existe) | instala v32cc, o apunta `--cc=` hacia él |
| `v32basic: cannot run v32as` | lo mismo, para v32as | instala v32as, o apunta `--as=` hacia él |
| `ERROR: packrom is needed to build, but was not found in PATH` (de `Make.sh`) | las DevTools no están en el `PATH` | [Paso 3](#paso-3-añade-todo-a-tu-path) |
| `hello.bas:1: error: string without its closing quote` | un error en el programa | los errores tienen la forma `FILE:LINE: error: ...`; no se escribe nada hasta que se corrigen |
| el emulador no muestra nada | se empaquetó el `.vbin` sin su definición, o se abrió un cartucho antiguo | vuelve a compilar con `./Make.sh` y abre `bin/NAME.v32` |

---

← [1. Introducción](01-introduction.es.md) · [Índice](README.es.md) · [3. Hola, mundo](03-hello-world.es.md) →

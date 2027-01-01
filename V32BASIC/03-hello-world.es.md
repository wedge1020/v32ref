[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hola, mundo

En este capítulo construyes un cartucho que imprime "Hello, world!", y lo construyes dos veces para que veas cada paso una vez. Primero **a mano**: traducir el BASIC a C, compilar el C, ensamblarlo, escribir tú mismo la definición del cartucho, empaquetar el cartucho y ejecutarlo. Después dejas que `V32BASIC` haga el papeleo: la definición del cartucho y un script de compilación salen del código fuente. A continuación lees el C que escribió V32BASIC, y terminas con un segundo programa, un bucle de fotogramas que mueve texto con la cruceta.

Necesitas las herramientas del [capítulo 2](02-installing.es.md), con su [lista de comprobación](02-installing.es.md#comprueba-tu-instalación) superada. Los códigos fuente terminados están en [examples/hello/](examples/hello/). Los comandos y su salida son reales; las rutas absolutas se acortan a `.../`.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [El cartucho más pequeño](#el-cartucho-más-pequeño)
- [Constrúyelo a mano](#constrúyelo-a-mano)
  - [1. Traducir: de BASIC a C](#1-traducir-de-basic-a-c)
  - [2. Compilar: de C a ensamblador](#2-compilar-de-c-a-ensamblador)
  - [3. Ensamblar](#3-ensamblar)
  - [4. Describir el cartucho](#4-describir-el-cartucho)
  - [5. Empaquetar el cartucho](#5-empaquetar-el-cartucho)
  - [6. Ejecutarlo](#6-ejecutarlo)
- [Deja que V32BASIC haga el papeleo](#deja-que-v32basic-haga-el-papeleo)
- [Leer el C](#leer-el-c)
- [Hacer que se mueva](#hacer-que-se-mueva)
  - [En qué se convirtió el bucle de fotogramas](#en-qué-se-convirtió-el-bucle-de-fotogramas)
- [Siguientes pasos](#siguientes-pasos)

## Prepara una carpeta

Todo ocurre en una carpeta, con el código fuente dentro y todo lo que generan las herramientas guardado en dos carpetas a su lado: **`obj/`** para los productos intermedios (el C, el ensamblador, el programa, la definición del cartucho) y **`bin/`** para el cartucho terminado. Así, limpiar es `rm -rf obj bin`.

```sh
cd examples/hello
mkdir -p obj bin
```

## El cartucho más pequeño

Crea `hello.bas` (o abre [examples/hello/hello.bas](examples/hello/hello.bas)):

```basic
' hello.bas -- el cartucho de V32BASIC más pequeño (capítulo 3): una línea de texto.
'$TITLE: 'Hello, world'
PRINT "Hello, world!"
```

Tres líneas, y solo una de ellas hace algo:

- `'` inicia un comentario, como en QBasic.
- `'$TITLE: 'Hello, world'` es un **metacomando**: un comentario que lee el traductor. Da nombre al cartucho; el emulador muestra el nombre, y este va a la cabecera del cartucho. Sin él, el cartucho recibe el nombre del archivo.
- `PRINT` escribe en la pantalla de texto: 80 columnas por 24 filas de caracteres de 8 x 15 píxeles.

Cuando se ha ejecutado la última línea, el programa termina, igual que lo terminaría `END`: la pantalla muestra "Press any key to continue", y una tecla (o START en el mando 1) vuelve a arrancar el cartucho.

## Constrúyelo a mano

### 1. Traducir: de BASIC a C

```sh
$ V32BASIC hello.bas -o obj/hello.c
$ wc -l obj/hello.c
28 obj/hello.c
```

`V32BASIC` comprueba primero el programa entero. Si algo está mal, imprime `FILE:LINE: error: ...` y no escribe nada; si no, escribe un archivo C. La sección [Leer el C](#leer-el-c), más abajo, mira dentro.

### 2. Compilar: de C a ensamblador

```sh
$ v32cc --hosted -I "$(V32BASIC --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` enlaza la biblioteca de C de v32cc, que necesita el entorno de ejecución. `-I` indica la carpeta que contiene `basrt.h` y `basrt.c`, el entorno de ejecución de BASIC (`V32BASIC --print-runtime-dir` imprime la que usa el propio V32BASIC; en el árbol de código fuente es `lib/V32BASIC`): el archivo C incluye la cabecera al principio y el código al final, así que todo el cartucho es una sola unidad de traducción.

### 3. Ensamblar

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 45409 Dec 13 20:36 hello.asm
-rw-r--r-- 1 root root   513 Dec 13 20:36 hello.c
-rw-r--r-- 1 root root 14216 Dec 13 20:36 hello.vbin
```

¿14 KB para un solo `PRINT`? Casi todo es el entorno de ejecución: la pantalla de texto, el formato de los números, `INPUT`, el final con "Press any key". Un programa que usa menos de BASIC recibe menos de la biblioteca de C, pero la pantalla de texto siempre está. Es un coste fijo: el Pong de 500 líneas del [capítulo 10](10-tutorial-pong.es.md) ocupa 64 KB.

Los pasos 1 a 3 son un solo comando cuando la salida termina en `.vbin`:

```sh
$ V32BASIC hello.bas -o obj/hello.vbin
```

`V32BASIC` ejecuta él mismo v32cc y v32as, con el `-I` ya puesto. Así es como lo harás siempre; el camino largo es solo para mostrar lo que ocurre.

### 4. Describir el cartucho

`packrom` empaqueta un cartucho a partir de una definición en XML. Crea `obj/hello.xml`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Las rutas de la definición son relativas a la carpeta de la propia definición, así que aquí `hello.vbin` es `obj/hello.vbin`.

### 5. Empaquetar el cartucho

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 14344 Dec 13 20:34 hello.v32
```

El cartucho es el programa más una cabecera de 128 bytes con el título y la versión. `packrom` no crea `bin/`, y por eso la creaste al principio.

### 6. Ejecutarlo

**En el emulador oficial.** Carga `bin/hello.v32` con *Cartridge, Load cartridge...* y enciende la consola, o pásaselo en la línea de comandos:

```sh
Vircon32 bin/hello.v32
```

Tras el logotipo de la BIOS, arranca el cartucho:

![Hello, world! en gris, y Press any key to continue en amarillo, arriba a la izquierda de una pantalla negra](images/ch03-hello.png)

**En v32sim**, sin ventana. `--console` imprime la pantalla de texto cuando termina la ejecución:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

`-r` ejecuta de inmediato, `-q` mantiene callado el simulador, y `--max-frames=10` se detiene tras diez fotogramas. Esta serie usa v32sim para comprobar cada ejemplo; el [capítulo 6](06-game-loop-and-timing.es.md#medir) añade sus estadísticas de fotogramas y sus capturas de pantalla.

## Deja que V32BASIC haga el papeleo

Escribir la definición a mano cansa enseguida, y un juego nombra texturas y sonidos que tienen que aparecer en ella. Pídela con `--rom-xml`:

```sh
$ rm -rf obj bin
$ V32BASIC hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
Make.bat  Make.sh  hello.bas  move.bas  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Aparecieron tres cosas:

- **`obj/hello.xml`**, la definición que escribiste a mano en el paso 4, escrita por v32cc a partir de lo que dice el programa: su `'$TITLE`, su `'$VERSION` (1.0 si no tiene) y los archivos que nombran sus `TEXTURE` y `SOUNDFILE`.
- **`obj/helloOpt.xml`**, lo mismo para el gemelo optimizado que crea el script de compilación cuando `v32opt` está instalado.
- **`Make.sh`** y **`Make.bat`**, scripts de compilación para Linux y macOS y para Windows. Ejecutan todos los pasos, del BASIC al cartucho:

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32
```

```bat
Make.bat
```

A partir de ahora el ciclo es: editar el `.bas`, ejecutar `./Make.sh`, ejecutar el cartucho. Vuelve a ejecutar la línea `V32BASIC ... --rom-xml` solo cuando el programa empiece a nombrar archivos nuevos, ya que el script se escribe a partir de lo que nombra el programa. El [capítulo 4](04-the-build-pipeline.es.md) lee el script línea a línea.

## Leer el C

Nunca necesitas leer el C que escribe V32BASIC, pero hacerlo una vez le quita el misterio a todo esto. Aquí está `obj/hello.c`, sin los marcadores `#line` que hacen que los mensajes de v32cc apunten a `hello.bas`:

```c
/* Generated by V32BASIC 20270101-release from hello.bas. Build with v32cc --hosted. */
#define BAS_TMP_WORDS 16384
#define BAS_GOSUB_DEPTH 64
#title "Hello, world"
#include "basrt.h"

static const bas_datum bas_data_table[] = {
    {0, "", 0}
};
static const int bas_data_count = 0;

int main(void)
{
    int _tm = 0;
    bas_init(1);
    bas_ps(BAS_LIT(13, "Hello, world!"));
    bas_pnl();
    goto proc_exit;
proc_exit:
    bas_end();
    return 0;
}

#include "basrt.c"
```

- `#title` es la forma propia de v32cc de dar nombre a un cartucho: el metacomando `'$TITLE` se convirtió en él, y v32cc lo copia en la definición.
- `BAS_TMP_WORDS` y `BAS_GOSUB_DEPTH` son los tamaños del espacio temporal para cadenas y de la pila de `GOSUB`, fijados por las opciones del mismo nombre ([capítulo 5](05-basic-on-vircon32.es.md#cadenas-sin-recolector-de-basura)).
- `bas_data_table` es donde van las sentencias `DATA`; este programa no tiene ninguna.
- `PRINT "Hello, world!"` se convirtió en dos llamadas: imprimir una cadena (`bas_ps`) y terminar la línea (`bas_pnl`), porque el `PRINT` no tiene `;` al final. `BAS_LIT(13, ...)` es una constante de cadena que conoce su longitud, así que no cuesta memoria en tiempo de ejecución.
- El código a nivel de módulo es `main`. Su final es `bas_end()`, que muestra "Press any key to continue" y espera.

## Hacer que se mueva

Un programa que imprime y termina es un programa de QBasic. Un juego es un bucle que dibuja una imagen nueva en cada fotograma. Aquí está el más pequeño: texto que la cruceta del mando 1 mueve por la pantalla ([examples/hello/move.bas](examples/hello/move.bas)):

```basic
' move.bas -- capítulo 3: texto que mueve la cruceta del mando 1, redibujado en cada fotograma.
'$TITLE: 'Hello, mover'
'$VERSION: '1.0'
CONST SPEED = 4                     ' píxeles por fotograma
CONST MAXX = 520, MAXY = 340        ' 640 - 12 letras de 10 píxeles; 360 - una fila de 20 píxeles
x = 260: y = 170
DO
    IF PAD(0) THEN x = x - SPEED    ' PAD(botón) vale -1 mientras se mantiene el botón: 0 izquierda, 1 derecha,
    IF PAD(1) THEN x = x + SPEED    ' 2 arriba, 3 abajo
    IF PAD(2) THEN y = y - SPEED
    IF PAD(3) THEN y = y + SPEED
    IF x < 0 THEN x = 0
    IF x > MAXX THEN x = MAXX
    IF y < 0 THEN y = 0
    IF y > MAXY THEN y = MAXY
    CLS
    DRAWTEXT (x, y), "HELLO, WORLD"
    VSYNC                           ' muestra este fotograma y espera al siguiente
LOOP
```

Hay cuatro palabras nuevas de la consola:

| | |
|---|---|
| `PAD(button)` | -1 (verdadero) mientras se mantiene pulsado un botón del mando 1; si no, 0. Los botones se numeran 0 izquierda, 1 derecha, 2 arriba, 3 abajo, y luego A, B, X, Y, L, R y START ([capítulo 8](08-input.es.md)). |
| `CLS` | borra la pantalla, aquí a negro |
| `DRAWTEXT (x, y), t$` | escribe texto en una posición en píxeles con la fuente propia de la consola, de 10 x 20 píxeles por letra ([capítulo 7](07-graphics.es.md#texto)) |
| `VSYNC` | muestra la imagen dibujada hasta el momento y espera al siguiente fotograma, una sexagésima de segundo después |

El bucle nunca termina, así que el programa nunca llega a "Press any key". En cada fotograma lee el mando, mueve la posición, borra la pantalla y dibuja el texto en el nuevo sitio. Mantener pulsada la cruceta lo mueve cuatro píxeles por fotograma, 240 píxeles por segundo.

Compílalo de la misma manera:

```sh
$ V32BASIC move.bas -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(La línea de `V32BASIC` reescribió `Make.sh` para `move.bas`: los scripts compilan el programa para el que se escribieron por última vez). En v32sim, un guion de botones sustituye a tus manos. `--input='RIGHT@1-25'` mantiene pulsado RIGHT del fotograma 1 al 25, y `--screenshot-at` guarda una imagen:

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD en blanco, a la derecha del centro de una pantalla negra](images/ch03-move.png)

### En qué se convirtió el bucle de fotogramas

El C del bucle (de `V32BASIC --no-line-markers move.bas -o obj/move.c`) es lo que habrías escrito en C:

```c
    gX_s = 260.0;
    gY_s = 170.0;
    for (;;) {
        if (bas_pad(0, 0)) {
            gX_s = (gX_s - ((float)((4))));
        }
        ...
        bas_cls();
        bas_drawtext(gX_s, gY_s, BAS_LIT(12, "HELLO, WORLD"), 0, 1, 0, 0);
        bas_vsync();
    }
```

`x` se convirtió en una variable global de C, `gX_s`. El `_s` indica SINGLE: en BASIC, un nombre sin sufijo de tipo es un flotante de 32 bits, como lo era en QBasic. Las posiciones en píxeles son números enteros, y la aritmética entera es más barata en esta CPU, así que los juegos ponen `DEFINT A-Z` al principio, lo que convierte en INTEGER todo nombre sin sufijo. El [capítulo 5](05-basic-on-vircon32.es.md) explica los tipos.

## Siguientes pasos

- El [capítulo 4](04-the-build-pipeline.es.md) desmonta la compilación: metacomandos, la definición, los scripts, texturas y sonidos.
- O salta al [capítulo 6](06-game-loop-and-timing.es.md) para el bucle de fotogramas, y luego al [capítulo 10](10-tutorial-pong.es.md) para un juego completo.

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. El proceso de compilación](04-the-build-pipeline.es.md) →

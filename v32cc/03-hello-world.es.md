[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hola, mundo

En este capítulo construyes un cartucho que escribe "HELLO, WORLD" en una pantalla azul, y lo construyes de tres formas para que veas cada paso una vez. Primero **a mano**: compilar el C a ensamblador, ensamblarlo, escribir tú mismo la definición del cartucho, empaquetarlo y ejecutarlo. Después con el **ensamblador oficial**, para ver por qué hay dos sintaxis de ensamblador. Después dejas que v32cc haga el papeleo: la definición del cartucho y un script de compilación salen del código fuente. Tras eso lees el ensamblador que v32cc escribió para `main`, descubres qué pasa cuando `main` retorna y terminas con un segundo programa que mueve el texto con la cruceta.

Necesitas las herramientas del [capítulo 2](02-installing.es.md), con su [lista de comprobación](02-installing.es.md) superada. Los fuentes terminados están en [examples/hello/](examples/hello/) y los listados de abajo están recortados de esos archivos. Las órdenes y su salida son reales; las rutas absolutas se acortan a `.../`.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [El cartucho más pequeño](#el-cartucho-más-pequeño)
  - [El programa, línea a línea](#el-programa-línea-a-línea)
- [Constrúyelo a mano](#constrúyelo-a-mano)
  - [1. Compilar: de C a ensamblador](#1-compilar-de-c-a-ensamblador)
  - [2. Ensamblar: de ensamblador a un programa](#2-ensamblar-de-ensamblador-a-un-programa)
  - [3. Describir el cartucho](#3-describir-el-cartucho)
  - [4. Empaquetar el cartucho](#4-empaquetar-el-cartucho)
  - [5. Ejecutarlo](#5-ejecutarlo)
- [Con el ensamblador oficial](#con-el-ensamblador-oficial)
- [Deja que v32cc haga el papeleo](#deja-que-v32cc-haga-el-papeleo)
  - [Un título en el código fuente](#un-título-en-el-código-fuente)
  - [El script de compilación](#el-script-de-compilación)
  - [El gemelo optimizado](#el-gemelo-optimizado)
- [Leer el ensamblador generado](#leer-el-ensamblador-generado)
  - [El código de arranque](#el-código-de-arranque)
  - [main, línea a línea](#main-línea-a-línea)
  - [Cómo es una llamada](#cómo-es-una-llamada)
- [void main e int main](#void-main-e-int-main)
- [Hacer que se mueva](#hacer-que-se-mueva)
- [Siguientes pasos](#siguientes-pasos)

## Prepara una carpeta

Todo ocurre en una carpeta, con el código fuente dentro y todo lo que generan las herramientas guardado en dos carpetas a su lado: **`obj/`** para los subproductos (el ensamblador, el programa, la definición del cartucho) y **`bin/`** para el cartucho terminado. Limpiar es entonces `rm -rf obj bin`. (El [capítulo 4](04-the-build-pipeline.es.md#estructuras-de-proyecto) habla de esta y otras estructuras.) Trabaja en la carpeta `hello` de los ejemplos:

```sh
cd examples/hello
mkdir -p obj bin
```

Para la compilación manual necesitas el `mkdir`: `packrom` no creará `bin/` por ti. (El script de compilación generado sí lo hace, como verás.) El primer programa solo incluye las cabeceras oficiales de Vircon32, así que también puedes escribirlo en una carpeta vacía.

## El cartucho más pequeño

Un cartucho necesita tres cosas: borrar la pantalla, dibujar algo y decirle a la consola que el fotograma ha terminado. Crea `hello.c` (o abre [examples/hello/hello.c](examples/hello/hello.c)):

```c
// hello.c: el cartucho más pequeño. Borra la pantalla, escribe una línea, termina el fotograma.
#include "video.h"
#include "time.h"

#title "Hello, world"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### El programa, línea a línea

- **`#include "video.h"`** y **`"time.h"`** son las cabeceras propias de la consola, que vienen con v32cc (los mismos archivos que usan las herramientas oficiales de Vircon32). `video.h` tiene `clear_screen`, `print_at` y los nombres de los colores; `time.h` tiene `end_frame`. No son una biblioteca que se enlaza: contienen el *código fuente* de esas funciones, escrito con un poco de ensamblador en línea alrededor de los puertos de la consola. v32cc las compila con tu programa y, como verás en el listado, conserva solo las que tu programa alcanza.
- **`#title "Hello, world"`** no es C. Es una *indicación de cartucho*, que v32cc lee cuando le pides que escriba la definición del cartucho, y que en otro caso ignora. No interviene en la compilación manual; [más abajo](#un-título-en-el-código-fuente) se gana su sitio.
- **`void main( void )`** es el punto de entrada. El código de arranque llama a `main`; no hay nada más (ni `argc`, ni `argv`, ni sistema operativo). El `main` de un juego es un bucle infinito, porque cuando `main` retorna la consola se detiene ([más abajo](#void-main-e-int-main)).
- **`while( 1 )`** es el *bucle de fotogramas*: todo lo que hay dentro ocurre una vez por fotograma, 60 veces por segundo.
- **`clear_screen( color_blue )`** llena la pantalla con un color. Los colores son palabras de 32 bits con la forma `0xAABBGGRR` (alfa, azul, verde, rojo), y `color_blue` es uno de los nombres de `video.h`. La pantalla **no** se borra automáticamente: lo que dibujaste en el último fotograma se queda hasta que dibujes encima, así que casi todos los programas empiezan su fotograma borrando.
- **`print_at( 260, 170, "HELLO, WORLD" )`** dibuja texto con la fuente integrada de la BIOS. La posición está en píxeles desde la esquina superior izquierda de la pantalla (x hacia la derecha, y hacia abajo), e indica la esquina superior izquierda de la primera letra. Cada carácter mide **10 x 20** píxeles, así que 12 letras ocupan 120 píxeles de ancho: empezar en x = 260 las centra en una pantalla de 640 píxeles, e y = 170 centra una fila de 20 píxeles en una de 360. La cadena termina en cero y un `'\n'` dentro de ella empieza una línea nueva. La fuente es la textura de la BIOS ([asmref: texto de la BIOS](../asmref.es.md#texto-de-la-bios)); cómo funciona el texto se trata en el [capítulo 7](07-graphics.es.md).
- **`end_frame()`** espera al siguiente fotograma. Por debajo es la instrucción `wait` ([asmref: cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)): la CPU se detiene hasta que la consola empieza un fotograma, 60 veces por segundo. Todo lo que dibujaste desde el último `end_frame` se muestra como una sola imagen. Sin ella, el bucle redibujaría tan deprisa como permita la CPU, y la mayoría de esas imágenes nunca se verían. El [capítulo 6](06-game-loop-and-timing.es.md) trata de esta única línea.

Eso es un cartucho completo. Ahora, a construir uno a partir de él.

## Constrúyelo a mano

El camino del archivo C a un cartucho tiene cuatro estaciones. Aquí recorres cada una tú mismo, una vez; después de este capítulo, un único script lo hace.

```mermaid
flowchart LR
    c["hello.c"] -->|"v32cc"| asm["obj/hello.asm"]
    asm -->|"v32as"| vbin["obj/hello.vbin"]
    xml["obj/hello.xml<br/>(lo escribes tú)"] -->|"packrom"| rom["bin/hello.v32"]
    vbin -.->|"nombrado en el XML"| xml
```

### 1. Compilar: de C a ensamblador

```sh
$ v32cc hello.c -o obj/hello.asm
$ ls obj
hello.asm
```

`v32cc` no dice nada cuando tiene éxito. `-o` nombra la salida; sin ella, el ensamblador se escribiría junto al código fuente como `hello.asm`. Si falta una carpeta en la ruta de `-o`, se crea, así que `-o obj/hello.asm` funciona incluso antes de haber creado `obj/`. El archivo es texto: 2249 bytes de ensamblador, que [leemos más abajo](#leer-el-ensamblador-generado).

### 2. Ensamblar: de ensamblador a un programa

```sh
$ v32as obj/hello.asm
$ ls -l obj
-rw-r--r-- 1 root root 2249 Nov 29 11:18 hello.asm
-rw-r--r-- 1 root root  700 Nov 29 11:18 hello.vbin
```

El ensamblador convierte el texto en código máquina, un archivo `.vbin` ("Vircon binary"): el programa como palabras de 32 bits, listo para colocarse al principio de la memoria de programa del cartucho. Por defecto escribe el nombre de su entrada con la extensión `.vbin`, aquí `obj/hello.vbin`. (`-o` indicaría otra cosa.)

### 3. Describir el cartucho

El `.vbin` es solo el programa. Un cartucho también tiene un título, una versión y las texturas y sonidos que usa el programa, y `packrom` se entera de todo eso por un pequeño archivo XML, la **definición de la ROM**. Escribe `obj/hello.xml`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

Cada elemento tiene una función:

| Elemento | Qué dice |
|---|---|
| `<rom-definition version="1.0">` | La raíz. Su `version` es la **versión de Vircon32** para la que se escribió el archivo (no la tuya); `packrom` rechaza una definición más nueva que las herramientas. `1.0` es correcto para todos los cartuchos actuales. |
| `<rom type="cartridge" ... />` | Qué tipo de ROM es: `cartridge` o `bios` (`v32cc -b` construye una BIOS, [capítulo 18](18-advanced-features.es.md)). |
| `title="Hello, world"` | El nombre que muestra la consola para el cartucho. Como máximo **63 caracteres**; `packrom` rechaza uno más largo. |
| `version="1.0"` | La versión de *tu* cartucho, que muestra el emulador. Deben ser dos números con un punto entre ellos (`1.0`, `0.3`): `packrom` rechaza `2` o `1.x`. |
| `<binary path="hello.vbin" />` | El programa. La ruta es **relativa al archivo XML**, no al sitio desde donde ejecutas `packrom`, y por eso el XML vive en `obj/` junto al `.vbin`. |
| `<textures />` | La lista de archivos de imagen (`.vtex`) que lleva el cartucho. El nuestro no tiene ninguno: solo usa la fuente de la BIOS. |
| `<sounds />` | Lo mismo para los sonidos (`.vsnd`). Ninguno. |

> [!IMPORTANT]
> `packrom` exige que `<textures>` y `<sounds>` **existan**, aunque estén vacíos. Busca ambos elementos antes de mirar lo que contienen, y se detiene con `Cannot find element <textures> inside <rom-definition>` (y luego lo mismo para `<sounds>`) si falta alguno. `<textures />` y `<textures></textures>` son el mismo elemento. Es el error más común de las definiciones escritas a mano, y una de las razones por las que v32cc escribe el archivo por ti.

Los capítulos posteriores añaden líneas `<texture path="..." />` y `<sound path="..." />`. Su **orden** importa: la primera textura es la textura 0, la segunda la textura 1, y el programa se refiere a ellas por esos números (el [capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho) muestra cómo v32cc mantiene sincronizados los números y el XML).

### 4. Empaquetar el cartucho

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 828 Nov 29 11:18 hello.v32
```

`packrom` lee la definición, carga el `.vbin` (y las texturas y sonidos, si los hay) y escribe el archivo del cartucho: una cabecera con el título y la versión, y después el programa y los recursos. 828 bytes: nuestro programa de 700 bytes más la cabecera. No crea `bin/`, y por eso ejecutaste `mkdir -p bin` al principio.

### 5. Ejecutarlo

**En el emulador oficial.** Carga `bin/hello.v32` con *Cartridge, Load cartridge...* y enciende la consola, o pásalo en la línea de órdenes:

```sh
Vircon32 bin/hello.v32
```

La consola arranca pasando por el logotipo de la BIOS, que tarda unos cuatro segundos, y luego empieza tu cartucho: texto blanco sobre una pantalla azul.

![HELLO, WORLD en blanco sobre una pantalla azul](images/ch03-hello.png)

**Sin interfaz, con `v32orun`.** El simulador `v32sim` incluye un ejecutor que no necesita ventana, que es lo que usa un script (o este tutorial) para comprobar un cartucho. `-g` registra cada orden de la GPU:

```sh
$ v32orun --bios $V32_BIOS --cart bin/hello.v32 -f 400 -g | grep 'pt=(260,170)' | head -1
F250 GPU DrawRegion tex=-1 reg=72 pt=(260,170) sx=1 sy=1 ang=0 mul=FFFFFFFF blend=20 src=(81,62)-(90,81) hot=(81,62) SCREEN=(260.00,170.00 10.00x20.00)
```

`--bios` nombra el archivo de la BIOS (el de tu instalación oficial: `StandardBios.v32`), `--cart` el cartucho, y `-f 400` ejecuta 400 fotogramas. La línea dice: en el fotograma 250, se ordenó a la GPU dibujar la región 72 de la textura -1 (la fuente de la BIOS, donde el número de región es el código del carácter: 72 es `H`) en (260, 170), de 10 x 20 píxeles. **El fotograma 250** es el primer fotograma del cartucho: el logotipo de la BIOS ocupa los fotogramas anteriores. No hay que configurar nada para verlo: la `H` está exactamente donde la pidió `print_at( 260, 170, ... )`.

> [!TIP]
> El mismo ejecutor programa el mando (`-p "300:Right=1;330:Right=-1"` mantiene Right desde el fotograma 300 al 330) y `v32shot` hace capturas de los fotogramas elegidos. El [capítulo 17](17-debugging.es.md) cubre ambos; las capturas de esta serie salen de ellos.

Has construido un cartucho. Cuatro órdenes y un archivo escrito a mano; el resto del capítulo hace cada una de ellas más pequeña.

## Con el ensamblador oficial

La salida predeterminada de `v32cc` está escrita para `v32as`. Si solo tienes las herramientas oficiales, el `assemble` oficial lee el mismo programa en el dialecto que conoce. Pídeselo a v32cc con `--standard`:

```sh
$ mkdir -p std
$ v32cc --standard hello.c -o std/hello.asm
$ assemble std/hello.asm -o std/hello.vbin
$ cmp obj/hello.vbin std/hello.vbin && echo identical
identical
```

Los dos ensambladores han producido **los mismos bytes**, que es justo la idea: los dos archivos de ensamblador son dos formas de escribir el mismo programa. Lo único que cambia es cómo está escrito el archivo. Compara el final de `main` en los dos archivos:

```text
        default (v32as)                       --standard (assemble)
        ---------------                       ---------------------
__function_main:                      __function_main:
  push BP                               push BP
  ...                                   ...
.for_9_start:                         __for_9_start:
  ...                                   ...
  jmp .for_9_start                      jmp __for_9_start
.for_9_end:                           __for_9_end:
.return:                              __function_main_return:
  mov SP, BP                            mov SP, BP
```

El ensamblador oficial tiene un único espacio de nombres plano para las etiquetas, así que cada etiqueta que necesita una función debe ser única en todo el programa y v32cc tiene que incluir en ella el nombre de la función (`__function_main_return`, `__function_print_at_return`). v32as tiene **etiquetas locales**: un nombre que empieza por un punto pertenece a la función que tiene encima, así que cada función puede tener su propio `.return` y su propio `.for_9_start`. También tiene `%define` y `%ifndef`, que v32cc usa para nombrar las variables globales. La sintaxis mejorada es la predeterminada porque es más corta y, sobre todo, legible; la sintaxis estándar está ahí para que nunca te veas obligado a instalar nada más que las herramientas oficiales. Los [capítulos sobre el ensamblador de la serie de v32as](../v32as/README.es.md) describen las extensiones; el [capítulo 4](04-the-build-pipeline.es.md#v32as-o-el-assemble-oficial) muestra cómo elegir el ensamblador para toda la compilación (`--assembler`, `V32CC_ASSEMBLER`) y comprueba la afirmación en un programa más grande.

`--asm-syntax=standard` es la forma larga de `--standard`; `--asm-syntax=enhanced` es la predeterminada.

> [!NOTE]
> Todo lo que viene después del ensamblador (el XML, `packrom`, el emulador) es idéntico para las dos sintaxis. A partir de aquí, el capítulo usa la predeterminada.

## Deja que v32cc haga el papeleo

Fíjate en lo que escribiste a mano: el XML tiene el título, la versión, el nombre del `.vbin` (que elegiste en la línea de `v32as`) y las listas de texturas y sonidos (que deben coincidir con los números que usa el programa). Cada uno de esos datos ya lo conoce el compilador, o se le puede indicar en el código fuente.

### Un título en el código fuente

La línea que lleva desde el principio debajo de las inclusiones es todo el trabajo:

```c
#title "Hello, world"
```

`#title` es una **indicación de cartucho**: una línea que no es C, que v32cc saca del programa y usa para describir el cartucho. (Hasta ahora nada pedía una definición, así que nada la usaba, y v32cc compiló el archivo sin rechistar.) Hay cuatro (`#title`, `#version`, `#texture`, `#sound`) y el [capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho) las cubre todas. Ahora pide también la definición, con `--rom-xml`:

```sh
$ rm -rf obj bin
$ v32cc hello.c -o obj/hello.asm --rom-xml obj/hello.xml
$ ls -R
.:
Make.bat  Make.sh  hello.c  obj

./obj:
hello.asm  hello.xml  helloOpt.xml
```

Han aparecido tres cosas nuevas. `obj/hello.xml` es la definición de la ROM que escribiste a mano; `Make.sh` y `Make.bat` son scripts de compilación, escritos junto al código fuente; y `obj/helloOpt.xml` es la definición de un gemelo optimizado, que se explica [más abajo](#el-gemelo-optimizado). Este es `obj/hello.xml`:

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

Es el tuyo, con los elementos vacíos escritos completos y el binario nombrado según la salida: `-o obj/hello.asm` implica `hello.vbin` en la misma carpeta. Sin `#title`, el título sería el nombre de la salida sin extensión (`hello`), y sin `#version` la versión es `1.0`.

### El script de compilación

`Make.sh` ejecuta toda la cadena, exactamente las órdenes que escribiste, con comprobaciones alrededor:

```sh
$ ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin obj
bin:
hello.v32  helloOpt.v32

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.asm  helloOpt.vbin  helloOpt.xml
```

(Si el shell dice "permission denied", ejecútalo una vez como `bash Make.sh`.) El núcleo del script, que es un archivo que puedes leer entero:

```sh
mkdir -p bin
mkdir -p obj
...
"$V32CC" hello.c -o obj/hello.asm --rom-xml obj/hello.xml --no-build-scripts || abort_build
...
v32as -c obj/hello.asm -o obj/hello.vbin || abort_build
...
"$PACKROM" obj/hello.xml -o bin/hello.v32 || abort_build
```

Se mueve a su propia carpeta (para poder ejecutarse desde cualquier sitio), crea las carpetas que las herramientas no crean, vuelve a compilar (con `--no-build-scripts`, para no reescribirse a sí mismo), ensambla y empaqueta. Si falla cualquier paso, el script se detiene con `BUILD FAILED` y el mensaje de la herramienta que ha fallado justo encima. Antes de todo eso comprueba que se encuentran `v32cc`, `v32as` y `packrom`, y dice cuál falta si no es así. `Make.bat` es el mismo script para el Símbolo del sistema de Windows (`goto :failed` donde el shell tiene `abort_build`). El [capítulo 4](04-the-build-pipeline.es.md#makesh-paso-a-paso) lee ambos línea a línea y cubre las opciones que eligen dónde van y qué ensamblador usan.

A partir de aquí, todos los programas de esta serie se compilan exactamente con esta receta, ejecutada en la carpeta de su ejemplo:

```sh
v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh
```

y el cartucho es `bin/NAME.v32`.

> [!NOTE]
> Cada ejecución de `v32cc` que escribe una definición reescribe `Make.sh` y `Make.bat` para **ese** programa. Cuando una carpeta contiene varios programas, como `examples/hello/`, el script siempre compila el último que compilaste. Es inofensivo una vez que lo sabes, y es la razón de que los ejemplos de los capítulos posteriores sean un programa por carpeta. (Un script que no escribió v32cc nunca se sobrescribe: [capítulo 4](04-the-build-pipeline.es.md#la-regla-de-generated-by-v32cc).)

### El gemelo optimizado

Si `v32opt` está instalado, el script ha hecho más de lo que le pediste: junto a `hello.v32` hay un `helloOpt.v32`. El script pasó el optimizador sobre el ensamblador (`v32opt -O3 obj/hello.asm -o obj/helloOpt.asm`), lo ensambló y lo empaquetó con `obj/helloOpt.xml`, que es la misma definición con el binario `helloOpt.vbin` y el título `Hello, world [optimized]`. Compara:

| | normal | gemelo optimizado |
|---|---|---|
| ensamblador | 2249 bytes | 1535 bytes |
| programa (`.vbin`) | 700 bytes | 508 bytes |
| cartucho (`.v32`) | 828 bytes | 636 bytes |

v32cc en sí no optimiza (lo dice en `--help`); el optimizador es una herramienta aparte que lee y reescribe el ensamblador. En el `main` del gemelo, la llamada a `clear_screen` se ha convertido en las dos instrucciones `out` de las que constaba la función, y la llamada a `end_frame` en un simple `wait`: las funciones diminutas se pegan dentro de quien las llama, y las que ya nadie llama se descartan. Ambos cartuchos hacen lo mismo en pantalla. Si `v32opt` no está instalado, el script dice `note: v32opt not used -- skipping the optimized (Opt) build` y sigue con el normal; lo mismo hace si lo ejecutas como `NO_OPT=1 ./Make.sh`. El [capítulo 18](18-advanced-features.es.md) trata de la optimización; el [capítulo 4](04-the-build-pipeline.es.md#el-gemelo-optimizado) muestra la parte del script.

## Leer el ensamblador generado

Abre `obj/hello.asm`. Esto es en lo que se convirtió tu bucle de tres líneas, y leerlo una vez desmitifica todo lo que hace el compilador después. Son unas 130 líneas, en tres partes: el **arranque**, las **funciones** (las de la biblioteca y luego las tuyas) y los **datos de solo lectura**.

### El código de arranque

Las primeras líneas del archivo:

```asm
; program start section
  call __function_main
  hlt

; location of global variables
```

Esto es todo lo que se ejecuta antes que tu programa. La consola empieza a ejecutar en la primera instrucción del cartucho, así que el compilador pone ahí una entrada diminuta: llamar a `main` y, si retorna, `hlt` (detener la CPU, [asmref: HLT](../asmref.es.md#hlt)). Ni sistema operativo ni entorno de ejecución: lo primero que hace el cartucho es llamar a tu función.

Si el programa tuviera variables globales, primero vendrían unas pocas instrucciones que ponen a cero sus palabras, y si alguna tuviera un valor inicial (`int counter = 5;`), seguiría una segunda llamada: `call __global_scope_initialization`, una función escrita por el compilador que guarda los valores iniciales en la RAM antes de que empiece `main`. `hello.c` no tiene globales, así que no aparece ninguna de las dos cosas.

### main, línea a línea

Este es `main` del listado, con notas:

```asm
__function_main:
  push BP                       ; guarda el puntero de marco del llamante
  mov BP, SP                    ; BP = el marco de esta función
  isub SP, 3                    ; reserva 3 palabras (la mayor llamada que se hace abajo)
.for_9_start:                   ; el bucle while( 1 ); etiqueta local, con punto delante
  mov R0, -65536                ; color_blue: 0xFFFF0000
  mov [SP], R0                  ; argumento 0 de clear_screen, en [SP]
  call __function_clear_screen
  mov R0, 260
  mov [SP], R0                  ; print_at argumento 0: x
  mov R0, 170
  mov [SP+1], R0                ;          argumento 1: y
  mov R0, __literal_string_0
  mov [SP+2], R0                ;          argumento 2: la dirección de la cadena
  call __function_print_at
  call __function_end_frame     ; sin argumentos
.for_9_continue:
  jmp .for_9_start              ; de vuelta al principio del bucle
.for_9_end:
.return:
  mov SP, BP                    ; descarta el marco
  pop BP
  ret                           ; vuelve al código de arranque, que detiene la CPU
```

Nombres. Cada función de C `f` se convierte en la etiqueta `__function_f`, y el doble guion bajo la separa de las etiquetas que tú podrías escribir en ensamblador en línea. Las etiquetas que empiezan por un punto son locales a la función que tienen encima, así que cada función tiene su propio `.return`. El número del bucle, 9, es un contador que el compilador lleva para todos los bucles e `if` del archivo; tu `while( 1 )` aparece como una etiqueta de estilo `for` porque dentro del compilador los bucles son una sola construcción. La etiqueta `.for_9_end` no tiene ningún salto hacia ella: el bucle nunca termina.

El marco. `push BP`, `mov BP, SP` e `isub SP, 3` son el *prólogo* que tiene toda función: guardar el puntero de marco anterior, crear uno nuevo y reservar espacio debajo. Las variables locales viven en `[BP-1]`, `[BP-2]`, etc.; aquí no hay ninguna, así que las tres palabras reservadas son el **área de argumentos salientes**: espacio en la parte baja del marco donde las llamadas hechas desde `main` ponen sus argumentos. Tres palabras, porque la llamada más grande (`print_at`) tiene tres argumentos. El epílogo del final (`mov SP, BP`, `pop BP`, `ret`) se escribe aunque este `main` nunca llegue a él, porque es un bucle infinito: el compilador no busca esas cosas, y ese es el tipo de restos para el que está el optimizador.

El color. `-65536` es `0xFFFF0000` leído como un número con signo: alfa 255, azul 255, verde y rojo 0. `color_blue` es una macro para esa palabra, y la constante se pliega directamente en un `mov`. En esta máquina todo es una palabra, así que no hay diferencia entre un `int` y un color.

### Cómo es una llamada

Las llamadas siguen la **convención de llamada** que comparten el compilador oficial, v32cc y el ensamblador escrito a mano ([asmref: convención de llamada](../asmref.es.md#convención-de-llamada)); esto es lo que supone en el listado:

| Paso | Quién | Qué |
|---|---|---|
| 1 | llamante | evalúa cada argumento en un registro y guarda el argumento *i* en `[SP+i]` |
| 2 | llamante | `call __function_f` (apila la dirección de retorno y salta) |
| 3 | llamada | `push BP` / `mov BP, SP`: el argumento *i* está ahora en `[BP+2+i]` (`[BP]` es el `BP` guardado, `[BP+1]` la dirección de retorno) |
| 4 | llamada | pone el resultado, si lo hay, en `R0` |
| 5 | llamada | `mov SP, BP` / `pop BP` / `ret` |

Ningún registro sobrevive a una llamada: el llamante guarda lo que aún necesita en su propio marco. El área de argumentos se reserva una sola vez, en el prólogo, así que, a diferencia de la secuencia de manual del asmref, no hay un `iadd SP, n` después de cada llamada.

Puedes ver el extremo receptor en `print_at`, que también está en el archivo (recortado):

```asm
__function_print_at:
  push BP
  mov BP, SP
  isub SP, 4                    ; 2 variables locales + 2 palabras para las llamadas que hace
  ...
.for_3_start:                   ; para cada carácter de la cadena
  mov R0, [BP+4]                ; argumento 2: el puntero a la cadena, text
  mov R0, [R0]                  ; el carácter al que apunta
  jf R0, .for_3_end             ; el 0 final termina el bucle
  ...
  mov R0, [BP+2]                ; argumento 0: x
  mov [SP], R0
  mov R0, [BP+3]                ; argumento 1: y
  mov [SP+1], R0
  call __function_draw_region_at
  mov R0, [BP+2]
  iadd R0, 10                   ; el siguiente carácter está 10 píxeles a la derecha
  mov [BP+2], R0
  ...
```

Ese es el `print_at` de `video.h`, compilado con tu programa: para cada palabra de la cadena selecciona la región de la fuente de la BIOS con ese código de carácter y la dibuja, avanzando 10 píxeles a la derecha (y, con un `'\n'`, volviendo a la x inicial y bajando 20 píxeles). `[BP+2]`, `[BP+3]` y `[BP+4]` son los tres argumentos que `main` guardó en `[SP]`, `[SP+1]` y `[SP+2]`: los dos lados de la misma convención. La biblioteca no tiene ningún estatus especial. Es C.

La **cadena** es lo último del archivo:

```asm
; read-only data
__literal_string_0:
  string "HELLO, WORLD"
```

`"HELLO, WORLD"` se puso en los datos de solo lectura del cartucho, bajo una etiqueta que inventó el compilador, y `main` cargó su **dirección** (`mov R0, __literal_string_0`) para pasarla como `text`. La directiva `string` guarda un carácter por palabra, seguido de una palabra a cero, y por eso `print_at` puede recorrerla con `[R0]` e `iadd R0, 1` (el [capítulo 5](05-c-on-vircon32.es.md) trata de `char` y las cadenas). No se copia nada a la RAM: la cadena vive en el cartucho, y `print_at` la lee de ahí.

> [!NOTE]
> ¿Qué funciones hay en el archivo? Siete: `select_texture`, `get_selected_texture`, `select_region`, `clear_screen`, `draw_region_at`, `print_at` y `end_frame`, más `main`. `video.h` y `time.h` definen decenas de funciones, pero v32cc solo escribe las que el programa alcanza desde `main`: `print_at` necesita los selectores de textura y región y `draw_region_at`, y nada más. El `compile` oficial las escribe todas, se llamen o no. (`-k NAME` conserva una, `--print-kept` enumera las que sobrevivieron: [capítulo 14](14-multi-file-projects.es.md).)

## void main e int main

Las herramientas oficiales quieren `void main( void )`, y el código de arriba también. v32cc acepta además la forma que se enseña en cualquier curso de C, `int main( void )`. Pruébalo con un programa cuyo `main` *retorna*, [examples/hello/returns.c](examples/hello/returns.c):

```c
// returns.c: qué pasa cuando main retorna. Dibuja tres fotogramas y luego retorna.
#include "video.h"
#include "time.h"

#title "main returns"

int main( void )
{
    int frame;

    for( frame = 0; frame < 3; frame++ )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "MAIN IS RETURNING" );
        end_frame();
    }
    return 42;
}
```

El `return 42` se compila al final del listado: `mov R0, 42` (el resultado va en `R0`, como en todas las funciones), y luego el epílogo habitual y `ret`. Eso aterriza en el código de arranque, en la instrucción que sigue a `call __function_main`: el `hlt`. Ejecútalo y pide al ejecutor el estado de la máquina al final (`-f 400` fotogramas, sin `-g`):

```sh
$ v32orun --bios $V32_BIOS --cart bin/returns.v32 -f 400 | tail -2
STATUS HALT frames=253 cycles=38394 ip=20000003 overruns=0 gpu_dropped=0
REGS R0=0000002A R1=00000003 R2=000000FB ...
```

La consola se **detuvo** tras 253 fotogramas (250 de la BIOS y 3 nuestros, los tres que dibujó el bucle), el puntero de instrucción está en `20000003`, la tercera palabra del cartucho (el `hlt`), y `R0` contiene `0x2A`, que es 42: el valor de retorno, en un registro que nadie leerá. La pantalla conserva la última imagen, y no pasa nada más; el emulador muestra un "MAIN IS RETURNING" congelado. No hay sistema operativo al que entregar el 42, así que `int main` no aporta nada respecto a `void main`, salvo que el código C existente compila sin cambios.

> [!TIP]
> El `main` de un juego no debería retornar. Si quieres un estado de "el programa ha terminado", haz que sea un estado del bucle que sigue llamando a `end_frame()` ([capítulo 6](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida)). Retornar deja la consola detenida con el último fotograma en pantalla, y la única salida es reiniciarla.

## Hacer que se mueva

Un juego necesita un estado que cambie. El segundo programa, [examples/hello/move.c](examples/hello/move.c), hace que el texto siga la cruceta del primer mando y lo mantiene dentro de la pantalla:

```c
// move.c: el texto sigue la cruceta del mando 0 y se queda en la pantalla.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

#define SPEED 4         // píxeles por fotograma
#define MAX_X 520       // 640 píxeles - 12 letras * 10 píxeles
#define MAX_Y 340       // 360 píxeles - una fila de 20 píxeles

// Mantiene value dentro de [low, high].
static int clamp( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

int main( void )
{
    int x = 260;
    int y = 170;
    int dx;
    int dy;

    while( 1 )
    {
        // lee la cruceta del primer mando: dx, dy valen -1, 0 o 1
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );

        x = clamp( x + dx * SPEED, 0, MAX_X );
        y = clamp( y + dy * SPEED, 0, MAX_Y );

        clear_screen( color_blue );
        print_at( x, y, "HELLO, WORLD" );
        end_frame();
    }
}
```

Compílalo y ejecútalo con la misma receta (sustituye el `Make.sh` de `hello`, como decía la nota de arriba):

```sh
v32cc move.c -o obj/move.asm --rom-xml obj/move.xml && ./Make.sh
```

Lo nuevo:

- **`#include "input.h"`** trae las funciones del mando de la cabecera oficial. La consola tiene hasta cuatro mandos, y el puerto de entrada lee **el seleccionado**: `select_gamepad( 0 )` elige el primero (los mandos se numeran desde 0). Seleccionarlo en cada fotograma no es estrictamente necesario con un solo mando, pero es barato y mantiene el código correcto cuando llega un segundo jugador ([capítulo 8](08-input.es.md)).
- **`gamepad_direction( &dx, &dy )`** escribe la cruceta en dos variables como -1, 0 o 1: `dx` vale -1 para la izquierda y 1 para la derecha, `dy` vale -1 para arriba y 1 para abajo (y crece hacia abajo, como en la pantalla). Recibe **punteros**, así que la llamada pasa las *direcciones* de `dx` y `dy`: la función escribe a través de ellas. (La izquierda gana a la derecha y arriba gana a abajo si se mantienen ambas.) La cabecera también tiene las lecturas directas, `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()`, `gamepad_button_a()` y compañía, y `gamepad_is_connected()`; el [capítulo 8](08-input.es.md) cubre lo que devuelven.
- **`static int clamp(...)`** es una función de C normal marcada como `static`. El compilador oficial no conoce la palabra clave (se detiene con `identifier "static" has not been declared`), así que, si vienes de él, la nota de abajo explica lo que hace. Los números 520 y 340 son el tamaño de la pantalla menos el tamaño del texto, para que el texto se detenga en los bordes en lugar de salirse de la pantalla.
- El **estado** son dos variables locales, `x` e `y`, que conservan sus valores de un fotograma a otro porque el bucle `while` nunca sale de `main`. El fotograma tiene la forma sobre la que se construyen todos los capítulos posteriores: *leer la entrada, actualizar, borrar, dibujar, `end_frame`*.

> [!NOTE]
> **Qué significa `static`.** C le da a esta palabra clave dos funciones, según dónde aparezca.
>
> - **Delante de una función o de una variable global**, `static` limita el nombre al archivo en el que está escrito. Sin ella, una función o una variable global es *externa*: todos los archivos `.c` del programa pueden verla y llamarla, y dos archivos que definan ambos un `clamp` chocan al enlazar el programa (`error: duplicate definition of 'clamp' (first defined in a.c:1)`). Con `static`, cada archivo puede tener su propio `clamp` privado, y los demás archivos no pueden llamarlo por accidente. También le dice al compilador que nada fuera de este archivo usa la función, así que, si este archivo tampoco la llama, el enlazado puede eliminarla del cartucho, y `-Wall` avisa de ello (`warning: static function 'clamp' is defined but not used [-Wunused-function]`). En un programa de un solo archivo, como este, `static` no cambia nada en cómo se ejecuta el programa; deja constancia de la intención "esto es un ayudante de este archivo", que empieza a importar en un [proyecto de varios archivos](14-multi-file-projects.es.md).
> - **Delante de una variable local dentro de una función**, `static` cambia *cuánto tiempo* vive la variable, no quién puede verla. Una variable local normal se crea cada vez que se llama a la función y se pierde cuando retorna. Una variable local `static` se crea una vez, antes de que empiece `main`, vive en la RAM como una global durante toda la ejecución y conserva su valor de una llamada a la siguiente. Su inicializador se ejecuta una vez, no en cada llamada:
>
>   ```c
>   // Devuelve 1, luego 2, luego 3, ... en llamadas sucesivas.
>   int next_id( void )
>   {
>       static int last = 0;    // una sola copia, puesta a 0 una vez, conservada entre llamadas
>       last = last + 1;
>       return last;
>   }
>   ```
>
>   Es la forma limpia de dar a una función un contador o una caché sin crear una variable global que el resto del programa pueda cambiar.
>
> El compilador oficial no tiene ninguno de los dos significados: toda función y variable global que compila es visible para todo el programa, y una variable local que deba sobrevivir entre llamadas tiene que convertirse en global. El [capítulo 5](05-c-on-vircon32.es.md#enums-switch--static-e-inline) muestra `static` e `inline` juntos y lo que le falta al dialecto oficial.

Para verlo hacer algo sin un mando, programa uno. Esto mantiene Right durante los 30 fotogramas a partir del fotograma 300, luego Up durante 20 fotogramas, e imprime dónde se dibuja la primera letra cada 8 fotogramas:

```sh
$ v32orun --bios $V32_BIOS --cart bin/move.v32 -f 400 -g -p "300:Right=1;330:Right=-1;330:Up=1;350:Up=-1" \
      | grep 'reg=72 ' | awk '{print $1,$6}' | awk 'NR%8==1' | head -14
F250 pt=(260,170)  F258 pt=(260,170)  F266 pt=(260,170)  F274 pt=(260,170)
F282 pt=(260,170)  F290 pt=(260,170)  F298 pt=(260,170)  F306 pt=(284,170)
F314 pt=(316,170)  F322 pt=(348,170)  F330 pt=(380,170)  F338 pt=(380,138)
F346 pt=(380,106)  F354 pt=(380,90)
```

El texto se queda quieto hasta el fotograma 300, se mueve a la derecha 4 píxeles por fotograma hasta x = 380 (260 + 30 x 4), luego hacia arriba 4 por fotograma hasta y = 90 (170 - 20 x 4), y se detiene ahí. La misma ejecución en imágenes, tras el movimiento a la derecha y al final:

![El texto tras moverse a la derecha: se ha desplazado 120 píxeles a la derecha del centro](images/ch03-move-right.png)

![El texto tras moverse hacia arriba: ahora está en la parte superior derecha de la pantalla](images/ch03-move-moved.png)

> [!NOTE]
> Un script de capturas con `v32shot` tiene que conectar primero el mando: `0 connect 0 1` como primera línea, y luego `300 press 0 right`. El emulador oficial y `v32orun -p` ya tienen el mando 0 conectado. La receta está en el [capítulo 17](17-debugging.es.md).

## Siguientes pasos

Has recorrido el ciclo completo: código fuente C, ensamblador, programa, definición, cartucho, ejecución; primero a mano y luego con el papeleo escrito por ti, y has visto en qué se convirtió tu programa.

- Para entender cada indicación, el XML que escribe v32cc, los scripts de compilación, el gemelo optimizado, las estructuras de proyecto, y para escribir tu propio Makefile: [capítulo 4](04-the-build-pipeline.es.md).
- Para aprender el lenguaje tal como lo ofrece v32cc en una máquina donde cada tipo es una palabra: [capítulo 5](05-c-on-vircon32.es.md).
- Para entender el fotograma, `end_frame` y el presupuesto de ciclos: [capítulo 6](06-game-loop-and-timing.es.md).

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. El proceso de compilación](04-the-build-pipeline.es.md) →

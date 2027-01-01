[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hello, world

En este capítulo construyes un cartucho que imprime un saludo, y lo construyes dos veces para ver cada paso una vez. Primero **a mano**: traducir el C# a C, compilar el C, ensamblarlo, escribir tú mismo la definición del cartucho, empaquetar el cartucho y ejecutarlo. Después dejas que `v32csharp` se encargue del papeleo: la definición del cartucho y un script de compilación salen del código fuente. Luego lees el C que escribió v32csharp, y terminas con un segundo programa, un bucle de fotogramas que mueve un texto con la cruceta.

Necesitas las herramientas del [capítulo 2](02-installing.es.md), con su [lista de comprobación](02-installing.es.md#comprueba-tu-instalación) superada. Los fuentes terminados están en [examples/hello/](examples/hello/). Las órdenes y su salida son reales.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [El cartucho más pequeño](#el-cartucho-más-pequeño)
- [Constrúyelo a mano](#constrúyelo-a-mano)
  - [1. Traducir: de C# a C](#1-traducir-de-c-a-c)
  - [2. Compilar: de C a ensamblador](#2-compilar-de-c-a-ensamblador)
  - [3. Ensamblar](#3-ensamblar)
  - [4. Describir el cartucho](#4-describir-el-cartucho)
  - [5. Empaquetar el cartucho](#5-empaquetar-el-cartucho)
  - [6. Ejecutarlo](#6-ejecutarlo)
- [Deja que v32csharp haga el papeleo](#deja-que-v32csharp-haga-el-papeleo)
- [Leer el C](#leer-el-c)
- [Hazlo moverse](#hazlo-moverse)
  - [En qué se convirtió el bucle de fotogramas](#en-qué-se-convirtió-el-bucle-de-fotogramas)
- [Y ahora](#y-ahora)

## Prepara una carpeta

Todo ocurre en una carpeta, con el fuente dentro y todo lo que producen las herramientas en dos carpetas a su lado: **`obj/`** para los productos intermedios (el C, el ensamblador, el programa, la definición del cartucho) y **`bin/`** para el cartucho terminado. Limpiar es entonces `rm -rf obj bin`.

```sh
cd examples/hello
mkdir -p obj bin
```

## El cartucho más pequeño

Crea `hello.cs` (o abre [examples/hello/hello.cs](examples/hello/hello.cs)):

```csharp
// hello.cs: text on the console's screen (chapter 3)
//   v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
#title "Hello, world"
using System;

static class Program
{
    static void Main()
    {
        string name = "Vircon32";
        Console.WriteLine($"Hello, {name}!");
        for (int i = 1; i <= 3; i++)
            Console.WriteLine($"{i} x 7 = {i * 7}");
    }
}
```

Es C# corriente salvo por una línea:

- `#title "Hello, world"` es una **línea de cartucho**. Da nombre al cartucho; el emulador muestra ese nombre, y va en la cabecera del cartucho. Sin ella, el cartucho toma el nombre del archivo.
- `static void Main()` en una clase es donde empieza el programa. No se admiten instrucciones de nivel superior.
- `Console.WriteLine` escribe en la pantalla de texto: 80 columnas por 24 filas.

Cambia el nombre, o la tabla que imprime, y vuelve a compilar: el ciclo no tiene más.

Cuando `Main` termina, la pantalla muestra «Press any key to continue» y el programa espera.

## Constrúyelo a mano

### 1. Traducir: de C# a C

```sh
$ v32csharp hello.cs -o obj/hello.c
$ wc -l obj/hello.c
255 obj/hello.c
```

`v32csharp` comprueba primero el programa. Si algo está mal imprime `ARCHIVO:LÍNEA: error: ...` y no escribe nada; si no, escribe un archivo de C. La sección [Leer el C](#leer-el-c), más abajo, mira lo que contiene.

### 2. Compilar: de C a ensamblador

```sh
$ v32cc --hosted -I "$(v32csharp --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` enlaza la biblioteca de C de v32cc, que el entorno de ejecución necesita. `-I` nombra la carpeta que contiene `csrt.h` y `csrt.c`, el entorno de ejecución (`v32csharp --print-runtime-dir` muestra la que usa el propio v32csharp; en el árbol de fuentes es `lib/v32csharp`): el archivo de C incluye la cabecera al principio y el código al final, así que todo el programa es una sola unidad de traducción.

### 3. Ensamblar

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 94242 Dec 24 17:51 hello.asm
-rw-r--r-- 1 root root  7489 Dec 24 17:51 hello.c
-rw-r--r-- 1 root root 34744 Dec 24 17:51 hello.vbin
```

¿34 KB por unas líneas de texto? Casi todo es el entorno de ejecución y las partes de la biblioteca que lleva todo programa: objetos y cadenas, formato de números, la pantalla de texto, los mensajes de los errores en ejecución, el final «Press any key». Es sobre todo un coste fijo, que no crece con cada línea que escribes.

Los pasos 1 a 3 son una sola orden cuando la salida termina en `.vbin`:

```sh
$ v32csharp hello.cs -o obj/hello.vbin
```

`v32csharp` ejecuta él mismo v32cc y v32as, con el `-I` ya puesto. Así lo harás siempre; el camino largo solo sirve para ver qué ocurre.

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
-rw-r--r-- 1 root root 34872 Dec 24 17:51 hello.v32
```

El cartucho es el programa más una cabecera de 128 bytes con el título y la versión. `packrom` no crea `bin/`, y por eso la creaste al principio.

### 6. Ejecutarlo

**En el emulador oficial.** Carga `bin/hello.v32` con *Cartridge, Load cartridge...* y enciende la consola, o indícalo en la línea de órdenes:

```sh
Vircon32 bin/hello.v32
```

Tras el logotipo de la BIOS, arranca el cartucho:

![Hello, Vircon32! y tres líneas de la tabla del siete en gris, y Press any key to continue en amarillo, arriba a la izquierda de una pantalla negra](images/ch03-hello.png)

**En v32sim**, sin ventana. `--console` imprime la pantalla de texto al terminar la ejecución:

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

`-r` ejecuta enseguida, `-q` mantiene callado al simulador, y `--max-frames=10` se detiene tras diez fotogramas.

## Deja que v32csharp haga el papeleo

Escribir a mano la definición cansa pronto, y un juego nombra texturas y sonidos que deben figurar en ella. Pídela con `--rom-xml`:

```sh
$ rm -rf obj bin
$ v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
.:
Make.bat  Make.sh  hello.cs  move.cs  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Han aparecido tres cosas:

- **`obj/hello.xml`**, la definición que escribiste a mano en el paso 4, escrita por v32cc a partir de lo que dice el programa: su `#title`, su `#version` (1.0 cuando no hay ninguna) y los archivos que nombran sus líneas `#texture`, `#sound` y `#tone`.
- **`obj/helloOpt.xml`**, lo mismo para el gemelo optimizado que construye el script cuando `v32opt` está instalado.
- **`Make.sh`** y **`Make.bat`**, scripts de compilación para Linux y macOS y para Windows. Ejecutan todos los pasos desde el C# hasta el cartucho:

```sh
$ ./Make.sh

Translate and compile the C# code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

```bat
Make.bat
```

A partir de ahora el ciclo es: editar el `.cs`, ejecutar `./Make.sh`, ejecutar el cartucho. Vuelve a ejecutar la línea `v32csharp ... --rom-xml` solo cuando el programa empiece a nombrar archivos nuevos o tenga un archivo fuente nuevo, o cuando quieras otras opciones, porque el script se escribe a partir de eso. El [capítulo 4](04-the-build-pipeline.es.md) lee el script parte por parte.

## Leer el C

Nunca necesitas leer el C que escribe v32csharp, pero hacerlo una vez le quita todo el misterio al asunto. Este es `obj/hello.c`, muy acortado y sin las marcas `#line` que hacen que los mensajes de v32cc apunten a `hello.cs` (`--no-line-markers` las omite):

```c
/* Generated by v32csharp 20270101-release from hello.cs. */
#title "Hello, world"
#define CS_ALLOC_MALLOC 1
#define CS_KBD_PORT 2
#include "csrt.h"

/* types */
struct System_Object_desc { cs_type t; void *s[3]; };
...
static void Program_Main(void)
{
    cs_string * l_name = (&cs_lit0);
    cs_con_wsl(({ cs_sb t1; cs_sb_begin(&t1, 1); cs_sb_str(&t1, (&cs_lit1), 0); cs_sb_str(&t1, l_name, 0); cs_sb_str(&t1, (&cs_lit2), 0); cs_sb_end(&t1); }));
    {
        int l_i = 1;
        for (; (l_i <= 3); ++l_i) {
            cs_con_wsl(({ cs_sb t3; cs_sb_begin(&t3, 1); cs_sb_int(&t3, l_i, 0, 0); cs_sb_str(&t3, (&cs_lit3), 0); cs_sb_int(&t3, (l_i * 7), 0, 0); cs_sb_end(&t3); }));
        }
    }
}
...
int main(void)
{
    cs_init();
    System_String_sinit();
    Program_Main();
    cs_end();
    return 0;
}

#include "csrt.c"
```

- `#title` es la forma que tiene el propio v32cc de dar nombre a un cartucho; v32cc lo copia en la definición.
- La mayor parte del archivo, omitida aquí, declara los tipos de la biblioteca a los que el programa puede llegar.
- `Program.Main` se convirtió en la función de C `Program_Main`: nombre de la clase, guion bajo, nombre del método. Verás esos nombres en el depurador de v32sim y en los perfiles.
- `string name = "Vircon32";` se convirtió en un puntero a una cadena constante que forma parte del programa, así que no cuesta nada en ejecución.
- Cada cadena interpolada se construye pieza a pieza con un constructor de cadenas (`cs_sb`), y `cs_con_wsl` escribe el resultado como una línea.
- El `main` de C prepara el entorno de ejecución, ejecuta los inicializadores estáticos, llama a tu `Main` y termina con `cs_end()`, que muestra «Press any key to continue».

## Hazlo moverse

Un programa que imprime y termina es un buen comienzo. Un juego es un bucle que dibuja una imagen nueva en cada fotograma. Aquí tienes uno pequeño: un texto que la cruceta del mando 1 mueve por la pantalla ([examples/hello/move.cs](examples/hello/move.cs)):

```csharp
// move.cs: text that the d-pad moves, drawn afresh every frame (chapter 3)
//   v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
#title "Hello, mover"
using System;
using Vircon32;

static class Program
{
    const int Speed = 4;                    // pixels per frame
    const string Message = "HELLO, WORLD";

    static void Main()
    {
        int x = 260, y = 170;
        while (true)
        {
            if (Gamepad.IsHeld(Button.Left)) x -= Speed;
            if (Gamepad.IsHeld(Button.Right)) x += Speed;
            if (Gamepad.IsHeld(Button.Up)) y -= Speed;
            if (Gamepad.IsHeld(Button.Down)) y += Speed;

            // a letter of the console's font is 10 x 20 pixels
            x = Math.Clamp(x, 0, Video.ScreenWidth - Message.Length * 10);
            y = Math.Clamp(y, 0, Video.ScreenHeight - 20);

            Video.ClearScreen(Color.Black);
            Video.Print(x, y, Message);
            Time.EndFrame();                // show the picture, wait for the next frame
        }
    }
}
```

El espacio de nombres `Vircon32` es la consola:

| | |
|---|---|
| `Gamepad.IsHeld(button)` | verdadero mientras un botón del mando está pulsado ([capítulo 10](10-input.es.md)) |
| `Video.ClearScreen(color)` | llena la pantalla de un solo color |
| `Video.Print(x, y, text)` | escribe texto en una posición en píxeles con la fuente propia de la consola, 10 x 20 píxeles por letra ([capítulo 9](09-graphics.es.md)) |
| `Time.EndFrame()` | muestra la imagen dibujada hasta ahora y espera al fotograma siguiente, una sesentava de segundo después |

El bucle no termina nunca, así que el programa nunca llega a «Press any key». En cada fotograma lee el mando, mueve la posición, borra la pantalla y dibuja el texto en el sitio nuevo. Mantener pulsada la cruceta lo mueve cuatro píxeles por fotograma, 240 píxeles por segundo.

Compílalo igual:

```sh
$ v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(La línea de `v32csharp` reescribió `Make.sh` para `move.cs`: los scripts compilan el programa para el que se escribieron la última vez.) En v32sim, un guion de botones hace de tus manos. `--input='RIGHT@1-25'` mantiene RIGHT del fotograma 1 al 25, y `--screenshot-at` guarda una imagen:

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD en blanco, a la derecha del centro de una pantalla negra](images/ch03-move.png)

### En qué se convirtió el bucle de fotogramas

El C del bucle es el que habrías escrito en C:

```c
static void Program_Main(void)
{
    int l_x = 260;
    int l_y = 170;
    while (1) {
        if (cs_pad_held(0)) {
            (l_x = (l_x - 4));
        }
        ...
        (l_x = System_Math_Clamp(l_x, 0, (640 - (cs_str_len((&cs_lit0)) * 10))));
        (l_y = System_Math_Clamp(l_y, 0, 340));
        clear_screen((-16777216));
        cs_video_print(l_x, l_y, (&cs_lit0));
        cs_end_frame();
    }
}
```

`Speed` y `Video.ScreenWidth` son constantes, así que sus números se escriben directamente. `Button.Left` es 0. `Math.Clamp` es un método de la biblioteca, traducido como uno de los tuyos. `Video.ClearScreen` es el `clear_screen` del propio v32cc, llamado directamente, y `Color.Black` es el número que admite la GPU.

## Y ahora

- El [capítulo 4](04-the-build-pipeline.es.md) desmonta la compilación: líneas de cartucho, la definición, los scripts, texturas y sonidos.
- O salta al [capítulo 8](08-game-loop-and-scenes.es.md) para el bucle de fotogramas, y luego al [capítulo 12](12-tutorial-pong.es.md) para un juego entero.

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. El proceso de compilación](04-the-build-pipeline.es.md) →

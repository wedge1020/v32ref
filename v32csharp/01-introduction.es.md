[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo presenta lo que vas a usar: la consola Vircon32, el traductor v32csharp y la cadena de herramientas que convierte un archivo `.cs` en un cartucho. Aquí no hace falta teclear nada; el [capítulo 2](02-installing.es.md) instala las herramientas y el [capítulo 3](03-hello-world.es.md) construye el primer cartucho.

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es v32csharp](#qué-es-v32csharp)
- [De un archivo .cs a un cartucho](#de-un-archivo-cs-a-un-cartucho)
- [Por qué traducir C# a C](#por-qué-traducir-c-a-c)
- [Qué cambia respecto a .NET](#qué-cambia-respecto-a-net)
- [El modelo mental de un cartucho](#el-modelo-mental-de-un-cartucho)
- [Las piezas](#las-piezas)
- [Lo que v32csharp no hace](#lo-que-v32csharp-no-hace)

## Qué es Vircon32

Vircon32 es una consola de juegos de 32 bits que solo existe como especificación y como emulador. Se diseñó para ser lo bastante sencilla como para entenderla por completo: una CPU, una GPU que dibuja rectángulos de texturas, un chip de sonido que reproduce muestras, cuatro mandos y una tarjeta de memoria.

| Parte | Lo que ofrece a un programa |
|---|---|
| CPU | 15 millones de instrucciones por segundo, palabras de 32 bits (las direcciones de memoria cuentan palabras, no bytes), enteros y números en coma flotante de 32 bits |
| Pantalla | 640 x 360 píxeles, redibujada 60 veces por segundo |
| GPU | dibuja regiones de texturas (hasta 256 texturas de 1024 x 1024 en un cartucho), escaladas, rotadas y mezcladas; tiene un presupuesto de píxeles por fotograma |
| SPU | 16 canales que reproducen sonidos del cartucho (hasta 1024), cada uno con su volumen, velocidad y bucle |
| Mandos | cuatro puertos, cada uno con cruceta, A, B, X, Y, L, R y START |
| Tarjeta de memoria | 256K palabras que conservan las partidas guardadas de un juego entre ejecuciones |
| Cartucho | un archivo `.v32`: el programa, sus texturas y sus sonidos |

Un fotograma dura 1/60 de segundo. En ese tiempo la CPU puede hacer unos 250 000 ciclos de trabajo, que es mucho para un juego en 2D si el programa no los desperdicia. El [capítulo 8](08-game-loop-and-scenes.es.md) lo mide.

No hay sistema operativo, y en la consola no hay .NET. Un cartucho contiene tu programa y lo poco que necesita para funcionar, y nada más.

## Qué es v32csharp

**v32csharp** es un traductor para buena parte de C#. Lee tus archivos `.cs` y escribe C. Este es el tipo de C# que admite:

```csharp
#title "Names"
using System;
using System.Collections.Generic;

static class Program
{
    static void Main()
    {
        var names = new List<string> { "Ann", "Bo" };
        foreach (var n in names)
            Console.WriteLine($"Hello, {n}!");
    }
}
```

Las clases con herencia simple, las interfaces, los structs, las enumeraciones, las propiedades, los genéricos, los delegados y las lambdas, los eventos, los iteradores, las expresiones switch y los patrones, la interpolación de cadenas, y `List`, `Dictionary`, `Queue`, `Stack` y `StringBuilder` funcionan como los conoces. El espacio de nombres `Vircon32` da acceso a la consola: texturas, mandos, sonidos, música, el temporizador de fotogramas y la tarjeta de memoria.

La línea `#title` no es C# estándar. Es una **línea de cartucho**, que dice a la compilación cómo llamar al cartucho; el [capítulo 4](04-the-build-pipeline.es.md) las enumera todas.

## De un archivo .cs a un cartucho

v32csharp no compila a código máquina por sí mismo. Traduce C# a C y entrega el C a **v32cc**, el compilador de C de las v32tools. Una sola orden ejecuta toda la cadena hasta el archivo del programa:

```mermaid
flowchart LR
    cs[game.cs] -->|v32csharp| c[game.c]
    c -->|v32cc --hosted| asm[game.asm]
    asm -->|v32as| vbin[game.vbin]
    png[sheet.png] -->|png2vircon| vtex[sheet.vtex]
    wav[laser.wav] -->|wav2vircon| vsnd[laser.vsnd]
    vbin --> pack[packrom]
    vtex --> pack
    vsnd --> pack
    xml[game.xml] --> pack
    pack --> v32[game.v32]
```

| Paso | Herramienta | Entrada | Salida |
|---|---|---|---|
| 1 | `v32csharp` | los archivos de C# | un archivo de C: tu programa y la biblioteca que usa, y después el entorno de ejecución (`csrt.c`) incluido al final |
| 2 | `v32cc --hosted` | el C | ensamblador de Vircon32, enlazado con la biblioteca de C de v32cc (`malloc`, la tarjeta de memoria) |
| 3 | `v32as` | el ensamblador | el binario del programa, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | los archivos PNG y WAV que nombra el programa | texturas y sonidos |
| 5 | `packrom` | la definición del cartucho (`.xml`) y los archivos anteriores | el cartucho, `.v32` |

Con `-o game.vbin`, `v32csharp` ejecuta él mismo los pasos 1 a 3. Con `--rom-xml=game.xml` además hace que v32cc escriba la definición del cartucho para el paso 5, y escribe un `Make.sh` y un `Make.bat` que ejecutan todos los pasos. El [capítulo 3](03-hello-world.es.md) hace una vez cada paso a mano, y el [capítulo 4](04-the-build-pipeline.es.md) explica los scripts.

## Por qué traducir C# a C

.NET ejecuta C# en una máquina virtual que compila mientras el programa se ejecuta, carga los tipos cuando hacen falta y recoge la basura cuando le parece. Nada de eso encaja en una consola con 16 MB de RAM y sin sistema operativo. v32csharp, en cambio, decide todo lo que puede antes de construir el cartucho: la disposición de cada objeto, la tabla de cada método virtual, una copia de cada tipo genérico para cada tipo con el que se usa. Lo que queda es C corriente, que v32cc compila al mismo tipo de ensamblador que un programa en C escrito a mano.

También significa que dispones de la depuración de la cadena de C: con `-g`, el simulador `v32sim` indica las direcciones como `game.cs:LÍNEA`.

## Qué cambia respecto a .NET

El lenguaje es C#, pero la máquina que hay debajo no es un PC. Estas son las diferencias que encontrarás primero:

| Área | En Vircon32 | Capítulo |
|---|---|---|
| Números | cada valor es una palabra de 32 bits; `double` es lo mismo que `float`; `long` ocupa dos palabras; no hay `decimal` | [5](05-csharp-on-vircon32.es.md) |
| Memoria | no se recoge nada a menos que compiles con `--alloc=gc`; por defecto liberas con `v32.Delete` | [7](07-memory.es.md) |
| Excepciones | desactivadas a menos que compiles con `--exceptions`; un `throw` detiene entonces el programa con su mensaje | [15](15-saves-and-errors.es.md) |
| Tiempo | un juego es un bucle que llama a `Time.EndFrame()` 60 veces por segundo | [8](08-game-loop-and-scenes.es.md) |
| Pantalla y entrada | `Video`, `Gamepad`, `Audio` y `MemoryCard` ocupan el lugar de un motor o una biblioteca de interfaz | [9](09-graphics.es.md) a [11](11-sound.es.md), [15](15-saves-and-errors.es.md) |
| Consola | `Console.Write` dibuja en una pantalla de texto de 80 x 24; `Console.ReadLine` lee un teclado v32kbd | [10](10-input.es.md) |

## El modelo mental de un cartucho

Un programa con ventana dibuja cuando algo cambia, y el sistema conserva la imagen. Un juego de consola funciona al revés: **en cada fotograma borra la pantalla y vuelve a dibujar la imagen entera**, y después espera al fotograma siguiente. Si has escrito `Update` y `Draw` en MonoGame, es la misma idea, solo que el bucle lo escribes tú:

```csharp
while (true)
{
    // update: read the gamepads, move things, decide what happened
    // draw: clear the screen, then everything on it, back to front
    Time.EndFrame();            // show the picture and wait for the next frame
}
```

`Time.EndFrame()` es el latido. Todo lo que hace un juego ocurre entre dos de ellos, en una sesentava de segundo. Los programas de texto corrientes también funcionan, sin un bucle propio: cuando `Main` termina, un programa que usó `Console` muestra «Press any key to continue» y espera.

## Las piezas

| Archivo | Quién lo escribe | Qué es |
|---|---|---|
| `*.cs` | tú | el programa; uno o varios archivos |
| `assets/*.png`, `assets/*.wav` | tú o un script | imágenes y sonidos, nombrados en el programa con líneas `#texture` y `#sound` |
| `obj/game.c` | `v32csharp` | la traducción a C (se conserva con `-o game.c` o `--keep-c`) |
| `obj/game.asm` | `v32cc` | el ensamblador |
| `obj/game.vbin` | `v32as` | el binario del programa |
| `obj/game.xml` | `v32cc`, a petición de `--rom-xml` | la definición del cartucho para `packrom` |
| `Make.sh`, `Make.bat` | `v32csharp`, con `--rom-xml` | los scripts de compilación |
| `bin/game.v32` | `packrom` | el cartucho |

El entorno de ejecución (`csrt.h`, `csrt.c`) y la biblioteca (`System.cs`, `Collections.cs`, `Vircon32.cs`) vienen con v32csharp, en `lib/v32csharp/` en el código fuente y en `include/v32csharp/` en un zip de versión. La biblioteca está escrita en C#, y v32csharp la lee con cada programa.

## Lo que v32csharp no hace

v32csharp admite un subconjunto de C#. Esto se deja fuera, y v32csharp lo nombra cuando se lo encuentra:

- LINQ y las expresiones de consulta
- `async`, `await` y los hilos
- la reflexión (salvo `GetType().Name` y `typeof(T).Name`) y `dynamic`
- los tipos por valor que admiten null (`int?`), las tuplas, los records y las funciones locales
- las instrucciones de nivel superior: tu código va en `static void Main()`, dentro de una clase
- el código `unsafe` y los punteros, `decimal`, los finalizadores y los métodos de interfaz predeterminados

El [capítulo 5](05-csharp-on-vircon32.es.md) dice qué escribir en su lugar.

Además, v32csharp es menos estricto que el compilador de C#. Entre otras cosas, no hace cumplir `private`, `protected`, `private set` ni `readonly`, y acepta una variable local que se lee antes de asignarla. .NET rechazaría cada una de estas cosas; aquí compilan, y la última te da un valor sin sentido en ejecución.

---

← [Índice](README.es.md) · [2. Instalación](02-installing.es.md) →

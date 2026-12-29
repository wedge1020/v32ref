[English](04-the-build-pipeline.md) | **Español** | [Français](04-the-build-pipeline.fr.md)

# 4. El proceso de compilación

El [capítulo 3](03-hello-world.es.md) construyó un cartucho a mano y luego con un script. Este capítulo recorre la compilación como es debido: lo que el propio programa le dice a la compilación, la definición del cartucho y sus reglas de rutas, los scripts de compilación parte por parte, varios archivos fuente, un Makefile propio y las opciones de `v32csharp`.

Los ejemplos usan [examples/ch04-build/](examples/ch04-build/): dos pelotas que rebotan por la pantalla. Es pequeño, pero tiene dos archivos fuente, una textura, un sonido, una partida guardada en la tarjeta de memoria y su propio Makefile.

## Contenido

- [Lo que el programa le dice a la compilación](#lo-que-el-programa-le-dice-a-la-compilación)
  - [Líneas de cartucho](#líneas-de-cartucho)
  - [Archivos que nombra el programa](#archivos-que-nombra-el-programa)
- [Varios archivos fuente](#varios-archivos-fuente)
- [La definición del cartucho](#la-definición-del-cartucho)
- [Los scripts de compilación](#los-scripts-de-compilación)
  - [Make.sh, parte por parte](#makesh-parte-por-parte)
  - [Make.bat](#makebat)
  - [El gemelo optimizado](#el-gemelo-optimizado)
  - [Variables que cambian los scripts](#variables-que-cambian-los-scripts)
- [Tu propio script o Makefile](#tu-propio-script-o-makefile)
- [Las opciones de v32csharp](#las-opciones-de-v32csharp)

## Lo que el programa le dice a la compilación

### Líneas de cartucho

Una **línea de cartucho** empieza por `#`, como una línea del preprocesador, pero le habla a la compilación. v32csharp las comparte con v32cc y las demás herramientas v32. Estas son las primeras líneas de [bounce.cs](examples/ch04-build/bounce.cs):

```csharp
#title "Bounce"
#version "1.0"
#saveid "v32cs bounce"
#texture BallSheet "assets/ball.png"
#sound Blip "assets/blip.wav"
```

| Línea | Efecto |
|---|---|
| `#title "Bounce"` | el título del cartucho, en la definición y en la cabecera del cartucho (por defecto: el nombre del archivo) |
| `#version "1.0"` | la versión del cartucho, `major.minor` (por defecto 1.0) |
| `#saveid "v32cs bounce"` | el nombre que marca una tarjeta de memoria como de este juego; cuentan 20 caracteres ([capítulo 15](15-saves-and-errors.es.md)) |
| `#texture Name "file.png"` | pone una imagen en el cartucho; `Name` es su número, un `int` |
| `#sound Name "file.wav"` | pone un sonido en el cartucho; `Name` es su número |
| `#tone Name "file.tone"` | un banco V32SYNTH de música y efectos, que se usa como `Name.song` ([capítulo 11](11-sound.es.md)) |
| `#tilemap Name "level.tmx"` | una capa de un mapa de Tiled, o un `.vmap` con su ancho y su alto (`"level.vmap" 60 24`), que se lee como `Name[y, x]` ([capítulo 9](09-graphics.es.md)) |

Ponlas al principio del archivo, antes de las líneas `using`.

### Archivos que nombra el programa

`BallSheet` y `Blip` son constantes que crea v32csharp. Las texturas se numeran desde 0 en el orden de sus líneas `#texture`, y los sonidos desde 0 en el orden de sus líneas `#sound`. Usas los nombres, no los números:

```csharp
Video.SelectTexture(BallSheet);
...
Audio.PlaySound(Blip);
```

Una ruta es relativa a la carpeta del archivo `.cs` que la nombra, y `/` funciona en todos los sistemas. Así que **el programa es la única lista de sus archivos**: no hay ningún archivo de proyecto aparte que mantener sincronizado.

Una línea `#tone` añade algo más que a sí misma. v32csharp lee el banco, escribe a su lado las formas de onda que usa, como `v32synth_<wave>.wav`, y las añade a los sonidos después de los tuyos. Una línea `#tilemap` no añade ningún archivo al cartucho: el mapa pasa a ser datos del programa.

## Varios archivos fuente

Un programa puede constar de cualquier número de archivos `.cs`. Nómbralos todos en la línea de órdenes:

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
```

Se traducen juntos, como un solo programa. No hay que respetar ningún orden entre clases, ni escribir ningún `#include`: `bounce.cs` usa la clase `Ball`, que está en `Ball.cs`, como lo haría en un proyecto de .NET. Exactamente uno de los archivos tiene `static void Main()`. Si dejas fuera un archivo, v32csharp dice que lo que había en él no está:

```text
bounce.cs:17: error: 'Ball' is not defined here
```

El primer archivo de la línea de órdenes tiene una segunda función: los scripts de compilación se escriben a su lado. Los archivos pueden estar en subcarpetas: una ruta en una línea `#texture`, `#sound` o `#tone` sigue siendo relativa al archivo que tiene la línea, y los scripts la encuentran desde allí.

## La definición del cartucho

`--rom-xml=FILE` pide la definición:

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
$ cat obj/bounce.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Bounce" version="1.0" />
    <binary path="bounce.vbin" />
    <textures>
        <texture path="ball.vtex" />
    </textures>
    <sounds>
        <sound path="blip.vsnd" />
    </sounds>
</rom-definition>
```

Tres reglas explican todo lo que contiene:

1. **Las rutas son relativas a la carpeta de la definición.** `packrom` lee `bounce.vbin` de `obj/`, porque la definición está en `obj/`.
2. **Las texturas y los sonidos se nombran por sus archivos convertidos**, `.vtex` y `.vsnd`, con el nombre del PNG o del WAV y sin la carpeta. La compilación convierte `assets/ball.png` en `obj/ball.vtex`. Dos archivos con el mismo nombre en carpetas distintas chocarían: usa nombres únicos.
3. **El orden es la numeración.** El primer `<texture>` es la textura 0, que es lo que vale `BallSheet`. No reordenes nunca la lista a mano.

Un programa con una línea `#tone` tiene sus formas de onda en la lista de sonidos, por ejemplo:

```xml
    <sounds>
        <sound path="v32synth_nestri.vsnd" />
        <sound path="v32synth_square.vsnd" />
        <sound path="v32synth_pulse25.vsnd" />
    </sounds>
```

## Los scripts de compilación

Con `--rom-xml`, v32csharp escribe además `Make.sh` y `Make.bat` junto al primer archivo `.cs`. Se reescriben en cada ejecución de ese tipo, así que no los edites: cambia el programa, o mantén tu propio script ([más abajo](#tu-propio-script-o-makefile)). v32csharp nunca sustituye un script que no escribió él; avisa y lo deja como está.

### Make.sh, parte por parte

Empieza por ir a su propia carpeta, así que funciona desde cualquier sitio, y por comprobar que todas las herramientas que necesita están en `PATH`, de modo que una herramienta que falte hace fallar el script al principio, con su nombre:

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32CSHARP="${V32CSHARP:-v32csharp}"
need_tool "$V32CSHARP"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

Después se eligen los conversores: los oficiales `png2vircon` y `wav2vircon`, o el de la comunidad, `MEDIAtoVIRCON`, cuando faltan. Luego las carpetas, porque las herramientas oficiales no las crean:

```sh
mkdir -p bin
mkdir -p obj
```

Siguen los pasos. La traducción y la compilación son una sola llamada a `v32csharp`, que escribe ensamblador; `--no-build-scripts` impide que reescriba el script que se está ejecutando:

```sh
echo Translate and compile the C# code
"$V32CSHARP" bounce.cs Ball.cs -o obj/bounce.asm --rom-xml=obj/bounce.xml --no-build-scripts || abort_build
...
echo Assemble the ASM code
v32as -c obj/bounce.asm -o obj/bounce.vbin || abort_build
...
echo Convert the textures and sounds
"$TEXCONV" assets/ball.png -o obj/ball.vtex || abort_build
"$SNDCONV" assets/blip.wav -o obj/blip.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/bounce.xml -o bin/bounce.v32 || abort_build
```

(`v32as -c` ensambla para un cartucho.) Las opciones como `--alloc=gc`, `--exceptions` o `-g` que diste a `v32csharp` quedan escritas en estas líneas, así que el script compila el programa de la misma manera. Cualquier cosa que falle imprime su propio mensaje, después `BUILD FAILED`, y el script termina con estado de salida 1.

### Make.bat

`Make.bat` hace los mismos pasos para el Símbolo del sistema de Windows, con las mismas variables de herramientas (`set PACKROM=...`). Ejecútalo como `Make.bat`, o con doble clic.

### El gemelo optimizado

Cuando `v32opt` está en `PATH`, los scripts construyen un segundo cartucho del mismo programa: `v32opt -O3` reescribe `obj/bounce.asm` en `obj/bounceOpt.asm`, que se ensambla y se empaqueta desde `obj/bounceOpt.xml` en `bin/bounceOpt.v32`. Los dos deben jugarse igual; el gemelo usa menos ciclos. En 600 fotogramas en v32sim, las pelotas que rebotan gastan de media 2629 ciclos por fotograma, y el gemelo 2149. Si algo falla en la parte optimizada, el script avisa y conserva el cartucho normal. `NO_OPT=1 ./Make.sh` omite el gemelo.

### Variables que cambian los scripts

| Variable | Por defecto | Cambia |
|---|---|---|
| `V32CSHARP` | `v32csharp` | el traductor que se ejecuta |
| `PACKROM` | `packrom` | el empaquetador |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | los conversores |
| `MEDIACONV` | `MEDIAtoVIRCON` | el conversor que se usa cuando faltan los oficiales |
| `FORCE_MEDIACONV` | sin definir | `1`: usar siempre `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | el optimizador y sus opciones |
| `NO_OPT` | sin definir | `1`: sin gemelo optimizado |

A v32cc lo encuentra el propio `v32csharp`, mediante `$V32CC` ([capítulo 2](02-installing.es.md#dónde-encuentra-v32csharp-su-entorno-de-ejecución-y-sus-herramientas)).

## Tu propio script o Makefile

Un proyecto puede necesitar más de lo que hacen los scripts generados: otras carpetas, recursos creados por un script tuyo, varios programas uno al lado del otro. `--no-build-scripts` deja en paz los scripts, y la compilación entera son cuatro órdenes:

```sh
v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
```

Como Makefile, con el cartucho dependiendo de todo lo que entra en él ([examples/ch04-build/Makefile](examples/ch04-build/Makefile); las líneas sangradas empiezan por un tabulador):

```text
# chapter 4: a Makefile of your own instead of the generated Make.sh and Make.bat
SOURCES = bounce.cs Ball.cs
V32CSHARPFLAGS = -O3

bin/bounce.v32: obj/bounce.vbin obj/ball.vtex obj/blip.vsnd
	@mkdir -p bin
	packrom obj/bounce.xml -o $@

obj/bounce.vbin: $(SOURCES)
	@mkdir -p obj
	v32csharp $(SOURCES) $(V32CSHARPFLAGS) -o $@ --rom-xml=obj/bounce.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

```sh
$ make
v32csharp bounce.cs Ball.cs -O3 -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
$ make
make: 'bin/bounce.v32' is up to date.
```

El cartucho:

![Dos pelotas amarillas sobre una pantalla azul oscuro, con Bounces: 0 arriba a la izquierda y START saves abajo a la izquierda](images/ch04-bounce.png)

Este Makefile construye un solo cartucho, y lo optimiza: `-O3` pasa el ensamblador por `v32opt` antes de ensamblarlo. Quítalo de `V32CSHARPFLAGS` cuando no tengas `v32opt`, o cuando quieras el ensamblador tal como lo escribió v32cc.

## Las opciones de v32csharp

Lo que pide la extensión del archivo de salida:

| `-o` | Pasos ejecutados | Notas |
|---|---|---|
| `x.c` (o sin `-o`: el nombre del primer archivo con `.c`) | traducir | las marcas `#line` están activadas, así que los mensajes de v32cc apuntan al `.cs` |
| `x.asm` | traducir, compilar | el C se borra salvo con `--keep-c` |
| `x.vbin` | traducir, compilar, ensamblar | el ensamblador se conserva a su lado |

Las opciones, según para qué sirven:

| Opción | Por defecto | Significado |
|---|---|---|
| `--rom-xml=FILE` | | escribe la definición del cartucho (y los scripts de compilación) |
| `--no-build-scripts` | | con `--rom-xml`: no escribir `Make.sh` ni `Make.bat` |
| `-g` | desactivada | marcas `#line` al `.cs`, y `-g` para v32cc y v32as ([capítulo 16](16-debugging-and-performance.es.md)) |
| `--no-line-markers` | | C sin líneas `#line`, para leerlo |
| `--keep-c` | | conserva el C cuando la salida es `.asm` o `.vbin` |
| `--cc=PATH`, `--as=PATH`, `--opt=PATH` | | el compilador, el ensamblador y el optimizador que se ejecutan ([capítulo 2](02-installing.es.md#dónde-encuentra-v32csharp-su-entorno-de-ejecución-y-sus-herramientas)) |
| `--cc-opt=OPT` | | una opción más para v32cc (repítela para más) |
| `-O1`, `-O2`, `-O3`, `-Os` | `-O0` | con salida `.asm` o `.vbin`: optimizar con v32opt (`-O` es `-O2`) |
| `--alloc=malloc\|arena\|gc` | `malloc` | cómo se gestiona la memoria ([capítulo 7](07-memory.es.md)) |
| `--heap-words=N`, `--gc-threshold=N` | | tamaños para la arena y el recolector |
| `--exceptions` | desactivada | `try`/`catch` funciona ([capítulo 15](15-saves-and-errors.es.md)) |
| `--no-bounds-check` | se comprueba | no comprobar los índices de los arrays |
| `--null-checks` | desactivada | comprobar que no sea null en cada acceso a un miembro |
| `--kbd-port=N` | 2 | el puerto de mando de un teclado v32kbd para `Console.ReadLine` (0: ninguno) |
| `-DNAME` | | define un nombre para `#if` |
| `-Werror`, `-w`, `-Wno-alloc` | | los avisos son errores; sin avisos; sin avisos sobre memoria que nunca se libera |
| `--print-runtime-dir`, `--version`, `--help` | | imprimir y terminar |

Las opciones `-O` no se escriben en los scripts de compilación, que hacen ellos mismos su gemelo optimizado; allí usa `V32OPT_FLAGS`.

---

← [3. Hello, world](03-hello-world.es.md) · [Índice](README.es.md) · [5. C# en Vircon32](05-csharp-on-vircon32.es.md) →

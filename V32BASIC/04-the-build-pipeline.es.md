[English](04-the-build-pipeline.md) | **Español** | [Français](04-the-build-pipeline.fr.md)

# 4. El proceso de compilación

El [capítulo 3](03-hello-world.es.md) construyó un cartucho a mano y luego con un script. Este capítulo recorre la compilación como es debido: lo que el propio programa le dice a la compilación, la definición del cartucho y sus reglas de rutas, los scripts de compilación línea a línea, texturas y sonidos, y las opciones de `V32BASIC`. Al final sabrás cómo mantener tu propio script o Makefile en lugar de los generados.

Los ejemplos usan [examples/pong/](examples/pong/README.es.md), el juego del [capítulo 10](10-tutorial-pong.es.md), porque tiene una textura y cuatro sonidos.

## Contenido

- [Lo que el programa le dice a la compilación](#lo-que-el-programa-le-dice-a-la-compilación)
  - [Metacomandos](#metacomandos)
  - [Archivos que nombra el programa](#archivos-que-nombra-el-programa)
- [La definición del cartucho](#la-definición-del-cartucho)
- [Los scripts de compilación](#los-scripts-de-compilación)
  - [Make.sh, parte por parte](#makesh-parte-por-parte)
  - [Make.bat](#makebat)
  - [El gemelo optimizado](#el-gemelo-optimizado)
  - [Variables que cambian los scripts](#variables-que-cambian-los-scripts)
- [Organización de proyectos](#organización-de-proyectos)
- [Tu propio script o Makefile](#tu-propio-script-o-makefile)
- [Las opciones de V32BASIC](#las-opciones-de-v32basic)
- [Compilar para pruebas: mkcart.py](#compilar-para-pruebas-mkcartpy)

## Lo que el programa le dice a la compilación

### Metacomandos

Un **metacomando** es un comentario que empieza por `$`, como en QBasic. V32BASIC lee estos:

| Metacomando | Efecto |
|---|---|
| `'$TITLE: 'Pong'` | el título del cartucho, en la definición y en la cabecera del cartucho (por defecto: el nombre del archivo) |
| `'$VERSION: '1.0'` | la versión del cartucho, `major.minor` (por defecto 1.0) |
| `'$SAVEID: 'V32BASIC SNAKE'` | el nombre que marca la tarjeta de memoria como de este juego ([capítulo 13](13-data-includes-and-saves.es.md#de-quién-es-la-tarjeta)) |
| `'$INCLUDE: 'file.bi'` | lee otro archivo fuente en su lugar ([capítulo 13](13-data-includes-and-saves.es.md#archivos-de-inclusión)) |
| `'$PADKEYS: 'OFF'` | el mando 0 deja de escribir teclas en `INKEY$` ([capítulo 8](08-input.es.md#el-teclado)) |
| `'$ARROWKEYS: 'V32DOS'` | las teclas de flecha llegan a `INKEY$` como un solo carácter, como en V32DOS BASIC |

También funcionan después de `REM` (`REM $TITLE: 'Pong'`). Otros metacomandos, como el `'$DYNAMIC` de QBasic, se leen y se ignoran, así que los programas antiguos no necesitan cambios.

### Archivos que nombra el programa

Dos funciones meten archivos en el cartucho:

```basic
CONST SHEET = TEXTURE("assets/pong.png")       ' textura 0
CONST SNDHIT = SOUNDFILE("assets/hit.wav")     ' sonido 0
CONST SNDWALL = SOUNDFILE("assets/wall.wav")   ' sonido 1
```

Cada una es un número fijado al traducir el programa, en el orden en que se nombran los archivos por primera vez: la primera textura es la 0, la siguiente la 1, y nombrar otra vez el mismo archivo da el mismo número. Por eso pueden ser `CONST`. La ruta es una cadena entre comillas, relativa al archivo `.bas` (también cuando el `TEXTURE` está en un archivo de inclusión de otra carpeta), y `/` funciona en todos los sistemas.

El traductor pasa la lista a v32cc, que la escribe en la definición del cartucho y en los scripts de compilación. Así que **el programa es la única lista de sus archivos**: no hay ningún archivo de recursos aparte que mantener sincronizado.

## La definición del cartucho

`--rom-xml=FILE` pide la definición. Para Pong:

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml
$ cat obj/pong.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Tres reglas lo explican todo:

1. **Las rutas son relativas a la carpeta de la definición.** `packrom` lee `pong.vbin` de `obj/`, porque la definición está en `obj/`.
2. **Las texturas y los sonidos se nombran por sus archivos convertidos**, `.vtex` y `.vsnd`, con el nombre del PNG o del WAV y sin la carpeta. La compilación convierte `assets/pong.png` en `obj/pong.vtex`. Dos archivos con el mismo nombre en carpetas distintas chocarían: mantén nombres únicos.
3. **El orden es la numeración.** La primera `<texture>` es la textura 0, que es lo que devolvió `TEXTURE("assets/pong.png")`. Nunca reordenes la lista a mano.

## Los scripts de compilación

Con `--rom-xml`, `V32BASIC` también escribe `Make.sh` y `Make.bat` junto al `.bas`. Se reescriben en cada ejecución de ese tipo, así que no los edites: cambia el programa, o mantén tu propio script ([más abajo](#tu-propio-script-o-makefile)).

### Make.sh, parte por parte

Empieza moviéndose a su propia carpeta, para funcionar desde cualquier sitio, y comprobando que todas las herramientas que necesita están en el `PATH`, para que una herramienta que falta falle al principio y con su nombre:

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32BASIC="${V32BASIC:-V32BASIC}"
need_tool "$V32BASIC"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

A continuación elige los conversores: los oficiales `png2vircon` y `wav2vircon`, o el `MEDIAtoVIRCON` de la comunidad cuando faltan. Luego las carpetas, ya que las herramientas oficiales no las crean:

```sh
mkdir -p bin
mkdir -p obj
```

Siguen los cuatro pasos. Traducir y compilar es una sola llamada a `V32BASIC`, que escribe ensamblador; `--no-build-scripts` evita que reescriba el script que se está ejecutando:

```sh
echo Translate and compile the BASIC code
"$V32BASIC" pong.bas -o obj/pong.asm --rom-xml=obj/pong.xml --no-build-scripts || abort_build

echo Assemble the ASM code
v32as -c obj/pong.asm -o obj/pong.vbin || abort_build

echo Convert the textures and sounds
"$TEXCONV" assets/pong.png -o obj/pong.vtex || abort_build
"$SNDCONV" assets/hit.wav -o obj/hit.vsnd || abort_build
"$SNDCONV" assets/wall.wav -o obj/wall.vsnd || abort_build
"$SNDCONV" assets/point.wav -o obj/point.vsnd || abort_build
"$SNDCONV" assets/over.wav -o obj/over.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/pong.xml -o bin/pong.v32 || abort_build
```

(`v32as -c` ensambla para un cartucho, cuyo programa empieza en la dirección `0x20000000`). La salida es breve:

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

Cualquier cosa que falle imprime su propio mensaje y después `BUILD FAILED`, y el script se detiene con código de salida 1.

### Make.bat

`Make.bat` hace los mismos pasos para el Símbolo del sistema de Windows, con las mismas variables de herramientas (`set PACKROM=...`). Ejecútalo como `Make.bat`, o con doble clic.

### El gemelo optimizado

Cuando `v32opt` está en el `PATH`, los scripts construyen un segundo cartucho a partir del mismo programa: `v32opt -O3` reescribe `obj/pong.asm` en `obj/pongOpt.asm`, que se ensambla y se empaqueta a partir de `obj/pongOpt.xml` en `bin/pongOpt.v32`. Los dos deberían jugarse igual; el gemelo usa menos ciclos por fotograma. Si algo falla en la parte optimizada, el script avisa y conserva el cartucho normal. `NO_OPT=1 ./Make.sh` se salta el gemelo.

### Variables que cambian los scripts

| Variable | Por defecto | Qué cambia |
|---|---|---|
| `V32BASIC` | `V32BASIC` | el traductor que se ejecuta |
| `PACKROM` | `packrom` | el empaquetador |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | los conversores |
| `MEDIACONV` | `MEDIAtoVIRCON` | el conversor que se usa cuando faltan los oficiales |
| `FORCE_MEDIACONV` | sin definir | `1`: usar siempre `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | el optimizador y sus opciones |
| `NO_OPT` | sin definir | `1`: sin gemelo optimizado |

A v32cc y v32as los encuentra el propio `V32BASIC`, a través de `$V32CC` y `$V32AS` ([capítulo 2](02-installing.es.md#dónde-encuentra-v32basic-su-entorno-de-ejecución-y-sus-herramientas)).

## Organización de proyectos

Todos los ejemplos de esta serie usan la misma organización:

```text
pong/
├── pong.bas            el programa (y los pasos, pong1.bas, pong2.bas)
├── make_assets.py      escribe assets/: las imágenes y los sonidos se generan, así que se pueden cambiar
├── assets/
│   ├── pong.png
│   └── hit.wav ...
├── Make.sh, Make.bat   escritos por V32BASIC
├── obj/                todo lo que se genera por el camino
└── bin/                el cartucho
```

El scroller del [capítulo 12](12-tutorial-scroller.es.md) añade archivos de inclusión en `assets/` (`layout.bi`, `terrain1.bi`), escritos por su `make_assets.py` junto a las imágenes que describen.

## Tu propio script o Makefile

Un proyecto con varios programas (las carpetas de ejemplos tienen el juego completo y sus pasos uno junto a otro) necesita una compilación propia. `--no-build-scripts` deja en paz los scripts generados, y toda la compilación son cuatro comandos:

```sh
V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml --no-build-scripts
png2vircon assets/pong.png -o obj/pong.vtex
for s in hit wall point over; do wav2vircon assets/$s.wav -o obj/$s.vsnd; done
packrom obj/pong.xml -o bin/pong.v32
```

Como Makefile, con el cartucho dependiendo de todo lo que entra en él:

```make
SOUNDS = hit wall point over
VSND   = $(SOUNDS:%=obj/%.vsnd)

bin/pong.v32: obj/pong.vbin obj/pong.vtex $(VSND)
	@mkdir -p bin
	packrom obj/pong.xml -o $@

obj/pong.vbin: pong.bas
	@mkdir -p obj
	V32BASIC pong.bas -o $@ --rom-xml=obj/pong.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

Si el programa incluye otros archivos con `'$INCLUDE`, ponlos también como requisitos de `obj/pong.vbin`.

## Las opciones de V32BASIC

Lo que pide la extensión del archivo de salida:

| `-o` | Pasos que se ejecutan | Notas |
|---|---|---|
| `x.c` (o sin `-o`: `PROGRAM.c`) | traducir | los marcadores `#line` están activados, así que los mensajes de v32cc apuntan al `.bas` |
| `x.asm` | traducir, compilar | el C se borra salvo con `--keep-c` |
| `x.vbin` | traducir, compilar, ensamblar | el ensamblador se conserva a su lado |

Las opciones, según para qué sirven:

| Opción | Por defecto | Significado |
|---|---|---|
| `--rom-xml=FILE` | | escribir la definición del cartucho (y los scripts de compilación) |
| `--no-build-scripts` | | con `--rom-xml`: no escribir `Make.sh` ni `Make.bat` |
| `-g` | desactivado | marcadores `#line` hacia el `.bas`, y `-g` para v32cc y v32as: v32sim muestra entonces `pong.bas:LINE` ([capítulo 14](14-memory-and-assembly.es.md#depuración)) |
| `--no-line-markers` | | C sin líneas `#line`, para leerlo |
| `--keep-c` | | conservar el C cuando la salida es `.asm` o `.vbin` |
| `--cc=PATH`, `--as=PATH` | `$V32CC`, `$V32AS`, junto a V32BASIC, `PATH` | el compilador y el ensamblador |
| `--cc-opt=OPT` | | una opción más para v32cc (repítela para añadir más) |
| `--bounds-check` / `--no-bounds-check` | con comprobación | se comprueban los índices de los arrays (`Subscript out of range`) o no; sin comprobación es unas tres veces más rápido en bucles con mucho uso de arrays |
| `--tmp-words=N` | 16384 | el espacio temporal para cadenas, en palabras ([capítulo 5](05-basic-on-vircon32.es.md#cadenas-sin-recolector-de-basura)) |
| `--gosub-depth=N` | 64 | cuánto pueden anidarse los `GOSUB` en un procedimiento |
| `--kbd-port=N` | `auto` | el puerto de mando de un teclado v32kbd para `INKEY$` e `INPUT`, de 1 a 3; `auto` lo encuentra en cualquiera de ellos (0: ninguno) |
| `-Werror` | | los avisos son errores |

Mantén `--bounds-check` activado mientras escribes un juego: así, un índice desviado en uno detiene el programa con un mensaje en lugar de sobrescribir en silencio otra variable. Desactívalo, junto con `--cc-opt` y compañía, solo cuando una medición diga que el tiempo importa ([capítulo 6](06-game-loop-and-timing.es.md#medir)).

## Compilar para pruebas: mkcart.py

El paquete de V32BASIC tiene un pequeño empaquetador para sus pruebas, `tests/mkcart.py`. Lee un `.vbin` y los archivos PNG y WAV en el orden del programa, los convierte él mismo (PNG de 8 bits, y WAV de 16 bits a 44100 Hz) y escribe un cartucho lo bastante bueno para v32sim. Así se comprobaron los ejemplos de esta serie en una máquina sin las DevTools:

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --no-build-scripts
$ python3 .../V32BASIC/tests/mkcart.py obj/pong.vbin bin/pong.v32 \
      assets/pong.png assets/hit.wav assets/wall.wav assets/point.wav assets/over.wav
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc       # una tarjeta de memoria vacía para v32sim -M
```

Usa `packrom` y los conversores oficiales para los cartuchos que le des a otras personas.

---

← [3. Hola, mundo](03-hello-world.es.md) · [Índice](README.es.md) · [5. BASIC en Vircon32](05-basic-on-vircon32.es.md) →

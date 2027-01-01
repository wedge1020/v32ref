[English](README.md) | **Español** | [Français](README.fr.md)

# v32ref: referencias y tutoriales de Vircon32

**v32ref** es una colección de documentos de referencia y series de tutoriales
paso a paso para crear software para la consola de fantasía
[Vircon32](http://www.vircon32.com/), con las herramientas de desarrollo oficiales y las
**v32tools** de la comunidad ([v32as], [v32cc], [v32cxx], [v32csharp], [v32lua], [V32BASIC], [v32opt], [v32sim],
[v32io], [MEDIAtoVIRCON]).

Todo aquí es markdown sencillo, pensado para leerse en GitHub: allí se muestran las tablas,
los diagramas (mermaid) y las notas. Los programas de ejemplo de cada
tutorial están en las carpetas `examples/` de cada serie, completos y listos para compilar.

**Versión de v32ref:** `20270101-release`

## Contenido

- [Por dónde empezar](#por-dónde-empezar)
- [La referencia](#la-referencia)
- [Las series de tutoriales](#las-series-de-tutoriales)
- [La cadena de herramientas de un vistazo](#la-cadena-de-herramientas-de-un-vistazo)
- [Convenciones comunes a todos los documentos](#convenciones-comunes-a-todos-los-documentos)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Mantenimiento de este repositorio](#mantenimiento-de-este-repositorio)

## Por dónde empezar

| Si quieres... | Lee |
| --- | --- |
| probar las cosas enseguida, sin instalar nada | [las páginas con el IDE](https://wedge1020.github.io/v32ref/), y [cómo seguir los tutoriales en él](v32emu-ide.es.md) |
| consultar una instrucción, un puerto, un registro o un formato de archivo | la [referencia del lenguaje ensamblador](asmref.es.md) |
| escribir juegos en ensamblador y entender la máquina desde abajo | la [serie de v32as](v32as/README.es.md) |
| escribir juegos en Lua (o portar cartuchos de PICO-8 / TIC-80) | la [serie de v32lua](v32lua/README.es.md) |
| escribir juegos en BASIC, al estilo QBasic, con sprites, sonido y partidas guardadas | la [serie de V32BASIC](V32BASIC/README.es.md) |
| escribir juegos en C puro, o compilar proyectos del compilador oficial con un sustituto directo de `compile` hecho por la comunidad | la [serie de v32cc](v32cc/README.es.md) |
| escribir juegos en C++ (o C), con clases, `virtual` y RAII en una máquina de palabras de 32 bits | la [serie de v32cxx](v32cxx/README.es.md) |
| escribir juegos en C#, con clases, genéricos, lambdas y `List`, y sin máquina virtual | la [serie de v32csharp](v32csharp/README.es.md) |
| optimizar | la [serie de v32opt](v32opt/README.es.md): activar el optimizador y comprobar su resultado sin leer ensamblador, leer lo que ha hecho, aprender ensamblador con él y guiarlo; además, los capítulos de funciones avanzadas de las series de [v32as](v32as/16-advanced-features.es.md) y [v32cc](v32cc/18-advanced-features.es.md) |
| depurar | la serie de v32as ([depuración](v32as/15-debugging.es.md), [funciones avanzadas](v32as/16-advanced-features.es.md)) y los capítulos de depuración de la serie de v32cxx; la [serie de v32sim](v32sim/README.es.md) trata la depuración, las pruebas y la medición de un cartucho en cualquier lenguaje, y la serie de v32cc tiene los suyos ([depuración](v32cc/17-debugging.es.md), [funciones avanzadas](v32cc/18-advanced-features.es.md)) |

**En tu navegador, sin instalar nada:** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) tiene una página para cada serie,
con un editor, las herramientas, el emulador y el tutorial uno al lado del otro, y el primer programa listo para ejecutar. [Seguir los
tutoriales en el IDE de v32emu](v32emu-ide.es.md) explica cómo usarlo, también desde tu propio ordenador.

Las series son independientes: cada una empieza por instalar sus herramientas. Comparten
la referencia y construyen los mismos tres juegos (Pong, Snake y un
juego de desplazamiento lateral) para que puedas comparar cómo queda un mismo diseño en
ensamblador y en un lenguaje de alto nivel.

## La referencia

[**asmref.md**](asmref.es.md): la referencia del lenguaje ensamblador y del hardware de
Vircon32. Una referencia rápida, densa en información, de toda la máquina,
contrastada con los documentos de especificación oficiales, el código fuente del emulador
y de las herramientas de desarrollo, y las v32tools:

- la [referencia rápida del sistema](asmref.es.md#referencia-rápida-del-sistema) (pantalla,
  reloj, memoria y límites);
- la [sintaxis del lenguaje ensamblador](asmref.es.md#sintaxis-del-lenguaje-ensamblador),
  las [directivas de datos](asmref.es.md#directivas-de-datos-del-ensamblador) y un
  [programa mínimo](asmref.es.md#un-programa-mínimo);
- cada [instrucción](asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-detallada),
  los [registros](asmref.es.md#registros-de-vircon32), la
  [convención de llamada](asmref.es.md#convención-de-llamada) y los
  [códigos de error de la CPU](asmref.es.md#códigos-de-error-de-la-cpu);
- el [mapa de memoria](asmref.es.md#mapa-de-memoria-de-vircon32) y cada
  [puerto de E/S](asmref.es.md#ioports): temporizador, RNG, GPU, SPU, entrada, cartucho
  y tarjeta de memoria;
- la [BIOS](asmref.es.md#bios-de-vircon32) (textura y fuente) y los
  [formatos binarios](asmref.es.md#especificaciones-binarias-de-vircon32) (codificación de
  instrucciones, `.v32`, `.vbin`, `.vtex`, `.vsnd`, archivos de tarjeta de memoria);
- [trampas y detalles del hardware](asmref.es.md#trampas-y-detalles-del-hardware).

Los tutoriales enlazan con ella en lugar de repetirla.

## Las series de tutoriales

| Serie | Herramienta | Qué trata |
| --- | --- | --- |
| [v32as/](v32as/README.es.md) | [v32as], el ensamblador | Crear juegos en ensamblador de Vircon32: obtener e instalar las herramientas, un primer cartucho construido a mano y luego de forma automática, el ensamblador justo y necesario, el proceso de compilación (XML de ROM y scripts de compilación generados), el preprocesador y las bibliotecas de macros, el bucle de juego y la temporización, los gráficos (texturas, regiones, dibujo, texto), la entrada del mando, el sonido, tres juegos completos (Pong, Snake, un scroller), datos y mapas de tiles, la tarjeta de memoria, la depuración con v32sim y funciones avanzadas (objetos y enlazado, `--standard`, código automodificable, combinación con la salida del compilador) |
| [v32lua/](v32lua/README.es.md) | [v32lua], el compilador de Lua | Crear juegos en Lua: instalación, el proceso de compilación y sus indicaciones, Lua tal como funciona en esta máquina, el bucle de juego, gráficos, entrada, sonido, los mismos tres juegos, memoria, arenas y el recolector de basura, mapas de tiles y partidas guardadas, bibliotecas, funciones avanzadas (entre ellas el modo entero) y las referencias de las API nativa, de PICO-8 y de TIC-80 |
| [V32BASIC/](V32BASIC/README.es.md) | [V32BASIC], el traductor de BASIC a C | Crear juegos en BASIC: qué es V32BASIC y por qué genera C, instalación, un primer cartucho, el proceso de compilación (metacomandos, XML de ROM y scripts de compilación generados), BASIC en la máquina de palabras (enteros de 32 bits, cadenas sin recolector de basura, registros), el bucle de juego, gráficos con texturas y sprites, entrada, sonido, los mismos tres juegos, `DATA`, archivos de inclusión y la tarjeta de memoria, y memoria, ensamblador en línea y depuración |
| [v32cxx/](v32cxx/README.es.md) | [v32cxx], el transpilador de C++ a C | Crear juegos en C++ (y C): instalación, el proceso de compilación y sus directivas, el lenguaje tal como lo ofrece v32cxx, clases y RAII, herencia y `virtual`, memoria y asignadores, el bucle de juego y las escenas, gráficos, entrada, sonido, los mismos tres juegos, contenedores y cadenas, depuración y funciones avanzadas (combinar C y C++, bibliotecas, ensamblador en línea, tipos nativos, v32io, el backend v32cc) |
| [v32csharp/](v32csharp/README.es.md) | [v32csharp], el traductor de C# a C | Crear juegos en C#: qué es v32csharp y por qué genera C, instalación, un primer cartucho, el proceso de compilación (líneas de cartucho, XML de ROM y scripts de compilación generados), C# en la máquina de palabras y lo que queda fuera, clases, genéricos, delegados y colecciones, las tres formas de gestionar la memoria (`v32.Delete`, una arena, un recolector de basura), el bucle de juego, las escenas y los iteradores como guiones, gráficos y mapas de tiles, entrada, sonido y música con V32SYNTH, los mismos tres juegos, la tarjeta de memoria y las excepciones, y depuración y rendimiento |
| [v32cc/](v32cc/README.es.md) | [v32cc], el compilador de C | Crear juegos en C: obtención e instalación, un primer cartucho a mano y luego de forma automática, el proceso de compilación (indicaciones de cartucho, XML de ROM y scripts de compilación generados), C en la máquina de palabras, el bucle de juego, gráficos, entrada, sonido, los mismos tres juegos, datos y la tarjeta de memoria, proyectos de varios archivos, la biblioteca de C, sustituir el `compile` oficial, depuración, optimización |
| [v32opt/](v32opt/README.es.md) | [v32opt], el optimizador de ensamblador | Usar el optimizador sea cual sea el lenguaje en el que escribas, en cuatro itinerarios: el creador de juegos (instalación, una primera optimización, el gemelo optimizado de los scripts de compilación generados, elegir un nivel, comprobar que el cartucho más rápido sigue siendo el mismo juego, encontrar la pasada que lo rompió, cada lenguaje), el lector que conoce el ensamblador (leer la salida, las pasadas de mirilla, de función completa, de registros y de bucles), el estudiante (el optimizador como compañero de laboratorio, laboratorios con respuestas) y el programador experimentado en ensamblador (indicaciones, escribir para el optimizador, ajuste fino, perfiles y pruebas de rendimiento, depurar código optimizado, el interior de v32opt) |
| [v32sim/](v32sim/README.es.md) | [v32sim], el depurador y simulador | Depurar y probar programas de Vircon32 sin ventana: qué modela v32sim y hasta qué punto fiarse de él, instalarlo y elegir una BIOS, una primera sesión (puntos de ruptura, avanzar paso a paso, fotogramas completos, capturas de pantalla), examinar registros, memoria, puertos y mandos, puntos de ruptura y puntos de vigilancia, errores de la CPU, depuración a nivel de código fuente en C, cambiar registros, memoria y código en una sesión en marcha, scripts por lotes y códigos de salida, entrada de mando, teclado y ratón mediante scripts, capturas de pantalla y la pantalla de texto, un conjunto de pruebas para tres juegos, medir un fotograma (estadísticas de fotograma, el perfilador, comparar compilaciones), acelerar las ejecuciones largas, la tarjeta de memoria y el buzón v32dev, valores de Lua y el montón de v32lua, símbolos de C, trazas de la GPU y la SPU, y V32TRACE para cartuchos traducidos, los scripts auxiliares y las herramientas oráculo construidas sobre la lógica de la propia consola (qué hacer cuando v32sim y el emulador no coinciden), y una referencia rápida |

Todas las series tienen la misma forma: un índice (`README.md`) con el orden de
lectura y las convenciones, capítulos numerados (`01-introduction.md`,
`02-installing.md`, ...), cada uno terminado con una línea *anterior · índice · siguiente*,
y una carpeta `examples/` que contiene todos los programas completos de los
capítulos con sus recursos y el script que los genera.

## La cadena de herramientas de un vistazo

Un cartucho de Vircon32 (`.v32`) es un programa más las texturas y los sonidos que
usa. Las herramientas oficiales y las de la comunidad encajan así:

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32cxx| c
    bas[".bas"] -->|V32BASIC| c
    cs[".cs"] -->|v32csharp| c
    asm[".asm"] -->|"v32opt (opcional)"| asm
    asm -->|"v32as / assemble"| vbin[".vbin"]
    png[".png"] -->|png2vircon| vtex[".vtex"]
    wav[".wav"] -->|wav2vircon| vsnd[".vsnd"]
    img[".jpg, .gif, ..."] -->|MEDIAtoVIRCON| vtex
    snd[".mp3, .ogg, ..."] -->|MEDIAtoVIRCON| vsnd
    vbin --> packrom
    vtex --> packrom
    vsnd --> packrom
    xml["definición de ROM .xml"] --> packrom
    packrom --> v32["cartucho .v32"]
    v32 --> emu["emulador de Vircon32"]
    v32 --> emu2["v32emu (escritorio, navegador)"]
    v32 --> sim["v32sim (depurador)"]
```

| Herramienta | Propósito | Dónde |
| --- | --- | --- |
| `assemble` | ensamblador oficial: de `.asm` a `.vbin` | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `compile` | compilador de C oficial: de `.c` a `.asm` | DevTools |
| `png2vircon` | de imagen PNG a textura `.vtex` | DevTools |
| `wav2vircon` | de sonido WAV a `.vsnd` | DevTools |
| `packrom` | XML de definición de ROM + `.vbin` + texturas + sonidos a un cartucho `.v32` | DevTools |
| Emulador de Vircon32 | ejecuta cartuchos `.v32` | [Emulador](https://github.com/vircon32/ComputerSoftware/releases) |
| [v32as] | ensamblador y enlazador (`v32asld`): un sustituto directo de `assemble` con preprocesador de macros, XML de ROM y scripts de compilación generados, objetos, listados y salida de depuración | v32tools |
| [v32cc] | compilador de C: el dialecto oficial e ISO C, compilación separada, una biblioteca de C | v32tools |
| [v32cxx] | transpilador de C++ a C (`v32c++`, `v32c`) | v32tools |
| [V32BASIC] | traductor de BASIC: un dialecto de QBasic con sprites, sonido y partidas guardadas en tarjeta de memoria, a C para v32cc | v32tools |
| [v32lua] | compilador de Lua: de `.lua` (o cartuchos de PICO-8 / TIC-80) a `.asm`, XML de ROM y scripts de compilación | v32tools |
| [v32csharp] | traductor de C#: un subconjunto de C# a C para v32cc | v32tools |
| [v32opt] | optimizador de mirilla (peephole) y de flujo de datos para ensamblador generado | v32tools |
| [v32sim] | depurador y simulador en modo texto: puntos de ruptura, puntos de vigilancia, ejecuciones sin ventana, capturas de pantalla, perfilado | v32tools |
| [v32emu] | emulador para el escritorio y el navegador web, con el depurador de v32sim y los dispositivos de v32io; su versión web tiene un [IDE](v32emu-ide.es.md) con todas estas herramientas dentro | v32tools |
| [v32io] | bibliotecas de teclado, ratón, almacenamiento y puerto serie para periféricos de Vircon32 | v32tools |
| [MEDIAtoVIRCON] | conversor de medios: otros formatos de imagen y sonido (JPEG, GIF, MP3, Ogg, FLAC, ...) a `.vtex` / `.vsnd`, con FFmpeg | v32tools |

El metaproyecto [v32tools](https://github.com/wedge1020/v32tools) compila,
prueba e instala de una vez cualquier selección de las herramientas de la comunidad.

## Convenciones comunes a todos los documentos

- **Máquina direccionada por palabras.** Vircon32 no tiene bytes: toda dirección, tamaño
  y cantidad se expresa en palabras de 32 bits salvo que un documento diga lo contrario (la RAM tiene 4M
  palabras, es decir, 16 MB).
- **Pantalla.** 640 x 360 píxeles, origen arriba a la izquierda, x hacia la derecha, y
  hacia abajo, 60 fotogramas por segundo.
- **Los colores** se escriben `0xAABBGGRR`: alfa en el byte alto, rojo en el
  byte bajo.
- **Versiones.** Cada serie indica la versión de su herramienta que
  describe. La referencia describe las herramientas oficiales DevTools v26.11.05.
- **Salida real.** Los comandos y su salida están copiados de ejecuciones reales.
  Los programas de ejemplo se compilaron y ejecutaron con entrada por script en [v32sim]; cuando un
  capítulo no ha podido verificar algo (una plataforma), lo dice.
- **Las notas** usan los recuadros de GitHub: *Nota* para algo que vale la pena saber, *Consejo*
  para una forma mejor, *Importante* para algo que puede causar problemas,
  *Atención* para algo que puede hacerte perder trabajo.

## Estructura del repositorio

```text
README.md        this overview
asmref.md        the Vircon32 assembly language and hardware reference
v32emu-ide.md    following along in the IDE of v32emu, in a browser
library.json     the list of pages and examples for that IDE (make library writes it)
images/          the reference's figures (from the specification documents)
v32as/           the v32as tutorial series and its examples/
v32lua/          the v32lua tutorial series, API references and examples/
V32BASIC/        the V32BASIC tutorial series and its examples/
v32cxx/          the v32cxx tutorial series and its examples/
v32csharp/           the v32csharp tutorial series and its examples/
starfall.md      the shared spec of the scroller game (identical in every series)
v32cc/           the v32cc tutorial series and its examples/
v32opt/          the v32opt tutorial series and its examples/
v32sim/          the v32sim tutorial series and its examples/
tools/           checklinks.py (links and #anchors), checki18n.py (translations), stampversion.py (tool versions),
                 library.py (library.json), site.py (the web pages)
.github/         the workflow that publishes the web pages
*.es.md *.fr.md  the Spanish and French translation beside every page
Makefile         version, archive, check
VERSION          the version of this repository
```

## Mantenimiento de este repositorio

```sh
make check        # todos los enlaces relativos y #anclas se resuelven, y las traducciones están al día (python3)
make library      # tras añadir o renombrar una página o un ejemplo: escribe library.json de nuevo (make check avisa cuándo)
make library-zip  # ../v32ref-library-YYYYMMDD.zip: páginas y ejemplos en un solo archivo, para el IDE sin servidor
make site         # ../v32ref-site: las páginas web con el IDE, tal como las publica .github/workflows/pages.yml
make examples     # compila todos los ejemplos de v32as, v32cc, v32cxx, v32csharp, v32lua y V32BASIC (necesita las herramientas de cada serie en el PATH)
make clean        # elimina los productos de compilación de los ejemplos
make version      # estampa la versión de v32ref (VERSION) e informa de las versiones de herramientas que describen los documentos
make version VERSION=20261201-dev   # primero fija una nueva versión de v32ref y luego la estampa
make version v32lua=20261130-release            # ahora los documentos describen esta v32lua
make version v32as=20261201-dev v32sim=20261201-dev devtools=v26.12.01   # varias a la vez
make version v32lua=20261130-release DRY=1      # solo lista lo que cambiaría
make archive      # ../v32ref-project-YYYYMMDD.zip (la fecha de la versión)
```

`make version` mantiene separados dos tipos de versión. La versión propia de v32ref
(`VERSION`, `YYYYMMDD-status`) se estampa en este archivo. La versión de
cada herramienta que describen los documentos se registra en `TOOLVERSIONS` (un
par `tool version` por línea; las herramientas `v32as`, `V32BASIC`, `v32cc`, `v32cxx`, `v32csharp`, `v32lua`,
`v32opt`, `v32sim`, `v32io`, `MEDIAtoVIRCON` como `YYYYMMDD-status`, y `devtools` como
`vYY.MM.DD`). Dar el nombre de una herramienta como variable ejecuta `tools/stampversion.py`,
que reescribe, en cada `*.md` (y en las líneas de comentario de los fuentes de ejemplo),
solo una versión ligada al nombre de esa herramienta: `v32lua <version>`,
v32lua `` `<version>` ``, `v32lua version <version>`,
`v32lua (<version>)`, las líneas de salida de `--version`, las filas de tablas y
`v32lua-<version>-linux.zip`. Deja intactas las versiones de otras herramientas, las fechas sueltas
y los umbrales ("before <version>", "<version> and later"), y
también una versión precedida por palabras de historial ("since v32sim <version>",
"Before v32cc <version>", "This needs v32cc <version>", "new in v32lua
<version>"), que nombra la versión en la que algo cambió. Lista
cada archivo modificado con un recuento e imprime cualquier aparición restante de la
versión antigua que no haya tocado, para que la revises a mano. Para `devtools`
solo se sustituye la versión registrada, de modo que un historial como "Dev Tools
vOLD was the newest" se mantiene. Una versión mal formada se rechaza. Ejecutar
`python3 -I tools/stampversion.py --dry-run v32lua=...` hace lo mismo que `DRY=1`.

Cada página tiene al lado una traducción al español (`NOMBRE.es.md`) y otra
al francés (`NOMBRE.fr.md`), y una línea de idiomas al principio enlaza las tres.
Los enlaces de una traducción apuntan a páginas del mismo idioma. Cuando
cambies una página, lleva el cambio a las dos traducciones: `make check`
ejecuta `tools/checki18n.py`, que avisa de una traducción que falta, de una
línea de idiomas incorrecta y de una traducción cuyos encabezados o bloques
de código ya no coinciden con la página en inglés. `make version` sella la
línea de versión de los tres README, y `tools/stampversion.py` también
reconoce la redacción en español y en francés que rodea la versión de una
herramienta.

Las páginas web salen de la rama `main` del repositorio: `.github/workflows/pages.yml` las genera con `tools/site.py` y las publica
con GitHub Pages (Settings, Pages, Source: GitHub Actions). Mientras `main` no tenga una versión con estas páginas, las publica un envío (push) a `dev`; para ello hay que permitir `dev` en Settings, Environments, `github-pages`. El IDE no se copia en este repositorio; las páginas lo cargan desde las
propias páginas de [v32emu], que están junto a ellas en `wedge1020.github.io/v32emu/`.

Las correcciones y el material nuevo son bienvenidos como issues o pull requests.
Mantener todos los ejemplos compilando con las herramientas actuales es la mejor
comprobación del texto, así que compila los ejemplos (y ejecuta `make check`)
antes de enviar un cambio.

[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32cxx]: https://github.com/wedge1020/v32cxx
[v32lua]: https://github.com/wedge1020/v32lua
[V32BASIC]: V32BASIC/README.es.md
[v32csharp]: https://github.com/wedge1020/v32csharp
[v32emu]: https://github.com/wedge1020/v32emu
[v32opt]: https://github.com/wedge1020/v32opt
[v32sim]: https://github.com/wedge1020/v32sim
[v32io]: https://github.com/wedge1020/v32io
[MEDIAtoVIRCON]: https://github.com/wedge1020/MEDIAtoVIRCON

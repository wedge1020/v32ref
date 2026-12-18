[English](11-seeing-the-screen.md) | **Español** | [Français](11-seeing-the-screen.fr.md)

# 11. Ver la pantalla

v32sim dibuja todo lo que dibuja un cartucho, con un modelo por software de la GPU de la consola, así que la pantalla se puede examinar sin ventana de emulador: como una imagen PNG, con una cuadrícula y contornos para ver dónde ha caído cada cosa, o como texto cuando el programa escribe con la fuente de la BIOS. Este capítulo cubre las dos cosas, y hasta dónde llega la vista de texto.

Los programas son el Pong de la serie de v32as (gráficos y texto) y `typer` del [capítulo 10](10-input-from-a-script.es.md), que ahora muestra su mensaje BUSY en rojo. Las órdenes para Pong se ejecutan desde `v32as/examples/pong`, y las demás desde su carpeta en [`examples/`](examples/README.es.md).

## Contenido

- [Qué dibuja el modelo de la GPU](#qué-dibuja-el-modelo-de-la-gpu)
- [La orden screenshot](#la-orden-screenshot)
- [Capturas en fotogramas elegidos: --screenshot-at](#capturas-en-fotogramas-elegidos---screenshot-at)
- [Cuál es el fotograma 60](#cuál-es-el-fotograma-60)
- [Una cuadrícula: screengrid](#una-cuadrícula-screengrid)
- [Contornos: highlight](#contornos-highlight)
- [La pantalla de texto: console](#la-pantalla-de-texto-console)
- [Texto que la consola no puede ver](#texto-que-la-consola-no-puede-ver)
- [Colores](#colores)
- [Resumen](#resumen)

## Qué dibuja el modelo de la GPU

La GPU de Vircon32 dibuja rectángulos de textura ("regiones") en un framebuffer de 640 × 360: tal cual, ampliados, girados, con un color multiplicador y un modo de mezcla, y como mucho unas nueve pantallas de píxeles por fotograma (`GPU_RemainingPixels`). La GPU de v32sim hace lo mismo, con el mismo muestreo por vecino más cercano, la misma mezcla y el mismo presupuesto de píxeles, así que un dibujo que la consola descartaría por falta de píxeles también se descarta en v32sim. El modelo está hecho para dar el mismo resultado en todos los hosts, hasta el último bit, así que una captura tomada hoy se puede comparar byte a byte con una tomada el año que viene, o en otra máquina.

Dos cosas que conviene saber:

- v32sim pinta de forma diferida: los dibujos se ponen en cola y se pintan cuando algo necesita los píxeles (una captura, un estado guardado). Esto no cambia nada visible, solo la velocidad. `--gpu-eager` pinta cada dibujo en el acto, si quieres comparar.
- `--turbo`, un `--fast` más rápido para ejecuciones que nadie mira (consulta "Turbo mode" en el README de v32sim), puede descartar dibujos en cola de un programa que nunca borra la pantalla, y lo avisa cuando toma una captura. Usa `--fast` para las ejecuciones que toman capturas.

## La orden screenshot

`screenshot [FILE]` escribe la pantalla en un archivo PNG, tal como está en ese momento. Sin nombre, el archivo es `v32sim.DATESTAMP.png`. El capítulo 3 la usó con `tally`. En una sesión, tras `run N` o un `continue` que se detiene al final de un fotograma, la pantalla es el fotograma terminado. Tras un punto de ruptura en mitad de un fotograma, es lo que el programa ha dibujado hasta entonces: una forma de ver cómo se construye un fotograma, dibujo a dibujo, con `next`.

## Capturas en fotogramas elegidos: --screenshot-at

Una ejecución sin interfaz toma capturas con `--screenshot-at=FRAMES`, una lista de fotogramas separados por comas: `60`, un intervalo `60-90` (todos sus fotogramas) o un intervalo con paso `60-120/30`. `--screenshot-file=PATTERN` da nombre a los archivos; el `%d` que contenga se convierte en el número de fotograma (por defecto es `v32sim-shot-%05d.png`). La pantalla de título de Pong, y luego tres momentos de una partida:

```text
$ v32sim -r -q -x --fast --max-frames=20 --screenshot-at=10 --screenshot-file=title-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 10: wrote title-10.png
$ v32sim -r -q -x --fast --max-frames=130 --input='START@30,UP@40-80' --screenshot-at=60-120/30 \
      --screenshot-file=play-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 60: wrote play-60.png
[screenshot] frame 90: wrote play-90.png
[screenshot] frame 120: wrote play-120.png
```

![La pantalla de título de Pong, fotograma de cartucho 10](images/ch11-pong-title.png)

Las líneas `[screenshot]` van a stderr. Con `-x`, el código de salida es 0 cuando la ejecución alcanzó su límite de fotogramas con todas las capturas tomadas. Si `--max-frames` es demasiado pequeño, la ejecución continúa hasta tomar la última captura, así que una prueba no puede perderse una por contar mal.

**Pasa siempre `--max-frames`.** Sin él, un juego que nunca se detiene se ejecuta para siempre: las capturas se escriben, y después nada termina la ejecución.

## Cuál es el fotograma 60

`--screenshot-at`, igual que `--input`, cuenta **fotogramas de cartucho**: el fotograma 0 es el primer fotograma que ejecuta el cartucho ([capítulo 1](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas)). `run N` en una sesión cuenta fotogramas de consola desde el encendido. Con StubBios difieren en dos, así que en una sesión `run 62` y luego `screenshot` da la misma imagen que `--screenshot-at=60`:

```text
$ v32sim -r -q -x --fast --max-frames=100 --screenshot-at=60 --screenshot-file=stub-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote stub-60.png
$ printf 'run 62\nscreenshot run62.png\n' | v32sim -q --fast bin/tally.v32
[screenshot] wrote run62.png
$ cmp run62.png stub-60.png && echo same
same
```

Con StandardBios, el cartucho arranca tras un logotipo de unos 250 fotogramas. El mismo `--screenshot-at=60` sigue dando la misma imagen, que es precisamente para lo que se cuentan fotogramas de cartucho. Pero `--max-frames` cuenta fotogramas de consola, así que tiene que dejar sitio para el logotipo:

```text
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=200 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[WARNING] --screenshot-at: no screenshot taken: the cartridge never started (the BIOS did not hand over to it before the run ended)
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=300 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote std-60.png
$ cmp std-60.png stub-60.png && echo same
same
```

## Una cuadrícula: screengrid

Cuando un sprite está "desplazado unos píxeles", la pregunta es: ¿desplazado respecto a qué? `screengrid on` mezcla una cuadrícula tenue en las capturas, con las coordenadas en píxeles a lo largo de los bordes. Por defecto hay una línea cada 40 píxeles, 16 columnas por 9 filas. `screengrid 20` o `screengrid 32 30` cambian el espaciado, y `screengrid color yellow` o `screengrid alpha 30` cambian el aspecto. `screengrid` a secas muestra los ajustes:

```text
screengrid: off, every 40 x 40 pixels (16 columns, 9 rows), #00FF00 at 55%, labels on
noextra: off
```

La cuadrícula solo se pinta sobre el PNG. La pantalla del programa, que el programa podría volver a leer, nunca la contiene. En la línea de órdenes, `--screengrid` la activa para todas las capturas, y `--screengrid=20x20,color=yellow,alpha=30,nolabels` la configura.

## Contornos: highlight

`highlight TEXTURE:REGION [COLOUR]` dibuja en las capturas el contorno de cada dibujo de una región de textura: un píxel justo por fuera de cada cuadrilátero, incluidos los dibujos ampliados y girados. `bios:N` es una región de la textura de la BIOS. Responde a "¿adónde ha ido este sprite?" y "¿cuántos hay?", incluso para un sprite que se dibuja transparente, demasiado pequeño o fuera de la pantalla.

Pong dibuja sus palas, su pelota y la red con una sola región: la región 256 de la textura de la BIOS, un único píxel blanco, ampliado al tamaño de cada rectángulo (es lo que hace el `lib/draw.asm` de la serie de v32as). Dibuja su contorno en amarillo, sobre una cuadrícula:

```text
$ v32sim -q --fast --input='START@30,UP@40-80' bin/pong.v32 <<'EOF'
run 100
screengrid on
highlight bios:256 yellow
run 1
screenshot grid.png
screenshot --plain plain.png
highlight
EOF
[screenshot] wrote grid.png
[screenshot] wrote plain.png
highlight: on, 1 region, 18 outlines on the screen
  texture -1 region 256  #FFFF00
```

![Pong en el fotograma de consola 101, con una cuadrícula de 40 píxeles y cada dibujo de la región 256 de la BIOS contorneado en amarillo](images/ch11-pong-grid.png)

Dieciocho contornos: 15 trazos de la red, dos palas y la pelota. La pala izquierda está arriba del todo, tras 40 fotogramas de Arriba. La pelota está cerca de x = 270, y = 175, camino de la izquierda. Los contornos solo recogen los cuadriláteros dibujados después de la orden `highlight`, por eso el script ejecuta un fotograma más antes de la captura. Las cifras del marcador son caracteres de la fuente de la BIOS, otra región, así que no tienen contorno.

`screenshot --plain` deja fuera la cuadrícula y los contornos en una imagen. `noextra on` hace lo mismo en todas las capturas hasta `noextra off`, y conserva los ajustes. En la línea de órdenes: `--highlight=bios:256:yellow,0:3` (separados por comas) y `--noextra`. `highlight off` oculta los contornos y `highlight clear` los olvida.

## La pantalla de texto: console

El [capítulo 4](04-looking-at-the-machine.es.md#el-texto-de-la-pantalla) presentó `console`: el texto que el programa dibujó con la fuente de la BIOS, devuelto como texto. No es reconocimiento de caracteres. v32sim anota cada dibujo de una región de la fuente (número de región = código de carácter) y dónde se dibujó. Los capítulos 9 y 10 lo usaron en scripts: `until "TEXT"` espera un texto, `expect console "TEXT"` lo comprueba y `--console` imprime la pantalla de texto al final de una ejecución sin interfaz.

```text
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
```

`console FILE` escribe el texto en un archivo, para hacer un `diff` con una pantalla esperada.

## Texto que la consola no puede ver

Los caracteres de la fuente de la BIOS miden 10 × 20 píxeles, y en la pantalla caben 64 × 18. La consola es esa **cuadrícula**: un carácter solo se ve si se dibujó en una posición de la cuadrícula, con x múltiplo de 10 e y múltiplo de 20, sin escalar. `typer` y `tally` imprimen en esas posiciones. Pong centra su texto, y la consola apenas ve nada de su pantalla de título:

```text
$ v32sim -r -q -x --fast --max-frames=20 --console bin/pong.v32 < /dev/null









                          > 1 PLAYER <
```

Compáralo con la captura de arriba. La biblioteca de texto de v32as centra una cadena en x = 320 − 5 × longitud:

| Texto | Longitud | x | y | ¿En la cuadrícula? |
|---|---|---|---|---|
| `P O N G` | 7 | 285 | 100 | no (x) |
| `> 1 PLAYER <` | 12 | 260 | 180 | sí |
| `  2 PLAYERS  ` | 13 | 255 | 210 | no (x e y) |
| `UP/DOWN: MODE     START: PLAY` | 29 | 175 | 280 | no (x) |

Solo "1 PLAYER", con una longitud par y una y múltiplo de 20, cae en la cuadrícula. Durante una partida, las puntuaciones de Pong también quedan fuera de la cuadrícula, y `--console` no imprime nada en absoluto.

Así que la consola es una herramienta para programas que escriben texto en la cuadrícula: programas en modo texto, superposiciones de depuración, la pantalla de error de StubBios. Para los demás programas, una prueba mira en otro sitio:

- en la **RAM**: el estado, las puntuaciones y las posiciones de Pong están en sus primeras palabras (capítulos 10 y 12), y `expect` los comprueba;
- en los **píxeles**: una captura comparada con otra que se sabe correcta (capítulo 12);
- en **lo que se dibujó**: `stats` cuenta los dibujos de la GPU por región, y `expect stats` comprueba las cuentas.

## Colores

La consola guarda el color multiplicador de cada carácter que ve. `console --attrs` añade una cuadrícula tras el texto, con una cifra hexadecimal por celda: el color de la celda entre los 16 colores ANSI (0 negro, 1 rojo, ..., 7 gris claro, de 8 a F los brillantes, F blanco), o `.` para una celda vacía. `typer` imprime BUSY en rojo tras cada línea:

![typer tras una línea, con BUSY en rojo](images/ch11-typer-busy.png)

```text
$ printf 'run 10\nkbd type "hi\\n"\nrun 12\nconsole --attrs\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  >

  LAST: hi

  LINES 1
  KEYS  3

  BUSY
-- fg --

..FFFF.F.FFFF.FFF.FFFFF.FFFFF

..F

..FFFFF.FF

..FFFFF.F
..FFFF..F

..9999
```

`9` es rojo brillante: `COLOR_RED` es rojo puro, y el más cercano de los 16 colores es el brillante. Una prueba puede ahora comprobar que una palabra está en rojo, con `grep` sobre la cuadrícula. `console --attrs=all` añade una cuadrícula `-- bg --` para los programas que dibujan un fondo detrás de cada carácter (como hace el terminal de 80 × 24 de v32c++).

Para *ver* los colores, `console color 16` (o `256`, `true`) imprime el texto con códigos de escape ANSI, para un terminal; `none` es el valor por defecto de la orden. `--console-color=MODE` hace lo mismo para `--console` y `--tty`, y `--tty` elige lo que admita el terminal. El carácter 20 de la fuente de la BIOS es un bloque de cursor; `console cursor COLOUR` o `--cursor-color=COLOUR` le cambia el color, para distinguirlo del texto en un terminal.

## Resumen

| Para... | Usa |
|---|---|
| guardar la pantalla ahora | `screenshot [FILE]`, `screenshot --plain FILE` |
| guardarla en fotogramas de cartucho | `--screenshot-at=60,100-120/10 --screenshot-file=shot-%d.png`, con `--max-frames` |
| poner una cuadrícula sobre las capturas | `screengrid on`, `screengrid 20`, `--screengrid[=SPEC]` |
| contornear los dibujos de un sprite | `highlight TEX:REGION [COLOUR]`, `highlight bios:N`, `--highlight=T:R[:C]` |
| dejar fuera la cuadrícula y los contornos | `noextra on`, `--noextra` |
| leer el texto de la cuadrícula de la fuente de la BIOS | `console`, `console FILE`, `--console`, `until`, `expect console` |
| comprobar los colores del texto | `console --attrs[=fg\|bg\|all]` |
| imprimir el texto en color | `console color 16\|256\|true`, `--console-color=MODE` |

El capítulo 12 junta los capítulos 9 a 11 en pruebas para tres juegos.

---

← [10. Entrada desde un script](10-input-from-a-script.es.md) · [Índice](README.es.md) · [12. Probar un juego](12-testing-a-game.es.md) →

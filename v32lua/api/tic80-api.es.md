[English](tic80-api.md) | **Español** | [Français](tic80-api.fr.md)

# Referencia de la capa de TIC-80 y guía para portar

v32lua puede compilar programas de **TIC-80** para Vircon32. Como con la
[capa de PICO-8](pico8-api.es.md), no se emula nada: el Lua del cartucho se
convierte en ensamblador de Vircon32, y una capa de funciones con la forma de
las de TIC-80 traslada la pantalla de 240 x 136, la paleta de 16 colores, la
hoja de sprites, el mapa, los botones y el sonido de TIC-80 a la GPU, la SPU y
los mandos de la consola. Esta página cubre cómo entra un cartucho, qué hace
en este hardware cada función admitida y cuánto cuesta, cómo se genera el
sonido, el modelo de memoria, las opciones de compilación específicas de
TIC-80 (`--tic80-commit`, `--bdr-step`, `--hook-fn`, `--skip-fn`), qué falta y
cómo escribir programas nuevos al estilo de TIC-80.

Describe v32lua `20270101-release`, comprobado contra el código fuente del
compilador (`src/intrinsics/tic80.c`, `src/intrinsics/core.c`,
`src/runtime/tic80.s`, `src/generator.c`) y el
[doc/TIC80.md](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md) del proyecto original.
La lista de funciones de abajo procede del código fuente, porque el documento
del proyecto original describe comportamientos pero no tiene una tabla
completa de funciones. La API nativa está en [native-api.md](native-api.es.md);
el hardware, en la [referencia](../../asmref.es.md).

## Contenido

- [Qué es la capa](#qué-es-la-capa)
- [Cómo entra un cartucho](#cómo-entra-un-cartucho)
- [Pantalla y paleta](#pantalla-y-paleta)
- [Puntos de entrada](#puntos-de-entrada)
- [Referencia de funciones](#referencia-de-funciones)
  - [Dibujo](#dibujo)
  - [Entrada](#entrada)
  - [Sonido](#sonido)
  - [Memoria y partidas guardadas](#memoria-y-partidas-guardadas)
  - [Sistema](#sistema)
  - [Funciones compartidas con la API nativa](#funciones-compartidas-con-la-api-nativa)
- [Síntesis de sonido](#síntesis-de-sonido)
- [Modelo de memoria, bancos y sync](#modelo-de-memoria-bancos-y-sync)
- [RAM de pantalla y BDR](#ram-de-pantalla-y-bdr)
- [Opciones de compilación para cartuchos de TIC-80](#opciones-de-compilación-para-cartuchos-de-tic-80)
- [Pausa, reinicio y salida](#pausa-reinicio-y-salida)
- [Rendimiento](#rendimiento)
- [No admitido y diferente](#no-admitido-y-diferente)
- [Escribir código nuevo al estilo de TIC-80 para Vircon32](#escribir-código-nuevo-al-estilo-de-tic-80-para-vircon32)

## Qué es la capa

```mermaid
flowchart LR
  A["game.lua o game.tic"] --> B["v32lua"]
  B --> C["game.asm: tu código y<br/>el entorno de ejecución de la capa"]
  B --> D["17 texturas de la hoja de sprites<br/>una por color clave"]
  B --> E["textura de formas<br/>círculos predibujados"]
  B --> F["SFX y música .vsnd<br/>sintetizados al compilar"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

* **Los recursos de TIC-80 se generan en tiempo de compilación.** Los tiles,
  los sprites, el mapa, los indicadores, la paleta, las formas de onda, los
  SFX, los patrones y las pistas se leen del cartucho; los gráficos se
  convierten en texturas, y el sonido se *renderiza* como sonido muestreado
  mediante una adaptación del propio motor de sonido de TIC-80. Escribir en la
  hoja de sprites o en los registros de sonido en tiempo de ejecución no
  cambia lo que se ve ni lo que se oye.
* **Una textura por color clave.** Un `spr()` de TIC-80 puede declarar
  transparente cualquier color de la paleta, y la mezcla de la GPU no puede
  usar un color como clave. Por eso la capa construye **17 copias de la hoja
  de sprites** (con los colores 0-15 transparentes, y una totalmente opaca),
  `<out>_colorkey_N.vtex`, y `spr` selecciona la textura según su argumento de
  color clave. Por eso el XML de un cartucho de TIC-80 lista diecisiete
  texturas, y por eso un cartucho así no puede declarar su propia
  `--#texture`.
* **Dibujar son órdenes de la GPU.** Las formas son dibujos de una muestra de
  color sólido, los círculos están prerrenderizados y el texto es la fuente de
  la BIOS con zoom. No hay ningún búfer de fotograma que puedas leer, salvo la
  [RAM de pantalla](#ram-de-pantalla-y-bdr) emulada opcional.

Una función que definas tú (`function pal(...)`) sustituye a la integrada de
ese nombre.

## Cómo entra un cartucho

| Entrada | Qué ocurre |
|---|---|
| `v32lua game.lua` | Un proyecto `.lua` de TIC-80: el código, más las secciones al estilo `-- <TILES>` ... `-- </TILES>` que TIC-80 añade al final (tiles, sprites, mapa, indicadores, paleta, ondas, SFX, patrones, pistas). La API se elige automáticamente cuando el archivo define `TIC()`. |
| `v32lua game.tic` | Un cartucho binario (**solo Lua**): se lee fragmento a fragmento y se convierte exactamente en el texto que TIC-80 escribe para un proyecto `.lua`, así que ambos compilan al mismo programa. Los cartuchos envueltos en PNG y los antiguos con código comprimido se rechazan con un mensaje. Para el sonido solo se lee el banco 0. |
| `--#api "tic80"` o `--api tic80` | Fuerza la capa para un archivo que no define `TIC()` al principio de una línea. |

`--title`, `--api` y `--rate` funcionan como en los cartuchos de PICO-8. Sin
`--title`, el título son los metadatos `-- title:` del cartucho, con el prefijo
`[TIC80] `.

Las secciones del cartucho son comentarios de Lua normales (`-- 001:` + 64
dígitos hexadecimales por cada tile de 8 x 8, un dígito por píxel; el mapa son
dos dígitos hexadecimales por celda; la paleta son 16 colores como tripletes
`RRGGBB`). Un cartucho sin sección `<PALETTE>` usa la paleta por defecto de
TIC-80 (Sweetie-16). Los bancos 1-7 vienen de secciones con un dígito de banco
(`-- <MAP1>` ...); consulta [sync](#modelo-de-memoria-bancos-y-sync).

## Pantalla y paleta

La pantalla de 240 x 136 de TIC-80 se escala por **2,625** sobre la pantalla
de 640 x 360 de Vircon32 (630 x 357 píxeles). El código de escalado multiplica
cada coordenada por 2,625 y redondea, sin desplazamiento, así que la imagen
queda arriba a la izquierda de la pantalla y deja una franja de 10 píxeles a la
derecha y 3 filas abajo (deducido del código fuente; la documentación no indica
la colocación). Un píxel de TIC-80 es un bloque de unos 2 o 3 píxeles de
pantalla.

TIC-80 dibuja en píxeles enteros, y la capa también: `spr`, `pix`, `print`,
`map`, `rect` y los círculos **truncan x e y hacia cero** (el comportamiento
propio de TIC-80) antes de escalar. Un sprite en y = 112.6 se dibuja en la
fila 112. (Antes de esto, las posiciones fraccionarias se redondeaban
*después* del escalado de 2,625x, y un sprite que se asentaba en el suelo en
112.0 / 112.2 / 112.6 temblaba una fila de pantalla cada vez.) `line` conserva
los extremos fraccionarios, como hace la de TIC-80.

La paleta tiene 16 entradas, tomadas del cartucho; los colores son índices
0-15 (`& 15`). Como la GPU no tiene hardware de paleta, un cambio de paleta en
tiempo de ejecución solo recolorea lo que se dibuja después, y nunca los
píxeles que ya están en pantalla.

## Puntos de entrada

| Función | Significado |
|---|---|
| `TIC()` | **Obligatoria.** Se llama una vez por fotograma de Vircon32 (60 por segundo, como TIC-80). |
| `BOOT()` | Opcional. Se llama una vez al arrancar, antes del primer `TIC()`. |
| `BDR(row)` | Opcional. Función de respuesta de paleta por línea de barrido, solo para la [RAM de pantalla](#ram-de-pantalla-y-bdr). |

`SCN`, `OVR` y `MENU` no se reconocen: si los defines, son funciones normales
a las que nadie llama. Start (en el primer mando) pone el cartucho en pausa,
así que `btn()` nunca lo ve.

## Referencia de funciones

Los argumentos entre corchetes son opcionales. Todas las coordenadas van en
píxeles de TIC-80.

### Dibujo

| Función | Notas y coste |
|---|---|
| `cls([c])` | Borra con el color de paleta `c` (0 por defecto). Un número 0-15 (cualquier número por debajo de 2^24, tomado `& 15`, literal o no) se busca en la paleta del cartucho; una cadena `"#RRGGBB"` o `"0xRRGGBB"` es un color opaco (ocho dígitos se toman como una palabra de color en bruto); un número *literal* de 2^24 o más es una palabra `0xAABBGGRR` en bruto. Una variable que contenía 8 llegaba antes a la GPU como los bits de un float32 (negro con alfa del 25 %, mezclado sobre el fotograma anterior: una «estela de CRT»); `--allow-float-as-clearcolor` lo recupera a propósito. |
| `pix(x, y, color)` | **Solo escritura**: fija un píxel; la forma de lectura de dos argumentos de TIC-80 no está disponible (la llamada necesita los tres argumentos). |
| `line(x0, y0, x1, y1, color)` | Conserva los extremos fraccionarios. Los cinco argumentos son obligatorios. |
| `rect(x, y, w, h, color)` | Relleno. **Fíjate en la forma con ancho/alto.** Un único dibujo escalado de una muestra de color sólido. Los argumentos se truncan a enteros; un `w` o `h` de 0 o menos no dibuja nada. Una llamada cuyos x, y, w, h son literales enteros y que queda completamente dentro de la pantalla se dibuja **en línea**: el compilador calcula la escala y la posición y emite directamente las escrituras de la GPU, sin llamada. |
| `rectb(x, y, w, h, color)` | Borde; cuatro dibujos de muestra de color. |
| `tri(x1, y1, x2, y2, x3, y3, color)` | Triángulo relleno según la regla propia de TIC-80 (un punto está dentro cuando los tres pesos baricéntricos son no negativos, así que vale cualquier orden de vértices y los triángulos degenerados no dibujan nada). Ensamblador nativo: encuentra el tramo de cada fila y lo dibuja como una sola copia de muestra de color, así que **un dibujo de la GPU y unos 100 ciclos de CPU por fila**. |
| `circ(x, y, r, color)`, `circb(x, y, r, color)` | Los píxeles propios de TIC-80 (su algoritmo de elipse sobre el cuadrado que contiene el círculo, comprobado píxel a píxel). Cada radio hasta 31 se prerrenderiza en una pequeña textura blanca (256 x 407, solo en los cartuchos que dibujan círculos) y se dibuja como **una región con zoom** teñida con el color de multiplicación: 180 ciclos con cualquier radio hasta 31, entre 3 y 28 veces más rápido que punto a punto. Los círculos más grandes se dibujan con el algoritmo, un rectángulo por tramo. |
| `spr(id, x, y [, colorkey [, scale [, flip [, rotate [, w [, h]]]]]])` | `colorkey` es un índice de paleta que se hace transparente (omitido: ninguno). `scale` multiplica el 2,625x. Los volteos son escalas negativas de la GPU; las rotaciones de 90 y 270 grados usan `DrawRegionRotozoomed`; los sprites de varios tiles eligen sus tiles de origen y sus celdas exactamente como lo hace TIC-80 (las 16 combinaciones de volteo x rotación, 1 x 1 y 2 x 2, comprobadas píxel a píxel). |
| `map([x, y, w, h, sx, sy, colorkey, scale, remap])` | Todo opcional: los valores por defecto dibujan la primera pantalla (0, 0, 30, 17, 0, 0, sin clave, 1). La función de respuesta `remap` **no está admitida** (se da un aviso y se ignora). Dibuja sus propias celdas sin llamar a `spr`: textura, escala y fila se fijan una vez, unos **30 ciclos por celda** (antes eran unos 240), y las celdas que muestran el tile 0 se saltan cuando el tile 0 es totalmente transparente con el color clave. Unas 9 veces más rápido que la versión con un `spr` por celda. |
| `print(text [, x [, y [, color [, fixed [, scale [, smallfont]]]]]])` | Por defecto x = 0, y = 0, color = 15. Los glifos son la fuente de la BIOS con zoom a una celda de 6 x 6 (1,3125 x 0,984 veces `scale`; la fuente pequeña 0,79 x 0,82) y avanzan 6 píxeles de TIC-80 por `scale` en cada carácter (4 con la fuente pequeña). Devuelve el ancho, `#text * 6 * scale`. `fixed` se ignora: la fuente de TIC-80 es proporcional y esta de ancho fijo, así que centrar con el ancho devuelto funciona, pero el texto es algo más ancho que el de TIC-80. El argumento de texto es obligatorio. |
| `trace(msg [, color])` | Se evalúa y se ignora: devuelve `nil`. |

Los círculos y los rectángulos se **recortan a la pantalla de 240 x 136**
antes de llegar a la GPU, y los que quedan totalmente fuera no se dibujan.
Esto importa porque la GPU carga cada dibujo con todo su tamaño escalado en un
presupuesto por fotograma de 9 pantallas, esté en pantalla o no, y se salta
sin avisar todos los dibujos posteriores una vez agotado. La pantalla de
título de un juego desplazaba 294 círculos de nubes, casi todos fuera de la
pantalla: 29 pantallas por fotograma, así que el título y la bruja, dibujados
al final, no aparecían nunca; recortados, costaban 5,3. Un círculo que cruza el
borde izquierdo o el superior se recorta en pasos enteros de 8 píxeles (21
píxeles de pantalla) para que sus píxeles sigan en la misma cuadrícula.

Con `--fast-circles` (o la indicación), un círculo *relleno* de radio mayor
que 31 es el disco de radio 31 ampliado: un dibujo en lugar de unos 1,2 por
unidad de radio (de 2.893 a 200 ciclos con radio 40), a costa de que difieran
alrededor del 1,5 % de los píxeles de su borde. Los contornos nunca se
aproximan: escalar un anillo lo engrosaría.

### Entrada

| Función | Notas |
|---|---|
| `btn(id)` | Verdadero mientras se mantiene. `id` se redondea hacia abajo y se enmascara a 0-31. |
| `btnp(id [, hold, period])` | Verdadero en el fotograma de la pulsación; con `hold` y `period` indicados y >= 0, se repite una vez que el botón lleva `hold` fotogramas pulsado, cada `period` fotogramas (`period` 0: en cada fotograma). **Sin repetición automática por defecto.** Sigue el `core/io.c` de TIC-80. |
| `key([code])`, `keyp([code [, hold, period]])` | Un teclado real a través de un dispositivo v32kbd (abajo). `key()` y `key(0)` son «cualquier tecla». |
| `mouse()` | Un ratón real a través de un dispositivo v32mouse (abajo). |
| `kbd.*`, `mouse.*` | Texto tecleado, eventos, puerto, límites, velocidad: consulta [native-api](native-api.es.md#teclado-y-ratón). |

**Ids de botón.** `id // 8` es el jugador (mando 0-3) e `id % 8` el botón:

| `id % 8` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| Botón | Arriba | Abajo | Izquierda | Derecha | A | B | X | Y |

Así, el jugador 1 usa los ids 0-7, el jugador 2 los 8-15, etcétera. El orden
de PICO-8 es distinto (izquierda, derecha, arriba, abajo), así que no mezcles
las dos numeraciones. L, R y Start de Vircon32 no tienen id en TIC-80 (Start
pone en pausa). Un mando por encima del 3 se lee como `false`.

> [!IMPORTANT]
> `key()`, `keyp()`, `mouse()` y `kbd.*` necesitan un dispositivo **v32io**:
> un teclado o ratón USB disfrazado de mando por el adaptador de hardware
> v32io, o un emulador modificado. Sin uno, el cartucho compila y se ejecuta,
> pero no hay ninguna tecla pulsada y el puntero nunca se mueve, así que los
> cartuchos que los necesitan no se pueden jugar. La configuración se describe
> en [native-api](native-api.es.md#teclado-y-ratón).

**Teclado.** `key()`/`keyp()` leen por defecto el puerto de mando 2 (el tercer
puerto, dejando el 0 y el 1 para los jugadores; `--keyboard N`,
`--#keyboard N`, `kbd.port(n)`). Los códigos son los de TIC-80 (`tic.h`): 1-26
A-Z, 27-36 0-9, 37-47 `` - = [ ] \ ; ' ` , . / ``, 48 espacio, 49 tabulador,
50 Intro, 51 retroceso, 52 Supr, 58-61 arriba/abajo/izquierda/derecha, 62 Bloq
Mayús, 63 Ctrl, 64 Shift, 65 Alt, 66 Escape, 67-78 F1-F12, 79-94 el teclado
numérico. Ctrl, Shift y Alt son de cualquiera de los dos lados. Los códigos
sin tecla en un dispositivo v32kbd nunca están pulsados: Insert, Re Pág/Av
Pág, Inicio, Fin (53-57), + y * del teclado numérico (89, 91); las demás
teclas del teclado numérico no se pueden distinguir de las principales (el 1
del teclado numérico, código 80, es también la tecla 1 principal). Los códigos
fuera de 0-94 son `false` (TIC-80 se detiene con un error). El controlador de
`TIC()` lee el dispositivo en cada fotograma, incluidos los fotogramas en que
un cartucho se salta sus propias llamadas a `key()`, ya que el dispositivo
debe leerse en cada fotograma.

**Ratón.** `mouse()` devuelve `x, y, left, middle, right, scrollx,
scrolly`: el puntero en píxeles de TIC-80 (empezando en (120, 68), moviéndose
1 píxel por paso, acotado a 240 x 136), los botones como booleanos y el
desplazamiento siempre 0. Puerto 3 por defecto (`--mouse N`). El modo de ratón
relativo de TIC-80 (escribir en 0x7FC3F) no está admitido.

### Sonido

| Función | Notas |
|---|---|
| `sfx(id [, note [, duration [, channel [, volume [, speed]]]]])` | Reproduce el SFX `id` en el canal de la SPU 4 + `channel` (canales 0-3 de TIC-80). `note` es un número o un **literal de cadena** como `"C#4"` (un literal incorrecto es un error de compilación). `duration` se descuenta en fotogramas después de cada `TIC()`; `volume` 0-15. `sfx(-1, ..., channel)` detiene un canal. `speed` se ignora. |
| `music([track [, frame [, row [, loop [, sustain]]]]])` | Reproduce en el canal 0 de la SPU, empezando en el desplazamiento del frame dentro de la pista más la fila; `loop = false` desactiva el bucle; `music()` o `music(-1)` detienen. `sustain` y los argumentos de tempo/velocidad se ignoran. |
| `play(sound [, channel [, volume [, speed]]])` | **No es una función de TIC-80.** Un extra de v32lua: inicia un sonido de Vircon32 en bruto en un canal (0 por defecto) con un volumen y una velocidad dados, sin pasar por los datos de TIC-80. |

Las funciones de sonido se describen en
[Síntesis de sonido](#síntesis-de-sonido), incluido lo que se renderiza.

### Memoria y partidas guardadas

| Función | Notas |
|---|---|
| `peek(addr)`, `peek1(addr)`, `peek2`, `peek4`, `poke(addr, v)`, `poke1`, `poke2`, `poke4` | Sobre una RAM emulada de 96 KB. `peek`/`poke` aceptan un argumento opcional de ancho en bits como en TIC-80 (de uno a cuatro argumentos, según la llamada). |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | La misma RAM; las escrituras en la RAM de pantalla se dibujan. |
| `pmem(index [, value])` | Las 256 ranuras persistentes de 32 bits de TIC-80, guardadas en la **tarjeta de memoria**. Devuelve el valor de la ranura (al escribir, el valor *anterior* a la escritura, como hace TIC-80) como un número sin signo; los valores se truncan a enteros; un índice fuera de 0-255 da `nil`. Sin tarjeta, las ranuras viven en la RAM durante la sesión. Las versiones anteriores guardaban un byte por ranura en el mismo sitio, así que sus partidas se siguen leyendo. |
| `fget(id, bit)`, `fset(id, bit, value)` | Indicadores de sprite de `<FLAGS>`; `fget` devuelve un **booleano** y `fset` recibe uno. Los dos argumentos de `fget` y los tres de `fset` son obligatorios. |
| `mget(x, y)`, `mset(x, y, v)` | El mapa; `mset` acota `v` a 0-255 e ignora las escrituras fuera de rango. Vistas en vivo de la RAM. |
| `sync([mask [, bank [, tocart]]])` | Copia entre los bancos 0-7 del cartucho y la RAM; consulta [más abajo](#modelo-de-memoria-bancos-y-sync). |

### Sistema

| Función | Notas |
|---|---|
| `time()` | **Milisegundos** desde que empezó el cartucho, como float: `frames * 16.666667`. Sigue contando durante la pausa. |
| `reset()` | Vuelve a empezar el cartucho, como el de TIC-80. Consulta [más abajo](#pausa-reinicio-y-salida). |
| `exit()` | Se detiene después del fotograma actual. Los argumentos se evalúan y se ignoran. |

### Funciones compartidas con la API nativa

Estas funcionan con la capa de TIC-80 exactamente como en
[native-api](native-api.es.md): `ioports.*`, `system.*`, `arena.*` (con
`--gc arena`), `kbd.*` y `mouse.*`, las funciones integradas del lenguaje y
las bibliotecas `string`, `math` y `table`. Los `spr`, `btn`, `print`, `rect`,
`rgba`, `hex`, `music.*`, `sfx.*`, `memcard.*` y `tilemap.*` nativos **no**:
los cinco primeros son funciones propias de TIC-80 o no están declarados, y
los cuatro últimos compilan como búsquedas en tablas que no llevan a nada
(solo `memcard[...]` es un error de compilación).

## Síntesis de sonido

La SPU de Vircon32 solo reproduce sonido muestreado, así que los `<WAVES>`,
`<SFX>`, `<PATTERNS>` y `<TRACKS>` del cartucho se **renderizan en tiempo de
compilación** (`src/tic80_audio.c`) mediante una adaptación del propio motor
de sonido de TIC-80:

* la máquina de envolventes de SFX por tick (60 Hz): envolventes de volumen,
  onda, acorde y tono con sus bucles, la velocidad del SFX, los acordes
  invertidos, el tono 16x;
* el secuenciador de música: tempo, velocidad y filas por pista, note-off, y
  las órdenes `M` (volumen), `C` (acorde), `J` (salto), `S` (slide), `P`
  (ajuste fino del tono), `V` (vibrato) y `D` (retardo);
* la síntesis por registros: una forma de onda de 32 pasos y 4 bits que avanza
  cada `CLOCKRATE*2/32/(2*freq) - 1` ciclos de reloj (incluida la ligera
  desafinación de TIC-80), el canal de ruido LFSR para las formas de onda
  planas, la tabla de frecuencias de notas de TIC-80, volúmenes estéreo y un
  filtro de paso alto que elimina la componente continua.

**Lo que se renderiza lo deciden tus llamadas**, así que un cartucho solo paga
por el sonido que usa:

| Llamada en el código fuente | Se renderiza |
|---|---|
| `music(track, ...)` | La pista, con los cuatro canales mezclados en estéreo, desde el frame 0 hasta que el secuenciador vuelve a un frame/fila que ya tocó (el final, un frame vacío o un salto `J`). Ese punto pasa a ser el **punto de bucle** del sonido, así que la pista hace bucle en el hardware. Un número de pista *calculado* renderiza **todas** las pistas. |
| `sfx(id)`, `sfx(id, "C#4")`, `sfx(id, 49)` | El SFX en su propia nota por defecto y en cada nota literal encontrada en una llamada. |
| `sfx(id, expr)` | Además, un renderizado de referencia por octava (en F#), reproducido a la velocidad de la SPU que da el tono pedido. |
| `sfx(expr, ...)` | **Todos** los SFX que no estén en silencio. |

Un SFX de TIC-80 suena hasta que se agota su duración o se sustituye, así que
cada renderizado hace bucle sobre la parte sostenida del SFX; si el sostenido
está en silencio, el sonido simplemente termina. Las uniones de los bucles se
funden. Los programas sin datos de sonido usan el banco de tonos provisional
(ocho tonos generados).

Frecuencia de muestreo: `--rate 11025|22050|44100` o `--#rate` (22050 por
defecto, `V32LUA_DEFAULT_TIC80_RATE`), compartida con la capa de PICO-8. Un
cartucho con tres pistas de 25-83 s y 29 renderizados de SFX ocupó 16,5 MB a
22050 Hz y más o menos la mitad a 11025.

**Diferencias con TIC-80:**

* un `sfx()` no silencia ese canal de la música, porque la música está
  premezclada;
* una nota calculada está a hasta media octava de su renderizado, así que su
  envolvente va hasta 1,41 veces más rápida o más lenta;
* el argumento de velocidad de `sfx()` y los de tempo/velocidad/sostenido de
  `music()` se ignoran; `music(track, frame, row)` empieza desde la pista
  renderizada, así que se oyen las notas que aún suenan del frame anterior;
* solo se lee el banco 0.

**Sonido que un cartucho genera en tiempo de ejecución.** Un cartucho que
rellena él mismo la RAM de formas de onda y de SFX (`poke`) no tiene datos que
renderizar. Dos scripts auxiliares de la carpeta `tools/` del repositorio de
v32lua cubren los casos habituales:

* `tic80_audio_snapshot.py cart.lua -o cart_audio.lua --call initFunction`
  ejecuta el cartucho sin interfaz llamando a sus funciones de preparación,
  vuelve a leer la RAM de formas de onda y de SFX, y escribe una copia con las
  secciones `<WAVES>` / `<SFX>` correspondientes, que es la que se compila.
* Un cartucho que mezcla su música en Lua en un búfer PCM de la RAM (un
  cartucho lo hace a 7680 Hz) no puede emitirla en flujo: la SPU solo
  reproduce muestras incluidas en el cartucho, y el sintetizador necesita
  varios fotogramas de CPU por cada fotograma de sonido. En su lugar, la
  música se renderiza fuera de línea, un sonido por cada evento de inicio:
  consulta [`--hook-fn`](#--hook-fn-y---skip-fn).

El sonido que un cartucho mezcla él mismo en un búfer de RAM *no* se puede
reproducir de otro modo.

## Modelo de memoria, bancos y sync

`peek`/`poke` y `memcpy`/`memset` trabajan sobre una **RAM emulada de 96 KB**,
creada en el primer uso, que contiene la paleta, los tiles, los sprites y el
mapa del cartucho. El mapa (0x8000), los mandos (0xFF80) y los indicadores de
sprite (0x14404) son **vistas en vivo** de `mget`/`mset`, `btn` y
`fget`/`fset`; el resto es almacenamiento normal. Escribir en la paleta, los
tiles o los registros de sonido no cambia nada de lo que se ve o se oye (los
sprites van integrados), salvo en la [RAM de pantalla](#ram-de-pantalla-y-bdr).

`sync(mask, bank, tocart)` copia entre los bancos 0-7 del cartucho y la RAM.
Bits de la máscara: 1 tiles, 2 sprites, 4 mapa, 32 paleta, 64 indicadores
(0 = todo; 8 sfx y 16 música se ignoran). `tocart` false: del banco a la RAM;
true: de la RAM al banco. Los bancos 1-7 vienen de las secciones
`-- <MAP1>` ... `-- <MAP7>` del cartucho (también TILES, SPRITES, FLAGS,
PALETTE con un dígito de banco; un `.tic` los lleva como fragmentos con
banco > 0); el banco 0 son los datos propios del cartucho, y un banco que el
cartucho no tiene se lee como ceros (la paleta no se toca). **Solo cambia la
RAM**: `spr()` sigue dibujando la hoja construida a partir del banco 0 en
tiempo de compilación, así que los bancos de tiles y sprites son para `peek`,
no para dibujar. Las secciones con banco solo cuestan ROM si el programa llama
a `sync`.

Las cadenas terminan en la primera palabra a cero, así que un byte NUL
(`string.char(0)`) se guarda como la palabra 256: `#s`, `string.sub`, `..` y
`table.concat` lo conservan, `string.byte` lo devuelve como 0 y `print` lo
dibuja como un espacio; no se admite una secuencia de escape `\0` dentro de un
literal.

## RAM de pantalla y BDR

La RAM 0x0000-0x3FBF es la pantalla a 4 bits por píxel (el nibble bajo es el
píxel izquierdo, 120 bytes por fila). `poke`, `memset` y `memcpy` sobre ella
**dibujan inmediatamente**, en tramos de un mismo color, teñidos a partir de la
paleta en RAM de 0x3FC0 (3 bytes por color); `cls(c)` también la rellena (una
vez que el cartucho ha escrito en ella). Las llamadas de dibujo (`spr`,
`rect`, `print` ...) **no** escriben en ella, así que contiene solo lo que puso
el cartucho, y un cambio de paleta no recolorea los píxeles ya dibujados:
vuelve a dibujar el fotograma (los cartuchos que hacen fundidos escribiendo en
la paleta lo hacen).

Si el cartucho define `BDR`, el renderizador de la RAM de pantalla llama a
`BDR(row)` antes de cada fila de pantalla que dibuja (`row = y + 4`), y los
bytes de paleta que escribe se aplican a esa fila y a las siguientes: el truco
del degradado del cielo / barras de ráster, **siempre que la imagen se dibuje
desde la RAM de pantalla**. `spr`, `rect`, `print` y las demás llamadas no van
sincronizadas con las líneas de barrido aquí; usan la paleta tal como está
cuando se llaman, así que BDR no las tiñe.

Un `BDR` en Lua es lento (una llamada por fila, 136 para redibujar entero).
`--bdr-step N` (o `--#bdr-step N`) lo llama solo cada N filas, y la paleta que
fijó se mantiene en las filas intermedias. Por defecto 1 (en cada fila).

## Opciones de compilación para cartuchos de TIC-80

| Opción | Indicación | Efecto |
|---|---|---|
| `--rate N` | `--#rate N` | Frecuencia de muestreo del sonido sintetizado. |
| `--fast-circles` | `--#fast-circles` | Círculos rellenos grandes como un disco escalado. |
| `--allow-float-as-clearcolor` | la misma | `cls(variable)` conserva los bits del float32 (borrado translúcido = desenfoque de movimiento). |
| `--tic80-commit` | ninguna | Encola el dibujo y lo reproduce de una vez; ver abajo. |
| `--bdr-step N` | `--#bdr-step N` | `BDR` cada N filas. |
| `--skip-fn a,b` | `--#skip-fn a, b` | Compila las funciones indicadas con el cuerpo vacío. |
| `--hook-fn FN=HOOK` | `--#hook-fn FN=HOOK` | Ejecuta `HOOK` en lugar de `FN` cuando devuelve true. |
| `--keyboard N`, `--mouse N` | indicaciones | Puertos de mando de v32io. |

### Parpadeo y `--tic80-commit`

La GPU dibuja directamente sobre la imagen que se muestra. Un `TIC()` que
tarda más de un fotograma del hardware (un mapa pesado, muchos sprites)
muestra la pantalla borrada o a medio dibujar entre su inicio y su final, lo
que parece un parpadeo. Con `--tic80-commit`, las llamadas de dibujo (`cls`,
`rect`, `rectb`, `circ`, `circb`, `line`, `tri`, `pix`, `spr`, `map`, `print`)
no dibujan mientras se ejecuta `TIC()`: cada una copia sus argumentos en una
**lista de visualización**. Cuando `TIC()` vuelve, la lista se reproduce de
una vez, en el acto si el resto del fotograma del hardware da para ello (a
juzgar por el coste de la última reproducción más 1/8), y si no, al principio
del fotograma siguiente, así que el fotograma completo anterior se queda en
pantalla hasta que el nuevo está listo. `print()` sigue devolviendo su ancho.

| Aspecto | Detalle |
|---|---|
| Coste | Unas 6 palabras de RAM por llamada encolada (una lista de 16K palabras; una lista llena se reproduce y la cola continúa) más una copia extra de los argumentos de cada llamada. Una reproducción de unas 1.600 llamadas (la pantalla de batalla de un cartucho) tarda unos 145.000 ciclos. |
| Orden | Se conserva: todo lo que podría ver o cambiar lo que lee una llamada encolada reproduce antes la cola: `peek`/`poke`/`memcpy`/`memset` con una dirección por debajo de 0x10000, `mset`, `fset`, `sync` y `cls()` con un color en bruto. |
| Excepción | Una llamada hecha a través de un *valor de función* (`local r = rect; r(...)`) no se encola y dibuja en el acto. |
| No sirve para | Cartuchos que leen la pantalla mientras dibujan (un `peek` de la RAM de pantalla reproduce antes la cola, renunciando a la atomicidad del fotograma). |

Está desactivado por defecto: pruébalo en un cartucho que parpadee. Con
`--gc arena`, un `print()` encolado sigue haciendo referencia a su cadena, así
que liberar una arena *dentro* de `TIC()` libera cadenas antes de que se
dibujen; libera en su lugar la marca del fotograma **anterior** al principio
del siguiente `TIC()`:

```lua
--#gc arena
local frame_mark
function TIC()
  if frame_mark then arena.release(frame_mark) end
  frame_mark = arena.mark()
  cls(0)
  print("t=" .. time(), 4, 4)
end
```

### `--hook-fn` y `--skip-fn`

Ambas reescriben *tu* programa sin editar el archivo fuente: útil cuando el
programa no se escribió para esta consola.

* **`--skip-fn name1,name2`** compila las funciones indicadas con el cuerpo
  vacío. Siguen existiendo y devuelven `nil`. Úsala para trabajo que la
  consola no puede mostrar: un sintetizador por software que escribe PCM en
  una RAM que nada reproduce.
* **`--hook-fn FN=HOOK`** (repetible, separado por comas) pone
  `if HOOK(<FN's parameters>) then return end` al principio del cuerpo de
  `FN`. El gancho es una función normal del programa; ve cada llamada y puede
  gestionarla *en lugar del* código propio de `FN` devolviendo `true`.
  Funciona con cualquier función (también `Obj.method`). El script incluido
  `tools/tic80_pcm_capture.py` lo usa para sustituir un motor de música
  mezclado en Lua por sonido prerrenderizado: por cada evento de inicio (una
  llamada a la función de música con argumentos literales) compila el
  cartucho con un controlador, lo ejecuta sin interfaz, graba cada muestra que
  el mezclador deja en el búfer PCM y escribe `<stem>_pcm_NN.vsnd`, un
  fragmento con `--#sound` / `--#hook-fn` y un `_pcm_main.lua` que incluye el
  cartucho y después los ganchos. En tiempo de ejecución, una llamada a la
  función de música reproduce su sonido en los canales 8-11 de la SPU (sfx
  12-15; los canales 0 y 4-7 siguen siendo de la capa de TIC-80), el mezclador
  se sustituye por un tick que lanza las llamadas posteriores grabadas en la
  misma posición, y una llamada que hace el juego funde la música que sonaba
  durante `--fade` segundos. Límites: las llamadas posteriores se colocan en
  el fotograma de 128 muestras más cercano; un efecto del mezclador que
  reacciona al estado del juego (bajar la música durante una explosión) no se
  reproduce; los sonidos se guardan a `--upsample` veces la frecuencia del
  cartucho (2 por defecto); y el tamaño es de unos 4 bytes por muestra
  guardada (las 12 canciones y 3 ambientes de un cartucho: 56 MB).

Un tercer script auxiliar, `tools/tic80_unload.py`, desempaqueta los cartuchos
que empaquetan su código en la memoria del cartucho y lo ejecutan con
`assert(load(...))()`; compila en su lugar el archivo desempaquetado.

## Pausa, reinicio y salida

* **Pausa.** Start pone en pausa: `TIC()` se detiene, todos los canales de la
  SPU se pausan, se dibuja un fotograma oscurecido con "- PAUSED -", y otro
  Start reanuda. `time()` sigue contando.
* **`reset()`** vuelve a empezar el cartucho. El hardware vuelve a sus valores
  por defecto (textura -1, región 0, sonido -1, canal 0, mando 0, todo el
  sonido detenido, color de multiplicación blanco, mezcla alfa, pantalla
  borrada a negro), y tras el siguiente fotograma el cartucho se reinicia
  desde su primera instrucción con una pila nueva. Las globales, el montón y
  el estado de la capa los vuelve a crear el propio código de arranque del
  cartucho; los valores de `pmem` en la tarjeta de memoria sobreviven (sin
  tarjeta viven en la RAM y empiezan de cero).
* **`exit()`** solicita una parada: el `TIC()` actual se ejecuta hasta el
  final, se muestra el fotograma y el programa se detiene (`HLT`) con ese
  fotograma en pantalla, ya que Vircon32 no tiene ninguna consola a la que
  volver.

## Rendimiento

* **Cada llamada es una rutina del entorno de ejecución** salvo que se indique
  lo contrario (`rect` en línea con argumentos literales). Los casos baratos y
  habituales: círculos hasta radio 31 (un dibujo, 180 ciclos), `map` (unos 30
  ciclos por celda, saltándose el tile 0), triángulos (unos 100 ciclos por
  fila).
* **El presupuesto de la GPU** (9 pantallas por fotograma) se gasta en lo que
  pides, no en lo que se ve: las formas recortadas solo cuestan su parte
  visible, pero un sprite grande ampliado cuesta todo su tamaño escalado.
* **Los contornos de círculos grandes no salen gratis:** `circb` y `rectb`
  dibujan varios cuadriláteros de la GPU, así que un cartucho que dibuja
  muchos contornos grandes en cada fotograma va por debajo de la velocidad
  completa (la hoja de ruta del proyecto original lo recoge).
* **Un `BDR` en Lua** es una llamada por fila; usa `--bdr-step`.
* **El parpadeo** es un problema de duración del fotograma; prueba
  `--tic80-commit`.
* **Sin recolección de basura por defecto.** `print("t=" .. t)` en cada
  fotograma reserva memoria; usa `--gc arena`, o el recolector de
  `--gc marksweep`, que no necesita cambios en el cartucho (consulta el
  [capítulo 13](../13-memory-and-arenas.es.md)).

## No admitido y diferente

| Característica | Estado |
|---|---|
| `clip`, `font`, `elli`, `ellib`, `trib`, `textri`, `vbank`, `pal`, `tstamp`, `fft`, `ffts` | **No declaradas** (error de compilación). Define las tuyas si el cartucho necesita un sustituto. |
| `trace` | Se acepta, no hace nada. |
| Funciones de respuesta `SCN`, `OVR`, `MENU` | No se llaman. |
| Función de respuesta remap de `map()` | Se ignora con un aviso. |
| Forma de lectura `pix(x, y)` | No disponible. |
| Escrituras en los registros de paleta/sprites/sonido | Se guardan en la RAM, sin efecto visible ni audible (salvo la RAM de pantalla). |
| Velocidad de `sfx`, tempo/velocidad/sostenido de `music` | Se ignoran. |
| Bancos distintos del 0 para sonido y dibujo | `sync` los mueve solo en la RAM. |
| Modo de ratón relativo (0x7FC3F) | No. |
| Lenguajes de script distintos de Lua en cartuchos `.tic` | No (solo Lua). |
| Fuente proporcional (`fixed` de `print`) | Siempre de ancho fijo. |
| Scripts que usan `pcall`, `error`, `select`, `next`, corrutinas | No declaradas o ausentes, como en la API nativa. |

La hoja de ruta del README del proyecto original sigue listando `tri`/`trib` y
`elli`/`ellib` como no implementadas. Según el código fuente, **`tri` está
implementada** (una rutina nativa en ensamblador); las otras tres no.

## Escribir código nuevo al estilo de TIC-80 para Vircon32

Un `.lua` simple con metadatos `-- title:` y una función `TIC()` es un
programa de TIC-80 con una hoja de sprites vacía; pon secciones
`-- <TILES>`, `-- <MAP>` y `-- <PALETTE>` al final para los gráficos. La
estructura que conocen los usuarios de TIC-80 (`BOOT`, `TIC`, `pmem`, `btn`)
se mantiene, con temporización a 60 Hz sin esfuerzo.

[`examples/api-tic80/bounce.lua`](../examples/api-tic80/bounce.lua) es un
programa completo:

```lua
-- title:  TIC-80 style bounce
-- author: v32lua docs
-- script: lua
--#api "tic80"
-- Este archivo no tiene secciones de sprites ni de sonido, así que la hoja de
-- sprites está vacía y sfx() usa el banco de tonos provisional.  Compila: v32lua bounce.lua

local x, y = 120, 68
local best = 0

function BOOT()
  best = pmem(0)                       -- guardado en la tarjeta de memoria
end

function TIC()
  if btn(2) then x = x - 1 end         -- izquierda  (0 arriba, 1 abajo, 2 izquierda, 3 derecha)
  if btn(3) then x = x + 1 end
  if btn(0) then y = y - 1 end
  if btn(1) then y = y + 1 end
  if btnp(4, 30, 6) then sfx(0) end    -- A, con repetición automática

  local t = time() // 1000             -- time() va en milisegundos
  if t > best then best = t pmem(0, best) end

  cls(0)
  rect(0, 128, 240, 8, 5)
  rectb(1, 1, 238, 134, 12)
  circ(x, y, 6, 9)
  circb(x, y, 8, 10)
  line(x, y, 120, 68, 2)
  print("t=" .. t .. " best=" .. best, 4, 4, 15)
end
```

Compílalo y fíjate en que el XML lista diecisiete texturas de hoja de sprites,
una textura de formas y ocho sonidos provisionales:

```sh
v32lua -o obj/bounce.asm bounce.lua
```

[`examples/api-tic80/sprite.lua`](../examples/api-tic80/sprite.lua) añade las
secciones del cartucho: un tile de 8 x 8 definido como 64 dígitos
hexadecimales, un mapa de una fila y la paleta por defecto, dibujados con `spr`
(con un color clave, escalado y volteado) y `map`. Compílalo desde el mismo
directorio.

**Una lista de comprobación para portar** un cartucho existente:

1. Compílalo. Una función no declarada (`clip`, `font`, `elli`, ...) detiene la
   compilación: añade un sustituto o quita la llamada.
2. Revisa la entrada. Todo lo que necesite teclado o ratón necesita v32io;
   asigna el resto solo a Arriba/Abajo/Izquierda/Derecha/A/B/X/Y.
3. Si el cartucho escribe su propio sonido en la RAM, usa
   `tic80_audio_snapshot.py` (en la preparación) o `tic80_pcm_capture.py` (un
   motor mezclado en Lua); consulta [más arriba](#síntesis-de-sonido).
4. Si la pantalla parpadea, prueba `--tic80-commit`. Si una pantalla de título
   va lenta, cuenta los círculos y los contornos grandes.
5. Si usa `BDR`, comprueba si la imagen se dibuja desde la RAM de pantalla; si
   no, BDR no la teñirá.
6. Elige `--rate` según el tamaño que te puedas permitir.

---

← [B. API de PICO-8](pico8-api.es.md) · [Índice](../README.es.md)

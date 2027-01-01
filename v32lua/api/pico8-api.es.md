[English](pico8-api.md) | **Español** | [Français](pico8-api.fr.md)

# Referencia de la capa de PICO-8 y guía para portar

v32lua puede compilar programas de **PICO-8** para Vircon32. No es un
emulador: el compilador convierte el Lua del cartucho en ensamblador de
Vircon32 como cualquier otro programa, y una capa de funciones con la forma de
las de PICO-8 (escrita en parte en ensamblador y en parte en Lua que se añade
al final de tu programa) traslada el modelo de dibujo, entrada, sonido y
memoria de PICO-8 a la GPU, la SPU y los mandos de Vircon32. Esta página
explica qué es esa capa, cómo entra un cartucho, qué hace en este hardware
cada función admitida, cuánto cuesta y qué falta, y termina con cómo escribir
programas *nuevos* al estilo de PICO-8 para la consola.

Describe v32lua `20270101-release`, comprobado contra el código fuente del
compilador (`src/intrinsics/pico8*.c`, `src/pico8_*.c`, `src/runtime/pico8.s`,
`src/generator.c`) y el
[doc/PICO8.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md) del proyecto original.
La API nativa está en [native-api.md](native-api.es.md); el hardware, en la
[referencia](../../asmref.es.md).

## Contenido

- [Qué es la capa](#qué-es-la-capa)
- [Cómo entra un cartucho](#cómo-entra-un-cartucho)
- [Pantalla, paleta y paneles laterales](#pantalla-paleta-y-paneles-laterales)
- [El bucle principal](#el-bucle-principal)
- [Referencia de funciones](#referencia-de-funciones)
  - [Dibujo](#dibujo)
  - [Texto](#texto)
  - [Entrada](#entrada)
  - [Tablas, cadenas y valores](#tablas-cadenas-y-valores)
  - [Matemáticas y operaciones de bits](#matemáticas-y-operaciones-de-bits)
  - [Sonido](#sonido)
  - [Memoria y partidas guardadas](#memoria-y-partidas-guardadas)
  - [Sistema](#sistema)
- [Mapa de memoria](#mapa-de-memoria)
- [Síntesis de sonido](#síntesis-de-sonido)
- [Pausa](#pausa)
- [Extensiones de sintaxis](#extensiones-de-sintaxis)
- [Rendimiento](#rendimiento)
- [No admitido y diferente](#no-admitido-y-diferente)
- [Escribir código nuevo al estilo de PICO-8 para Vircon32](#escribir-código-nuevo-al-estilo-de-pico-8-para-vircon32)

## Qué es la capa

```mermaid
flowchart LR
  A["game.p8 o game.lua"] --> B["v32lua"]
  B --> C["game.asm: tu código,<br/>el entorno de ejecución de la capa,<br/>el preludio en Lua"]
  B --> D["game_pico8.vtex<br/>hoja de sprites + muestras de color"]
  B --> E["shapes.vtex<br/>círculos predibujados"]
  B --> F["archivos .vsnd de SFX<br/>sintetizados al compilar"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

Tres cosas que conviene tener presentes:

* **Los recursos se generan en tiempo de compilación.** La hoja de sprites se
  convierte en una textura, los círculos se prerrenderizan en una textura y
  los 64 SFX del cartucho se sintetizan como sonido muestreado, porque la GPU
  y la SPU de Vircon32 solo dibujan y reproducen lo que hay en el cartucho.
  Cualquier cosa que un cartucho de PICO-8 haga en tiempo de ejecución que
  *cambie* esos recursos (escribir en la hoja de sprites, reasignar la paleta,
  modificar la memoria de sonido) no tiene ningún efecto visible ni audible.
* **Las llamadas de formas y de texto son dibujos de la GPU.** No hay ningún
  búfer de fotograma que modificar: `pset`, `rectfill`, `circfill`, `print` y
  `spr` se convierten todas en órdenes de la GPU. Leer de vuelta la pantalla
  (`pget`, `sget` de lo que dibujaste) es imposible porque la GPU no permite
  leer lo dibujado.
* **Algunas funciones integradas son intrínsecas y otras son Lua.** Las más
  usadas (`spr`, `map`, `add`, `rnd`, ...) se compilan en línea o a rutinas
  en ensamblador; otras (`split`, `tostr`, `menuitem`, `oval`, ...) son un
  pequeño *preludio* en Lua que se añade al final de tu código fuente *solo si
  tu programa las menciona y no las define él mismo*, así que un cartucho que
  nunca llama a `split` no paga nada.

Una función que definas tú sustituye a la integrada de ese nombre, como en
cualquier Lua.

## Cómo entra un cartucho

| Entrada | Qué ocurre |
|---|---|
| `v32lua game.p8` | Se compila la sección `__lua__` (todas las demás líneas se dejan en blanco, para que los números de línea de los errores coincidan con el `.p8`). `__gfx__` se convierte en la hoja de sprites, `__gff__` en los indicadores, `__map__` en el mapa, `__sfx__` y `__music__` en el sonido. La API se detecta por la extensión. |
| `v32lua game.lua` que contiene `--#p8 "game.p8"` | El código del `.lua`, los recursos del cartucho. Para cartuchos exportados sin el código. Pon la indicación al principio, como `--#api`. |
| `v32lua game.lua` que contiene `--#api "pico8"` (o que define `_draw` / `_update` / `_update60` al principio de una línea) | Sin recursos: hoja de sprites en blanco, mapa vacío, sin indicadores, un banco de tonos provisional para el sonido. |

Solo se lee el formato `.p8` de texto plano. Ni el código fuente ni la
documentación mencionan soporte para cartuchos `.p8.png` ni para el formato de
código comprimido que puede guardar PICO-8, así que exporta antes a texto
plano desde PICO-8. Las filas 32-63 del mapa se toman de la mitad inferior de
`__gfx__`, como en la memoria compartida de PICO-8; no pasa nada si faltan las
filas finales todas a cero que PICO-8 omite.

No hace falta editar nada: las opciones de la línea de órdenes tienen
prioridad sobre las indicaciones.

```sh
v32lua celeste.p8 --title "celeste" --rate 11025
```

El título es, por este orden: `--title`, `--#title`, la primera línea de
comentario del cartucho (lo que PICO-8 muestra como su nombre), el nombre del
archivo; siempre con el prefijo `[PICO8] `. Archivos de salida, junto al
`.asm`: `<out>_pico8.vtex` (la hoja de sprites de 128 x 128 más una fila de 16
muestras de color sólido que usan las primitivas de formas, registrada como
textura 0, así que un cartucho de PICO-8 no puede declarar su propia
`--#texture`), una textura de formas para los círculos (solo en los cartuchos
que dibujan círculos), `<out>_sfxNN.vsnd` por cada SFX sintetizado (u ocho
`pico8_toneN.vsnd` provisionales si no hay datos de sonido), y una textura de
paneles cuando se usa arte propio. Todos se listan en el XML generado;
consulta el [capítulo 4](../04-build-pipeline.es.md).

## Pantalla, paleta y paneles laterales

La pantalla de 128 x 128 de PICO-8 se dibuja a **2,75x** (352 x 352) y
centrada en la pantalla de 640 x 360 de Vircon32, con desplazamiento (144, 4).
Eso deja una franja de 144 píxeles a cada lado y 4 píxeles arriba y abajo.

```text
 0                144                  496               640
 +-----------------+--------------------+-----------------+
 |  left panel     |   PICO-8 screen    |   right panel   |
 |  144 x 360      |   352 x 352        |   144 x 360     |
 |                 |   at (144, 4)      |                 |
 +-----------------+--------------------+-----------------+
```

Por qué máscaras y paneles: la GPU de Vircon32 **no tiene rectángulo de
recorte**, pero PICO-8 recorta todo a su pantalla, así que después de cada
`_draw()` la capa vuelve a dibujar todo lo que queda fuera del lienzo. En
lugar de franjas negras, lo predeterminado son dos paneles de pixel art
original (un campo de estrellas y una nave a la izquierda, una puesta de sol
sobre una cuadrícula a la derecha, una leyenda de controles y el título del
cartucho), generados en tiempo de compilación en filas libres de la textura de
sprites sin coste adicional.

| Opción | Efecto |
|---|---|
| (por defecto) | Paneles integrados. |
| `--no-bezel` o `--#bezel off` | Márgenes negros lisos. |
| `--bezel art.png` o `--#bezel "art.png"` | Tu propio arte para los dos paneles. |

El arte propio es **un único PNG con los dos paneles uno al lado del otro**
(mitad izquierda = panel izquierdo), así que la imagen tiene proporciones 4:5
(ancho : alto). Una imagen de 288 x 360 se dibuja píxel a píxel; las imágenes
más pequeñas se amplían por 360 / alto sin suavizado (96 x 120 a 3x es lo que
usan los paneles integrados; mejor factores enteros); el máximo es 816 x 1020
y el ancho debe ser par. Se admiten cualesquiera colores y RGBA (los píxeles
transparentes se ven negros); el PNG debe ser de 8 bits y **no entrelazado**
(GIMP: desmarca "Interlacing (Adam7)"); también vale un `.vtex` de
`png2vircon`. Una ruta relativa se busca en el directorio actual y después
junto al código fuente. El arte es una textura propia, así que no quita sitio
a la hoja de sprites; el título del cartucho no se dibuja sobre el arte propio
(ponlo en la imagen). Se puede fijar un valor por defecto para todo el
proyecto en `inc/config.h` (`V32LUA_DEFAULT_PICO8_BEZEL_FILE`).

**Paleta.** Los 16 colores estándar de PICO-8, integrados en la hoja de
sprites y en la fila de muestras de color. Los argumentos de color son índices
`0`-`15` (tomados módulo 16); el índice 0 es transparente en los **sprites**,
como en el estado por defecto de PICO-8, y nunca en las muestras de color
usadas para las formas.

| 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| negro `#000000` | azul oscuro `#1D2B53` | morado oscuro `#7E2553` | verde oscuro `#008751` | marrón `#AB5236` | gris oscuro `#5F574F` | gris claro `#C2C3C7` | blanco `#FFF1E8` |

| 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|
| rojo `#FF004D` | naranja `#FFA300` | amarillo `#FFEC27` | verde `#00E436` | azul `#29ADFF` | lavanda `#83769C` | rosa `#FF77A8` | melocotón claro `#FFCCAA` |

Como los colores van integrados, **`pal()` y `palt()` no hacen nada** (compilan,
con un aviso) y la paleta extra «secreta» no existe. Los cartuchos que
parpadean cambiando la paleta no parpadearán.

## El bucle principal

`_init()` una vez; después, en cada tick, `_update()`, luego `_draw()` y luego
la presentación.

```mermaid
flowchart TD
  S["encendido"] --> T["código de nivel superior (mapa e indicadores ya cargados)"]
  T --> I["_init() si está definida"]
  I --> L["empieza el tick: comprobar pausa, contador de tiempo, música"]
  L --> U["_update60() si está definida, si no _update()"]
  U --> Q{"¿cabe _draw en<br/>el resto de este fotograma?"}
  Q -- sí --> D["_draw()"]
  Q -- no --> W["WAIT: empezar _draw en un fotograma nuevo"]
  W --> D
  D --> P["presentar: enmascarar lo dibujado fuera del lienzo"]
  P --> K["ritmo: WAIT hasta que pasen los fotogramas del tick"]
  K --> L
```

* `_update()` se ejecuta **30 veces por segundo** (dos fotogramas de Vircon32
  por tick); `_update60()`, **60**. Si existen las dos, gana `_update60`, como
  en PICO-8.
* El ritmo de los ticks lo marca el contador de fotogramas del hardware en
  lugar de un número fijo de `WAIT`, así que un tick que se alarga solo cuesta
  de más cuando supera sus fotogramas.
* **`_draw()` nunca cruza el límite de un fotograma.** La GPU dibuja
  directamente sobre la imagen que se muestra, así que un fotograma que
  terminara a mitad del dibujo mostraría una pantalla a medio dibujar (un
  fondo sin sprites). Antes de cada `_draw()`, el bucle suma el coste del
  dibujo anterior (más 1/8) a los ciclos ya usados en este fotograma; si eso
  pasara de 250.000 ciclos, primero espera al siguiente fotograma. Así, un
  cartucho demasiado pesado para sus fotogramas baja limpiamente a 20 o 15
  fps, como hace PICO-8, en lugar de parpadear.
* Un cartucho puede no definir ninguna de las tres: funciona con código de
  nivel superior o con un `_init()` que ejecute su propio bucle
  `while true do ... flip() end`, y cuando ese código termina, el bucle de
  fotogramas se limita a mantener la música sonando. El código de nivel
  superior se ejecuta antes de `_init()`.
* Tiempo: `time()` / `t()` cuentan fotogramas de PICO-8, así que se detienen
  mientras el juego está en pausa.

## Referencia de funciones

Las «Notas» indican qué difiere de PICO-8 o cuánto cuesta la llamada en
Vircon32. Los parámetros entre corchetes son opcionales. `p` es un jugador de
0 a 3.

### Dibujo

| Función | Notas |
|---|---|
| `cls([c])` | Borra con el color de paleta `c` (0 por defecto); también devuelve el cursor de texto a (0,0). |
| `spr(n, x, y [, w, h [, flip_x, flip_y]])` | Dibuja el sprite `n` (una celda de 8 x 8 de la hoja) a 2,75x; `w`, `h` en celdas; voltea según la veracidad de Lua. No se admiten `w`/`h` fraccionarios. **Camino rápido** para un sprite de 8 x 8 (`w`/`h` omitidos): unos 75 ciclos en lugar de 128. |
| `sspr(sx, sy, sw, sh, dx, dy [, dw, dh [, flip_x, flip_y]])` | Copia estirada desde la hoja. |
| `map([celx, cely, sx, sy, celw, celh, layer])` | Todos los argumentos son opcionales (por defecto 0, 0, 0, 0, 128, 32). El tile 0 no se dibuja; las celdas fuera del mapa están vacías; `layer` dibuja los tiles cuyos indicadores comparten un bit con él. Dibuja las celdas por sí misma (sin un `spr` por celda), solo visita las celdas que pueden llegar a la pantalla, salta palabras de cuatro celdas vacías, unos 12 ciclos por celda (19 con un filtro de capa). |
| `mget(x, y)`, `mset(x, y, v)` | Mapa de 128 x 64; las lecturas fuera de rango dan 0, las escrituras se ignoran. En vivo: `map` y `peek` ven lo escrito con `mset`. |
| `fget(n [, f])`, `fset(n, [f,] v)` | Indicadores de sprite de `__gff__`, modificables en tiempo de ejecución. |
| `pset(x, y [, c])` | Un píxel, como un dibujo de la GPU de una muestra de color. |
| `line(x0, y0 [, x1, y1 [, c]])` | Una línea de longitud cero es un píxel. `line(x1, y1 [, c])` continúa desde el final de la línea anterior (el inicio es (0,0) hasta que se haya dibujado una); `line()` hace que el siguiente `line(x1, y1)` solo fije ese punto. |
| `rect`, `rectfill(x0, y0, x1, y1 [, c])` | Esquinas en cualquier orden. |
| `circ`, `circfill(x, y, r [, c])` | Los píxeles propios de PICO-8 (su círculo de punto medio, tal como lo reimplementó zepto8, verificado píxel a píxel). Ver abajo. |
| `oval`, `ovalfill(x0, y0, x1, y1 [, c])` | La elipse inscrita en el rectángulo, dibujada como un tramo por fila. |
| `color([c])` | Fija el color del lápiz. |
| `camera([x, y])` | Desplazamiento del dibujo. |
| `pal`, `palt`, `clip`, `fillp` | **No hacen nada**, con un aviso cada una: los colores de los sprites van integrados, el dibujo no se recorta, los patrones de relleno se dibujan sólidos. |

Un color omitido usa el lápiz; un color *indicado* pasa a ser el del lápiz (la
regla de PICO-8). Todo se dibuja en unidades de 128 x 128; la capa escala.

**Los círculos son un solo dibujo cada uno, hasta radio 31.** Cada radio hasta
31 se prerrenderiza en tiempo de compilación en una pequeña textura (256 x 407,
solo en los cartuchos que dibujan círculos), de modo que un círculo es un
único dibujo de la GPU teñido de su color: entre 4 y 33 veces menos CPU que
dibujarlo punto a punto. Los círculos más grandes se dibujan con el algoritmo,
un rectángulo por tramo. Con `--fast-circles` (o `--#fast-circles`), un
círculo relleno de radio mayor que 31 es el disco de radio 31 ampliado (un
dibujo; difieren alrededor del 1,5 % de los píxeles del borde); los contornos
nunca se aproximan. Los círculos totalmente fuera del lienzo no se dibujan y
los que cruzan un borde se recortan, porque la GPU carga cada dibujo con su
tamaño completo en el presupuesto por fotograma (9 pantallas), caiga o no en
pantalla, y se salta sin avisar todos los dibujos una vez agotado el
presupuesto. La transición de círculos de un juego, con 270 discos
superpuestos, costaba 21 pantallas sin recortar y 7,8 recortada.

### Texto

| Función | Notas |
|---|---|
| `print(s, x, y [, c])`, `print(s [, c])` | Dibuja con la fuente de la BIOS teñida del color de paleta `c` (las letras son las de la fuente de la BIOS, no la fuente de 3 x 5 de PICO-8). Sin coordenadas, el texto va en el cursor y el segundo argumento es el color. Ambas formas dejan el cursor en la x del print, 6 px por debajo de su última línea, y devuelven la x donde terminó el texto, medida en celdas de PICO-8 (4 por carácter, 8 por glifo ancho). Los caracteres de glifos 128-153 de PICO-8 (glifos de botones, flechas, corazón, estrella...) se dibujan como iconos de 7 x 5, de dos caracteres de ancho. `\n` empieza una línea nueva. PICO-8 desplaza la pantalla cuando un print en el cursor pasa del borde inferior; aquí el cursor se queda en la última fila de texto (y = 122). |
| `?expr, ...` | Forma abreviada de `print`. Consulta la [sintaxis](#extensiones-de-sintaxis). |
| `cursor([x, y [, c]])` | Fija el cursor (omitido: 0, 0) y, con `c`, el lápiz; devuelve la x, la y y el color anteriores. También visible en las direcciones 0x5F26/0x5F27. |
| `chr(n)`, `ord(s [, i])`, `tostr(v [, hex])`, `tonum(s)` | Como en PICO-8. |
| `sub(s, i [, j])` | El nombre de PICO-8 para `string.sub`. |
| `printh(s)` | Una función vacía: una función real que no hace nada. |

No se admiten fuentes personalizadas (escritas en 0x5600).

### Entrada

| Función | Notas |
|---|---|
| `btn([i [, p]])` | Mantenido. `i`: 0 izquierda, 1 derecha, 2 arriba, 3 abajo, 4 **O** (**A** de Vircon32), 5 **X** (**B** de Vircon32). Sin `i`, un **campo de bits** con los botones 0-5. `p` selecciona el mando 0-3. |
| `btnp([i [, p]])` | Verdadero en el primer fotograma de una pulsación, y después a partir del fotograma 15 cada 4 fotogramas, contados en fotogramas de PICO-8 (así que los cartuchos a 30 fps repiten según sus propios ticks). |
| `stat(32)`, `stat(33)`, `stat(34)`, `mouse()` | El ratón del devkit: necesita un dispositivo **v32io** (consulta [native-api](native-api.es.md#teclado-y-ratón)). |
| `stat(30)`, `stat(31)` | El teclado del devkit: necesita un teclado v32io. |

Start pone en pausa; los botones X, Y, L y R de Vircon32 no se usan. Como
PICO-8 tiene dos botones de acción y Vircon32 un rombo de cuatro, la
correspondencia pone O en **A** y X en **B**.

> [!IMPORTANT]
> Las llamadas de ratón y teclado (`stat(30..34)`, `mouse()`) leen un
> dispositivo v32io (un teclado o ratón USB disfrazado de mando, o un emulador
> modificado). Sin uno, el cartucho compila y se ejecuta, pero el puntero se
> queda en (64, 64) y no se teclea nada; un cartucho que necesite el ratón no
> se puede jugar. Los códigos de tecla del teclado también activan bits del
> mando: ponlo en un puerto que el cartucho no lea con `btn()`, porque un
> código con el bit de Start pone el cartucho en pausa.

### Tablas, cadenas y valores

| Función | Notas |
|---|---|
| `add(t, v [, i])` | Añade al final, o inserta antes de `i` desplazando hacia arriba. Devuelve `v`. Sobre `nil` no hace nada. |
| `del(t, v)` | Elimina el primer elemento `== v` (las cadenas se comparan por contenido). |
| `deli(t [, i])` | Elimina por índice (el último por defecto). |
| `count(t)` | Longitud. **`count(t, v)` no está admitido.** |
| `foreach(t, f)`, `all(t)` | Eliminar el elemento actual mientras se itera es seguro, como en PICO-8. `for v in all(t)` se compila en línea (unos 25 ciclos por elemento en lugar de 70, sin reservar memoria). Usar `all(t)` en cualquier otro sitio (`local it = all(t)`, pasarlo como argumento) devuelve la clausura iteradora de PICO-8, que ocupa un bloque del montón por llamada que **nunca se libera**: mantenlo fuera del código que se ejecuta en cada fotograma. |
| `split(s [, sep [, convert]])` | Una sola pasada nativa cuando el separador es de un carácter (una cadena de 2 KB solía costar unos 7M ciclos). |
| `unpack(t [, i [, j]])` | Expansión completa de valores múltiples en las posiciones de último argumento, `return`, constructor y asignación (hasta 32 valores). |
| `assert(v [, msg])` | Un assert fallido muestra "assertion failed" y el mensaje, y luego se detiene. |
| `menuitem(i [, label, fn])` | Añade una entrada al menú de pausa (consulta [Pausa](#pausa)). |
| `_ENV[name]` | Lee o escribe la global llamada `name` (solo existen las globales que el programa usa por su nombre), además de las funciones de dibujo integradas `rect rectfill line pset circ circfill spr sspr map print pal palt clip fillp camera color cls`, para los cartuchos que las llaman por su nombre. |
| `type`, `tostring`, `tonumber`, `pairs`, `ipairs`, `setmetatable`..., `string.*`, `math.*`, `table.*` | Las funciones integradas nativas del lenguaje siguen funcionando (consulta [native-api](native-api.es.md#funciones-integradas-del-lenguaje-y-biblioteca-estándar)), con las mismas desviaciones (`find`/`gsub` literales, sin `pcall`). |

`add`, `del`, `count` y `foreach` sobre `nil` no hacen nada (`count` da 0),
como en PICO-8. Se aceptan cadenas numéricas dondequiera que una función
integrada quiera un número.

### Matemáticas y operaciones de bits

| Función | Notas |
|---|---|
| `flr`, `ceil`, `abs`, `sqrt` | El `sqrt` de un negativo es 0. Los argumentos que faltan en `min`/`max` cuentan como 0: `max(x)` es `max(x, 0)`. |
| `min`, `max`, `mid(a, b, c)`, `sgn` | |
| `sin`, `cos`, `tan` | Toman **vueltas** (0-1 es una circunferencia completa). `sin` está invertido, como en PICO-8. |
| `atan2(dx, dy)` | Vueltas en [0, 1), en espacio de pantalla (y hacia abajo): `atan2(cos(a), sin(a)) == a`; `atan2(0, 0)` es 0,25. |
| `rnd([x])`, `srand(s)` | El generador se siembra a partir del reloj al arrancar. |
| `band bor bxor bnot shl shr lshr rotl rotr` | Coma fija 16.16 como los operadores; funciones reales, así que se pueden usar como valores. |

Los números de PICO-8 son de coma fija 16.16; aquí son **float32** con el
redondeo de literales de PICO-8 (consulta la [sintaxis](#extensiones-de-sintaxis)).
Las consecuencias: float32 tiene 24 bits significativos donde PICO-8 tiene 32,
así que una parte entera grande deja menos bits fraccionarios; y, por lo que
muestran la documentación y el código fuente, la aritmética es aritmética de
float normal, así que el desbordamiento circular de la coma fija en +-32768 no
se reproduce para `+`, `-`, `*`. Los operadores de bits sí trabajan sobre la
representación 16.16.

### Sonido

| Función | Notas |
|---|---|
| `sfx(n [, channel])` | Reproduce el SFX `n` en el canal de la SPU 4 + `channel` (uno libre de 4-7 si se omite). Un SFX en bucle se repite hasta que se detiene. `sfx(-1 [, channel])` detiene; `sfx(-2, channel)` deja que un bucle termine. Los argumentos de desplazamiento y longitud se aceptan con un aviso y se ignoran. |
| `music(n)` | Empieza el patrón `n`, secuenciado en tiempo de ejecución a partir de los SFX en los canales 0-3 de la SPU. Funciona con un `n` calculado. Los argumentos de fundido y de máscara de canales se ignoran. |

### Memoria y partidas guardadas

| Función | Notas |
|---|---|
| `peek(a [, n])`, `peek2`, `peek4`, `poke(a, v [, ...])`, `poke2`, `poke4`, `@a`, `%a`, `$a` | Sobre una RAM emulada de 64 KB con la disposición de PICO-8 ([mapa](#mapa-de-memoria)). `peek(a, n)` devuelve hasta 8 valores; `poke` acepta varios. `peek2`/`poke2` son de 16 bits con signo, `peek4`/`poke4` los bits 16.16 en bruto. |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | La misma RAM. Las escrituras en la zona de la pantalla **se dibujan**. |
| `reload([dest, src, len])` | Copia de los datos del cartucho *tal como se compilaron* (antes de cualquier `poke`/`mset`/`fset`); sin argumentos restaura 0x0000-0x42FF. Cargar desde otro archivo de cartucho no hace nada, con un aviso. |
| `cstore(...)` | No hace nada, con un aviso. |
| `sget(x, y)`, `sset(x, y [, c])` | La hoja en memoria; `spr`/`map` **no** ven lo escrito con `sset`, porque dibujan la hoja tal como se compiló. |
| `cartdata(id)`, `dget(n)`, `dset(n, v)` | 64 números persistentes en 0x5E00, guardados en la tarjeta de memoria. `cartdata` reclama la tarjeta para `id` (se guarda un hash con los datos, para que la partida de otro cartucho no se confunda con la tuya); si la tarjeta ya contiene los datos de ese id, se cargan y `cartdata` devuelve true. Sin tarjeta, `dget`/`dset` funcionan solo durante la sesión. |

La memoria se crea la primera vez que se usa cualquiera de estas funciones,
así que los cartuchos que nunca la usan no pagan nada.

### Sistema

| Función | Notas |
|---|---|
| `flip()` | Muestra el fotograma dibujado hasta el momento y espera un fotograma de PICO-8 (1/30 s, o 1/60 con `_update60`), manteniendo la música a tiempo: para cartuchos con su propio bucle. También lee los dispositivos v32io si se usan. |
| `run()` | Reinicia el cartucho: valores por defecto del hardware (textura -1, región 0, sonido -1, canal 0, mando 0), todo el sonido detenido, color de multiplicación blanco, mezcla alfa, pantalla negra, y después la primera instrucción en el siguiente fotograma con una pila nueva. Los valores de `cartdata` sobreviven; la cadena de parámetros no se pasa. |
| `time()`, `t()` | Segundos desde el inicio, contados en fotogramas de PICO-8; se detiene mientras está en pausa. |
| `stat(n)` | Ver abajo. |

`stat(n)` es una función real (se puede usar como valor):

| `n` | Valor |
|---|---|
| 0 | Memoria de Lua en KB (montón en uso). |
| 1 | CPU usada en este tick como fracción de su presupuesto (por encima de 1 = se pasa). No se cuenta el tiempo de espera de un fotograma, en una pausa ni dentro de `flip()`. |
| 5 | Id de versión, 43. |
| 7, 8 | Tasa de fotogramas (30 o 60). 9: 60. |
| 16-19, 46-49 | Índice del SFX que suena en el canal 0-3, -1 si no hay ninguno. |
| 24, 54 | Patrón de música, -1 si no hay ninguno. 57: true mientras suena la música. |
| 80-85, 90-95 | Año, mes, día, hora, minuto, segundo del reloj de la consola (la hora local y la UTC son la misma). |
| 30, 31 | Cola de texto del teclado del devkit (necesita v32kbd): `stat(30)` es true mientras espera un carácter (sin consumirlo), `stat(31)` lo toma. |
| 32-34 | x, y (0-127) y botones (1 izquierdo + 2 derecho + 4 central) del ratón del devkit; necesita v32mouse. |
| 4, 6 | `""`. 110: `false`. 100, 101: `nil`. |
| todo lo demás | 0. No se registran: la nota de un canal (20-23, 50-53) es -1, los contadores de patrón y de tick (25, 26, 55, 56) son 0, `stat(2)` y `stat(28)` no están implementados. |

El ratón se activa con un `stat(32)`-`stat(34)` literal (o un
`poke(0x5f2d, ...)`) en el código fuente; el teclado, con un `stat(30)` /
`stat(31)` literal. `stat(i)` con un `i` calculado solo los lee si el
cartucho tiene uno de esos.

## Mapa de memoria

`peek`/`poke` direccionan una RAM de 64 KB dispuesta como la de PICO-8, que da
la vuelta a los 16 bits (`0x8000` y el `-32768` en coma fija son la misma
dirección).

| Dirección | Contenido |
|---|---|
| 0x0000-0x0FFF | Sprites 0-127 |
| 0x1000-0x2FFF | El mapa (filas 32-63 en 0x1000, compartidas con los sprites 128-255; filas 0-31 en 0x2000). **En vivo**: `poke` cambia lo que ven `mget`/`map`, y `mset` lo que lee `peek` |
| 0x3000-0x30FF | Indicadores de sprite, **en vivo** (`fget`/`fset`) |
| 0x3100-0x42FF | Música y SFX en el formato de PICO-8 |
| 0x4300-0x5DFF | Uso general (y la zona de la fuente personalizada) |
| 0x5E00-0x5EFF | Almacenamiento de `cartdata` (`dget`/`dset` son aquí `peek4`/`poke4`) |
| 0x5F00-0x5F3F | Estado de dibujo con los valores por defecto de PICO-8; el lápiz (0x5F25) y la cámara (0x5F28-0x5F2B) están **en vivo** |
| 0x5F4C-0x5F4F | Botones de los jugadores 0-3, **en vivo**, solo lectura |
| 0x6000-0x7FFF | La pantalla: las escrituras (`poke`, `memset`, `memcpy`) **se dibujan**; `cls` también la rellena. Un `memset` de filas enteras con un byte cuyos dos píxeles coinciden (el modismo `memset(0x6000, 0, 0x2000)`) son como mucho 3 dibujos |
| 0x8000-0xFFFF | Memoria superior |

Límites: los sprites y el sonido se generan en tiempo de compilación, así que
escribir en la hoja de sprites, en los registros de paleta o en los datos de
sonido no cambia nada de lo que se ve o se oye; y leer la pantalla devuelve lo
que se *escribió* en la memoria de pantalla, no lo que dibujaron
`spr`/`rect`/`print`. Como el primer uso de cualquier función de memoria hace
que el compilador coloque la hoja de sprites y los datos de sonido en la ROM
con la disposición de PICO-8 (lo que leen `peek` y `reload`), los cartuchos que
no usan la memoria son más pequeños.

## Síntesis de sonido

Con `__sfx__` / `__music__` disponibles (un `.p8`, o `--#p8`), el compilador
sintetiza los 64 SFX en `<output>_sfxNN.vsnd` y el entorno de ejecución los
reproduce. El sintetizador sigue el modelo documentado de PICO-8: 8 formas de
onda (formas modeladas a partir de zepto8), 8 efectos (slide, vibrato, drop,
fundido de entrada/salida, arpegio rápido y lento) e instrumentos
personalizados. Es una **aproximación**: se ignoran los interruptores de
filtro del editor de SFX (noiz, buzz, detune, reverb, dampen), un slide no se
mantiene de un patrón a otro, y no se ha comparado a fondo con PICO-8.

La música **no se prerrenderiza**: `music(n)` se secuencia en tiempo de
ejecución, patrón a patrón, en los canales 0-3 de la SPU (uno por cada canal
de música de PICO-8), siguiendo los indicadores de inicio de bucle, fin de
bucle y parada, así que la música no cuesta más datos de sonido que sus SFX.
Cada patrón dura un número entero de fotogramas (el tick es de 1/120 s, un
0,4 % más lento que el de PICO-8) y la SPU mezcla el sonido de un fotograma al
final del fotograma, así que el patrón siguiente empieza exactamente donde
terminó el anterior. Una actualización del juego que se pase del fotograma en
que termina un patrón empieza el siguiente con retraso, en la posición a la
que habría llegado.

Frecuencia de muestreo: `--rate N` o `--#rate N` (la misma opción se aplica a
los cartuchos de TIC-80). Por defecto 22050 (`V32LUA_DEFAULT_PICO8_RATE` en
`inc/config.h`).

| `--rate` | Datos de sonido de un cartucho grande (Celeste) | Notas |
|---|---|---|
| `22050` | 18 MB | La frecuencia propia de PICO-8; la predeterminada |
| `11025` | 9 MB | Lo-fi: la SPU reproduce las muestras sin interpolación, así que un sonido a un cuarto de velocidad tiene imágenes audibles alrededor de 10 kHz |
| `44100` | 36 MB | La más limpia |

El sonido es la parte más grande de un cartucho; es el primer mando que hay
que girar cuando un cartucho es demasiado grande. Sin ningún dato de sonido
(un `.lua` simple), `sfx(n)` reproduce uno de ocho tonos provisionales
generados (`n & 7`) y `music(n)` repite uno en bucle; consulta
[PICO8_SFX_SOUND_BANK.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8_SFX_SOUND_BANK.md).

## Pausa

Start en el primer mando pone en pausa: el código del cartucho se detiene, los
canales de la SPU se pausan, el último fotograma se queda en pantalla
oscurecido con "- PAUSED -", y otro Start reanuda. La música continúa donde se
paró (el reloj del secuenciador se adelanta el tiempo que se pasó en pausa), y
los bucles con `flip()` también comprueban la pausa.

Un cartucho que registra entradas con `menuitem()` recibe en cambio el menú de
pausa de PICO-8: "continue", las entradas del cartucho (posiciones 1-5) y
después "reset cart".

* Arriba/abajo eligen; O o X seleccionan; Start cierra el menú.
* Seleccionar una entrada llama a su función de respuesta con 32; el menú solo
  sigue abierto si la función devuelve true.
* Izquierda/derecha sobre una entrada llaman a su función de respuesta con
  1 / 2 y el menú sigue abierto.
* "reset cart" reinicia el cartucho como hace `run()`; la cámara y el color
  del lápiz se restauran al cerrar el menú.

## Extensiones de sintaxis

Disponibles siempre que esté seleccionada la API de PICO-8 (un `.p8`,
`--#api "pico8"`, `--api pico8`); si no, el analizador léxico las rechaza con
un mensaje que te dice que añadas `--#api pico8`. **Pon `--#api` o `--#p8`
antes del primer uso.**

| Sintaxis | Significado |
|---|---|
| `!=` | `~=` |
| `+= -= *= /= %= ..= ^= \=` | Asignación compuesta; `\=` es asignación con división entera. |
| `a \ b` | División entera (redondeando hacia abajo). |
| `if (cond) stmt` | Sin `then`: el **resto de la línea** es el cuerpo (funcionan varias sentencias, `return v`, `else` y más formas abreviadas). Un cuerpo que abre un paréntesis o un bloque continúa hasta que se cierra; un `end` que cierra un bloque exterior termina antes el cuerpo. La condición debe ser una única expresión entre paréntesis seguida, en la misma línea, de una sentencia. |
| `while (cond) stmt` | Igual, sin `do`. |
| `?expr, ...` | `print`. |
| Glifos de botones (izquierda, derecha, arriba, abajo, O, X) | Los números 0-5 en el código; en las **cadenas**, un glifo se convierte en su único carácter P8SCII (128-153), así que `#"<glyph>" == 1`. |
| `f"str"`, `f{...}` | Llamada con un literal de cadena o de tabla, como en Lua. |
| `rnd"128"`, `sfx"38"`, `music"-1"` | Cadenas numéricas dondequiera que una función integrada espere un número. |
| `@a`, `%a`, `$a` | `peek(a)`, `peek2(a)`, `peek4(a)`. |
| `& \| ~ ^^ << >> >>> <<> >><` y `~`, con `&= \|= ^^= <<= >>= >>>= <<>= >><=` | Operaciones de bits en coma fija 16.16: `>>` es aritmético, `>>>` lógico, `<<>`/`>><` rotan; las fracciones participan (`0.5 \| 1 == 1.5`). |
| `0b1010`, `0b1.1`, `0x0.8` | Literales binarios y hexadecimales con fracción; los literales hexadecimales `0x8000`-`0xffff.ffff` son negativos (`0xffff == -1`). |
| `//` | Aquí inicia un **comentario de línea** (fuera del modo PICO-8 es la división entera). |
| `unpack(split"72,32,56")` como último argumento de una función integrada | Se expande en tiempo de compilación. Un `...` como último argumento de una función integrada se reparte. |
| `\ddd`, `\xHH` | Secuencias de escape en las cadenas. |

Los literales numéricos toman el valor 16.16 de PICO-8, el múltiplo de
1/65536 más cercano: `0.1` es `0x0.199a`. Lo mismo un número que `split()` lee
de una cadena. Esto no es cosmético: con literales float normales, sumar
`0.4` cuatro veces y restarlo cuatro veces dejaba 6e-8, y el jugador de un
juego se iba desplazando de píxel en píxel; con literales 16.16 el resultado
es exactamente 0. Los productos y los cocientes no se redondean a la
cuadrícula.

La reescritura del if abreviado es una pasada sobre el código fuente
(`pico8_shorthand.c`) en las mismas líneas, así que los números de línea de
los errores no cambian.

## Rendimiento

Los caminos más activos en la mayoría de los cartuchos son el acceso a campos
de tablas, los arrays y los bucles con `all()`. Celeste se ejecuta a sus 30
actualizaciones por segundo completas en el banco de pruebas del proyecto; los
motores que comprueban cada objeto contra todos los demás varias veces por
fotograma van a la mitad de velocidad, más o menos.

Lo que ayuda, y por qué:

* **`for v in all(t)`** se traduce en línea; mantenlo como cabecera de un
  `for`.
* **Sprites pequeños.** Usa la forma de un solo 8x8 de `spr`.
* **`map` es barato por celda**; las ventanas grandes de `celw` x `celh` no
  salen gratis, pero las celdas que no llegan a la pantalla no cuestan nada y
  las palabras vacías se saltan.
* **Los círculos hasta radio 31** son un solo dibujo; los más grandes son un
  dibujo por tramo de píxeles, salvo que aceptes `--fast-circles`.
* **Comparaciones con literales.** `x == "literal"` se decide en línea (los
  literales de cadena están internados), así que cadenas de comparaciones como
  `if obj.name == "ant"` no cuestan casi nada; una cadena construida en tiempo
  de ejecución necesita una comparación de contenido.
* **No reserves memoria en cada fotograma.** El montón por defecto no tiene
  recolector de basura. Un cartucho que construye texto en cada fotograma
  (`print("score "..score)`) pierde un poco de memoria cada fotograma; compila
  con `--gc arena` y envuelve `_draw()` en `arena.mark()` / `arena.release(m)`,
  o compila con `--gc marksweep`, que no necesita cambios en el cartucho y
  recolecta de vez en cuando (consulta el
  [capítulo 13](../13-memory-and-arenas.es.md)). Los cartuchos escritos para
  PICO-8 cuentan con su recolector, así que este modo les va bien.
* **Vigila el presupuesto de la GPU**, no solo la CPU: lo que se dibuja fuera
  del lienzo se sigue cobrando.
* Mide con `stat(1)` (fracción de CPU) y `stat(0)` (montón).

Cifras del banco de pruebas del proyecto original sobre 1.800 fotogramas con la
misma entrada aleatoria: Celeste de 127k a 100k ciclos por actualización,
froggo de 383k a 327k (de 766 fotogramas desbordados a 21), un tercer motor de
919k a 811k.

## No admitido y diferente

| Característica | Estado |
|---|---|
| `pal`, `palt` | Se aceptan, sin efecto (un aviso). |
| `clip`, `fillp` | Se aceptan, sin efecto (un aviso). |
| `pget` | No definida (error de compilación: función no declarada). |
| Escrituras en la hoja de sprites, los registros de paleta y la memoria de sonido | Sin efecto visible ni audible. |
| Leer de vuelta la pantalla | Solo devuelve lo que se escribió en la memoria de pantalla. |
| Fuentes personalizadas (0x5600), desplazamiento de la pantalla cuando el texto se desborda | No. |
| Anchos fraccionarios en `spr` (`spr(n, x, y, 0.5)`) | No. |
| `reload` desde otro cartucho, juegos de varios cartuchos, `cstore` | No (aviso). |
| `count(t, v)` | No. |
| `stat(2)`, `stat(28)`, notas de canal y contadores de patrón | Valores fijos. |
| Filtros del editor de SFX (noiz, buzz, detune, reverb, dampen) | Se ignoran; los slides no cruzan patrones. |
| Fundido y máscara de `music()`; desplazamiento y longitud de `sfx()` | Se ignoran. |
| `extcmd`, `tline`, `serial`, `cocreate`/`coresume`/`yield` | No declaradas. **Sin corrutinas.** |
| `pcall`, `error`, `select`, `next` | No declaradas. |
| Desbordamiento circular 16.16 en `+ - *` | No se reproduce (los números son float32). |
| `printh` | Función vacía. |

Las causas que no tienen que ver con el sonido ni con los recursos se reducen
casi siempre a las mismas dos: la GPU no tiene recorte, paleta, patrones ni
lectura de vuelta, y un cartucho no puede cambiar sus propios recursos
mientras se ejecuta.

## Escribir código nuevo al estilo de PICO-8 para Vircon32

No necesitas un archivo `.p8`: un `.lua` simple con `--#api "pico8"` al
principio es un programa de PICO-8 con una hoja de sprites en blanco. Es una
forma rápida de tener en la consola el agradable modelo de dibujo y de entrada
de PICO-8, con la velocidad de Vircon32 y la posibilidad de mezclar funciones
nativas (`ioports.*`, `system.*`, `arena.*`, `kbd.*` y `mouse()` siguen
funcionando; `music.*`, `sfx.*`, `memcard.*` y `tilemap.*` **no**: compilan
como búsquedas que no llevan a nada, y solo se rechaza `memcard[...]`).

[`examples/api-pico8/bounce.lua`](../examples/api-pico8/bounce.lua) es un
programa completo que usa la capa, con `if` abreviado, asignación compuesta,
`for ... in all()` y `?`:

```lua
--#api "pico8"
--#title "PICO-8 style bounce"
-- Aquí no hay cartucho .p8, así que no hay hoja de sprites: todo se dibuja con
-- las primitivas de formas.  Compila con:  v32lua bounce.lua

balls = {}
score = 0

function _init()
  for i = 1, 6 do
    add(balls, {x = 20 + i * 14, y = 20, dx = 0.5 + i * 0.2, dy = 0, c = 8 + i % 7})
  end
end

function _update()
  if (btnp(4)) sfx(0)                 -- O (A en Vircon32): un pitido
  if (btn(0)) score -= 1              -- izquierda
  if (btn(1)) score += 1              -- derecha
  for b in all(balls) do
    b.dy += 0.15                      -- gravedad
    b.x += b.dx
    b.y += b.dy
    if (b.y > 120) b.y = 120 b.dy = -b.dy * 0.9
    if (b.x < 4 or b.x > 123) b.dx = -b.dx
  end
end

function _draw()
  cls(1)
  rectfill(0, 124, 127, 127, 5)
  for b in all(balls) do
    circfill(b.x, b.y, 3, b.c)
  end
  print("score "..score, 2, 2, 7)
  ?"d-pad left/right", 2, 10
end
```

Compílalo como cualquier proyecto de v32lua (el compilador también escribe
`Make.sh` / `Make.bat`; consulta el [capítulo 4](../04-build-pipeline.es.md)):

```sh
v32lua -o obj/bounce.asm bounce.lua
```

La salida incluye `bounce_pico8.vtex` (la hoja de sprites vacía y las
muestras de color), una textura de formas para los círculos y ocho sonidos de
tonos provisionales para `sfx(0)`; todos se nombran en `bounce.xml`.

[`examples/api-pico8/tiny.p8`](../examples/api-pico8/tiny.p8) es un cartucho
real mínimo (un sprite de cara sonriente que se mueve con la cruceta) que
muestra la vía del `.p8`: `v32lua tiny.p8`.

**Una lista de comprobación para portar** un cartucho existente:

1. Compílalo tal cual. Lee los avisos: cada llamada a `pal`, `palt`, `clip`,
   `fillp` aparece una vez.
2. Busca efectos construidos sobre la paleta (destellos, fundidos, sombras,
   día/noche): hay que replantearlos. A menudo basta con un sprite ya
   coloreado o un `rectfill` superpuesto.
3. Busca trucos construidos sobre la memoria de pantalla (`peek` de 0x6000,
   copias de pantalla a sprite, `sset` seguido de `spr`): leer y reescribir
   recursos no funciona.
4. Fija `--rate` según el tamaño que te puedas permitir, y prueba la
   temporización del bucle con `stat(1)`.
5. Si el cartucho construye cadenas en cada fotograma, añade `--gc arena` y
   una arena en `_draw()`.
6. Decide los controles: la O y la X de PICO-8 son la A y la B de la consola.

---

← [A. API nativa](native-api.es.md) · [Índice](../README.es.md) · [C. API de TIC-80](tic80-api.es.md) →

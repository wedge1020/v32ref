[English](native-api.md) | **Español** | [Français](native-api.fr.md)

# Referencia de la API nativa de Vircon32

Esta es la referencia de la API que está activa cuando un programa **no**
selecciona `--#api "pico8"` ni `--#api "tic80"`: las llamadas que se
corresponden casi una a una con los puertos de hardware de Vircon32. Está
organizada por categorías, con una tabla por grupo de llamadas (firma, valor
devuelto, qué hace y cuánto cuesta), unas cuantas trampas en las que el
compilador o el hardware sorprendieron a alguien, y enlaces a los capítulos
del tutorial que enseñan cada área.

Describe v32lua `20270101-release`, y se comprobó contra el código fuente del
compilador (`src/intrinsics/*.c`, `src/runtime/*.s`) además de contra el
[doc/API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md) del proyecto original.
Donde los dos discrepan, gana el código fuente y la diferencia se anota en
[Código fuente frente a documentación](#código-fuente-frente-a-documentación). Para el
hardware que hay detrás de los puertos, consulta la [referencia del hardware](../../asmref.es.md).

## Contenido

- [Cómo leer esta referencia](#cómo-leer-esta-referencia)
- [Puntos de entrada](#puntos-de-entrada)
- [Gráficos](#gráficos)
  - [Definir regiones de textura](#definir-regiones-de-textura)
  - [spr](#spr)
  - [rect y rectfill](#rect-y-rectfill)
  - [print](#print)
  - [clear, draw, mezcla, sync](#clear-draw-mezcla-sync)
  - [Colores: rgba, color, hex](#colores-rgba-color-hex)
  - [ioports.gpu](#ioportsgpu)
- [Entrada](#entrada)
- [Teclado y ratón](#teclado-y-ratón)
- [Sonido](#sonido)
- [Sistema y temporizador](#sistema-y-temporizador)
- [Mapas de tiles](#mapas-de-tiles)
- [Tarjeta de memoria](#tarjeta-de-memoria)
- [Arenas](#arenas)
- [Recolector de basura](#recolector-de-basura)
- [Funciones integradas del lenguaje y biblioteca estándar](#funciones-integradas-del-lenguaje-y-biblioteca-estándar)
- [Ensamblador en línea](#ensamblador-en-línea)
- [Módulos de biblioteca](#módulos-de-biblioteca)
- [Indicaciones para el compilador](#indicaciones-para-el-compilador)
- [Lo que no está disponible](#lo-que-no-está-disponible)
- [Código fuente frente a documentación](#código-fuente-frente-a-documentación)
- [Un programa que usa casi todo](#un-programa-que-usa-casi-todo)

## Cómo leer esta referencia

**Intrínseca.** Un nombre que el compilador reconoce y convierte en
instrucciones en línea o en una llamada a una rutina del entorno de ejecución.
No hay ninguna tabla ni ningún valor de función de Lua detrás de `spr`, `btn`,
`ioports.gpu.clear` o `music.play`, así que trátalos como nombres que solo se
pueden llamar (no los guardes en variables ni los pases de un lado a otro). Si
tu programa define una función con el mismo nombre, la tuya sustituye a la
intrínseca.

**Clases de coste.** Cada entrada dice cómo se compila, porque en una consola
con 250.000 ciclos de CPU por fotograma (consulta
[cómo se ejecuta un fotograma](../../asmref.es.md#cómo-se-ejecuta-un-fotograma)) eso importa:

| Clase | Significado |
|---|---|
| **inline** | Una o unas pocas instrucciones en el punto de llamada (`IN`, `OUT`, `FADD`, ...). Sin `CALL`, sin tráfico de pila. |
| **folded** | En línea *cuando todos los argumentos son constantes en tiempo de compilación* (literales, nombres de `--#sound` / `--#texture`); si no, una llamada en tiempo de ejecución. |
| **call** | Siempre apila sus argumentos y hace `CALL` a una rutina del entorno de ejecución. |

**Tipos de puerto** (usados en las tablas `ioports.*`).

* **int**: al leer se convierte el entero del hardware a float (`CIF`);
  al escribir una *expresión numérica* se convierte con `CFI` (trunca hacia
  cero). En cambio, un **literal** numérico se escribe como su palabra exacta
  de 32 bits, así que `ioports.gpu.bgcolor = 0xFF003366` es exacto.
* **float**: se guarda tal cual.
* **bool**: las lecturas dan un `true`/`false` de Lua de verdad (no `1.0`/`0.0`,
  que serían ambos verdaderos); las escrituras usan la veracidad de Lua.
* **color**: un puerto int que contiene una palabra empaquetada `0xAABBGGRR`.
  Dale un literal, `rgba()`, `color()` o `hex()`. Un *número* en tiempo de
  ejecución se redondea a entero y se usa como la palabra (con un aviso), lo
  que rara vez es lo que querías.

Escribir en un puerto de solo lectura, leer de un puerto de solo escritura o
escribir mal un nombre (`ioports.gpu.colour`) es un error de compilación que
lista los nombres válidos. `ioports.*` y `system.*` funcionan con cualquier
`--#api`; la mayoría de los demás nombres de este documento solo existen en el
modo nativo (consulta [Lo que no está disponible](#lo-que-no-está-disponible)).

## Puntos de entrada

El compilador necesita al menos uno entre `main()` y `game_loop()`; `init()` es
opcional.

| Función | Cuándo se ejecuta |
|---|---|
| `init()` | Una vez, después de inicializar las variables globales, antes del bucle. |
| `game_loop()` | En cada fotograma. El entorno de ejecución emite el `WAIT` por ti. |
| `main()` | Una vez; el bucle y el `system.wait()` los escribes tú (un aviso lo dice si no se encuentra ningún `WAIT`). |

Los nombres de recursos declarados con las indicaciones `--#texture` / `--#sound` ya
tienen valor cuando se ejecutan `init()` o `main()`. Un `local` en el nivel
superior del archivo se promueve a global (su almacenamiento no puede vivir en
un marco de pila que ya ha retornado). Los detalles y un bucle de ejemplo
están en el [capítulo 6](../06-game-loop-and-timing.es.md).

## Gráficos

La GPU de Vircon32 dibuja una *región* de una *textura* en una posición de la
pantalla. Una llamada como `spr()` es un envoltorio cómodo sobre una breve
secuencia de escrituras en puertos (seleccionar región, fijar
posición/escala/ángulo, emitir una orden). Todo lo que puedes hacer con el
envoltorio lo puedes hacer directamente con `ioports.gpu.*`, y los envoltorios
no añaden nada que la GPU no haga ya; su valor está en que eligen por ti la
orden de dibujo más barata y fijan el color de multiplicación y la mezcla de
forma coherente. Consulta el [capítulo 7](../07-graphics.es.md) para el tutorial
y [GPU](../../asmref.es.md#gpu) para el hardware.

La pantalla mide **640 x 360** píxeles, con el origen arriba a la izquierda. En
cada fotograma la GPU puede gastar el equivalente a 9 pantallas de píxeles
(2.073.600), y a cada dibujo se le carga su tamaño completo, esté en pantalla o
no, más un extra por zoom y rotación; cuando el presupuesto se agota, los
dibujos restantes de ese fotograma no hacen nada, sin avisar (consulta
[presupuesto de píxeles de la GPU](../../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)).
`ioports.gpu.pixels` muestra lo que queda.

### Definir regiones de textura

`spr()` y `tilemap.render()` dibujan *regiones*, y nada crea una región por ti:
recortas cada una de una textura cargada escribiendo en puertos, normalmente
una sola vez en `init()`.

```lua
ioports.gpu.texture = SHEET    -- un nombre de --#texture (o -1: la fuente de la BIOS)
ioports.gpu.region  = 1        -- ranura de región 1 (0-4095); spr(1, ...) la usa
ioports.gpu.minX = 16          -- esquina superior izquierda, en píxeles de textura
ioports.gpu.minY = 0           --   (escribir min también fija el punto de anclaje)
ioports.gpu.maxX = 31          -- esquina inferior derecha, incluida
ioports.gpu.maxY = 15
-- opcional: mover el punto de anclaje (el punto que se coloca en la posición de dibujo)
ioports.gpu.hotX = 24          -- fíjalo DESPUÉS de minX / minY
ioports.gpu.hotY = 8
```

Por qué importa el orden: en el hardware real, los puertos del punto de anclaje
valen `0, 0` por defecto, y una región cuyo punto de anclaje queda lejos de sus
esquinas se dibuja lejos de donde pediste, quizá fuera de la pantalla. Por eso
v32lua copia también en `hotX` / `hotY` un valor escrito en `minX` / `minY`, de
modo que una región por defecto tiene su punto de anclaje en la esquina superior
izquierda. Escribe `hotX` / `hotY` *después* de `minX` / `minY` si quieres otro
(por ejemplo, el centro de un sprite, para que la rotación lo gire alrededor de
su centro).

El [módulo de biblioteca `video.lua`](#módulos-de-biblioteca) envuelve esto
(`define_region`, `define_region_center`, `define_region_matrix`).

### spr

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argumento | Por defecto | Significado |
|---|---|---|
| `region` | obligatorio | Ranura de región (`GPU_SelectedRegion`) de la textura seleccionada en ese momento. |
| `x`, `y` | obligatorio | Posición en pantalla del *punto de anclaje* de la región (la esquina superior izquierda salvo que lo hayas movido). |
| `scale_x`, `scale_y` | `1` | Zoom independiente. Los valores negativos hacen espejo. |
| `angle` | `0` | **Grados**, en sentido horario en pantalla (y apunta hacia abajo); se convierten a radianes para `GPU_DrawingAngle` (así que `ioports.gpu.angle` toma radianes y `spr()` grados). |
| `color` | `0xFFFFFFFF` | Color de multiplicación, una palabra empaquetada `0xAABBGGRR`. Tiñe y funde. |
| `blend` | `"alpha"` | `"alpha"` / `"default"`, `"add"`, `"subtract"` (**literal** de cadena) o el número `0x20` / `0x21` / `0x22`. |

Devuelve `nil`. Para saltarte un argumento y llegar a uno posterior, pasa `nil`:
`spr(7, x, y, nil, nil, 45)` rota sin tocar la escala. Más de 8 argumentos
provoca un aviso; los sobrantes se descartan.

**Coste: call.** `spr()` siempre llama a `__builtin_vircon32_spr`; no hay
camino en línea ni siquiera cuando todos los argumentos son literales. En cada
llamada lee la escala y el ángulo *en tiempo de ejecución* y elige la más
barata de las cuatro órdenes de dibujo de la GPU:

| escala | ángulo | Orden de la GPU | Coste extra en píxeles de GPU |
|---|---|---|---|
| 1, 1 | 0 | `DrawRegion` | ninguno |
| distinta de 1 | 0 | `DrawRegionZoomed` | +15 % |
| 1, 1 | distinto de 0 | `DrawRegionRotated` | +25 % |
| distinta de 1 | distinto de 0 | `DrawRegionRotozoomed` | +40 % |

(Los recargos salen de las
[reglas del presupuesto de píxeles](../../asmref.es.md#presupuesto-de-píxeles-de-la-gpu); el
tamaño de una región con zoom se multiplica antes por su escala.) El color de
multiplicación y el modo de mezcla se escriben en *cada* llamada, porque son
estado persistente de la GPU que usa todo dibujo; `ioports.gpu.scaleX/Y` y
`angle` solo los escriben las variantes que los usan, así que después pueden
quedar con valores viejos.

```lua
spr(0, x, y)                          -- simple
spr(0, x, y, 2, 2)                    -- con zoom
spr(0, x, y, 1, 1, angle)             -- rotado
spr(7, 100, 80, nil, nil, nil, nil, "add")        -- brillo aditivo
spr(SOLID, 0, 0, 640, 360, 0, rgba(0, 0, 0, a))   -- fundido a negro
```

Una cadena de modo debe ser un literal (se resuelve en tiempo de compilación);
una cadena en una variable llegaría a la GPU como un puntero. Si quieres
guardar un modo en una variable, guárdalo como *número*.

### rect y rectfill

```text
rect(x1, y1, x2, y2 [, color])       -- contorno de 1 píxel
rectfill(x1, y1, x2, y2 [, color])   -- relleno
```

Esquinas opuestas, ambas **incluidas**, en cualquier orden:
`rectfill(10, 20, 19, 24)` mide 10 x 5 píxeles. Las coordenadas se redondean
hacia abajo. `color` es una palabra empaquetada (literal, `rgba()`, `color()`,
`hex()`), blanco opaco por defecto; un alfa por debajo de 255 mezcla usando el
modo de mezcla actual, que `rect` no toca. Devuelve `nil`.

**Coste: call** (`__builtin_vircon32_rect`, incluso con literales). Cómo
dibuja: ambas usan la región 256 de la textura de la BIOS, un único píxel
blanco que define la BIOS, así que no se añade nada a tu cartucho. `rectfill`
es **un solo** dibujo con zoom de ese píxel, escalado al rectángulo y teñido
con el color de multiplicación. `rect` son hasta cuatro dibujos que no se
solapan (los bordes superior e inferior a todo lo ancho, los laterales entre
ellos), así que un contorno translúcido no es más oscuro en las esquinas. La
llamada restaura el estado de la GPU que tocó (textura, región, color de
multiplicación, escala), así que es segura en medio de código que use
`ioports.gpu.*` directamente. El coste en píxeles es el mismo que el de
cualquier otro dibujo: un `rectfill` a pantalla completa cuesta una pantalla
completa del presupuesto de 9 pantallas.

### print

```text
print(x, y, value)
```

Dibuja `value` en el píxel `x, y` con la fuente de la BIOS y devuelve `nil`.
Acepta números, cadenas, booleanos y `nil` (convertidos como lo haría
`tostring`). **x e y van primero**, a diferencia de PICO-8 y TIC-80, y un
cuarto argumento se ignora sin evaluarse.

Los caracteres se dibujan con la textura de la BIOS (textura -1, número de
región = código del carácter), de **10 x 20 píxeles** cada uno (consulta
[texto de la BIOS](../../asmref.es.md#texto-de-la-bios)), así que una línea de 640
píxeles admite 64 caracteres. No se gestionan los saltos de línea: dibuja un
`print` por línea. La rutina guarda y restaura la textura y la región
seleccionadas alrededor del dibujo. **Coste: call**, más la conversión de
número a texto cuando `value` es un número, y una reserva en el montón para el
texto que construyes con `..` (consulta [Arenas](#arenas) para evitar que eso
llene la RAM).

`printf` no existe y es un error de compilación que te dice que uses
`print(x, y, string.format(fmt, ...))`.

### clear, draw, mezcla, sync

| Llamada | Devuelve | Coste | Notas |
|---|---|---|---|
| `ioports.gpu.clear()` | nil | inline | Borra con el `bgcolor` actual. |
| `ioports.gpu.clear(color)` | nil | inline / folded | `color` es un nombre predefinido (`"black"`, `"white"`, `"blue"`, `"red"`, `"green"`), un literal empaquetado o una palabra empaquetada de `rgba()` / `hex()`. |
| `ioports.gpu.clear(r, g, b [, a])` | nil | inline / folded | Componentes `0`-`255` (acotados, truncados), alfa 255 por defecto. La forma que hay que usar para colores calculados: empaqueta por ti en el orden de bytes correcto. |
| `ioports.gpu.draw([mode])` | nil | inline | Dibuja la región seleccionada en `gpu.x, gpu.y` con los puertos actuales de escala y ángulo. `mode` es `"draw"` (por defecto), `"zoom"`, `"rotate"`, `"rotozoom"` o `0`-`3`. |
| `ioports.gpu.blending(mode)` | nil | inline | Fija la mezcla: `"alpha"`/`"default"`, `"add"`, `"subtract"` (cadena literal). Igual que escribir en el puerto `ioports.gpu.blending`. |
| `ioports.gpu.sync()` | nil | inline | `WAIT`; idéntico a `system.wait()`. |

`clear` carga media pantalla al presupuesto de píxeles, y es un rectángulo a
pantalla completa dibujado con el *modo de mezcla activo*: un color de borrado
translúcido (o la mezcla `add`/`subtract`) se mezcla con el fotograma anterior
en lugar de sustituirlo. Ese es el truco de las estelas de desenfoque de
movimiento, y el motivo por el que un número no literal dado por descuido como
color de borrado dejaba antes imágenes fantasma. Un número que no es una
palabra literal se convierte ahora a entero (con un aviso), y
`--allow-float-as-clearcolor` (o la indicación del mismo nombre) restaura a
propósito el comportamiento antiguo de usar los bits del float.

```lua
ioports.gpu.clear("black")
ioports.gpu.clear(0xFF202020)        -- literal empaquetado, exacto
ioports.gpu.clear(r, g, b)           -- componentes desde variables
ioports.gpu.blending("add")          -- afecta a todos los dibujos posteriores
```

### Colores: rgba, color, hex

La palabra de color de la GPU es **`0xAABBGGRR`**: el rojo es el byte *bajo*,
al contrario de la costumbre habitual de `#RRGGBB`.

| Llamada | Devuelve | Coste | Úsala para |
|---|---|---|---|
| `rgba(r, g, b [, a])` | palabra empaquetada | folded | Construir un color a partir de componentes. Cada uno se acota a 0-255 y se trunca; el alfa vale 255 por defecto. Las llamadas con todo literales se convierten en una constante (`rgba(1, 2, 3, 4)` es `0x04030201`). |
| `color(n)` | palabra empaquetada | folded | Un número que ya contiene un color empaquetado (leído de una tabla, calculado, cargado de la tarjeta de memoria). Redondea hacia abajo y recorta a 32 bits; `color(-1)` es `0xFFFFFFFF`. |
| `hex("0x...")` | palabra empaquetada | en tiempo de compilación | Un literal de cadena con dígitos hexadecimales como la palabra exacta, p. ej. `hex("0xFF8080FF")`. |

**Por qué existen.** Aquí los números de Lua son float32, con 24 bits
significativos, así que una variable que contiene `0xFF202020` *no* contiene
esos bits; y la llamada que acaba recibiendo la variable no puede distinguir un
«número» de una «palabra». Las tres intrínsecas producen una **palabra de 32
bits en bruto** que va directa a un puerto sin tocarse.

> [!WARNING]
> Una palabra en bruto no es un valor normal de Lua. Como los valores van
> encajados en NaN (*NaN-boxing*, consulta [FEATURES](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md)),
> una palabra cuyos bits altos coinciden con una etiqueta de tipo *es* de ese
> tipo para el resto del programa: `rgba(0, 0, 192, 255)` es `0xFFC00000`, que
> es `nil`. Pasar el resultado directamente a `spr`, `rect` o a un puerto es
> siempre seguro (solo se copia). **Guardarlo en una tabla, comprobarlo
> (`if c then`) o compararlo con `nil` no lo es.** La forma segura es guardar
> los *componentes* como números y llamar a `rgba()` donde se use el color.

Un `color(n)` en tiempo de ejecución pasa por float32, así que `color(x)` con
una variable que contiene `0x802040FF` da `0x80204100`. Los colores con alfa
`0xFF` y los valores redondos son exactos; cuando importen los bits exactos,
guarda los componentes y usa `rgba()`.

### ioports.gpu

| Propiedad | Puerto de hardware | Acceso | Tipo | Significado |
|---|---|---|---|---|
| `texture` | `GPU_SelectedTexture` | R/W | int | Textura para definir regiones y dibujar: un nombre de `--#texture`, o `-1` para la textura de la BIOS. |
| `region` | `GPU_SelectedRegion` | R/W | int | Ranura de región, 0-4095. |
| `minX`, `minY` | `GPU_RegionMinX/Y` | R/W | int | Esquina superior izquierda de la región, en píxeles de textura. También fija `hotX/hotY`. |
| `maxX`, `maxY` | `GPU_RegionMaxX/Y` | R/W | int | Esquina inferior derecha de la región, incluida. |
| `hotX`, `hotY` | `GPU_RegionHotSpotX/Y` | R/W | int | Punto de anclaje. Escríbelo después de `minX/minY`. |
| `x`, `y` | `GPU_DrawingPointX/Y` | R/W | int | Dónde coloca el siguiente dibujo el punto de anclaje. |
| `scaleX`, `scaleY` | `GPU_DrawingScaleX/Y` | R/W | float | Zoom para los dibujos con zoom. |
| `angle` | `GPU_DrawingAngle` | R/W | float | **Radianes**, para los dibujos rotados. (`spr()` toma grados.) |
| `bgcolor` | `GPU_ClearColor` | R/W | color | Lo usa `clear()`. |
| `multiply` | `GPU_MultiplyColor` | R/W | color | Todo dibujo se multiplica por este (`0xFFFFFFFF` = sin cambio). |
| `blending` | `GPU_ActiveBlending` | R/W | int | `0x20` alfa, `0x21` suma, `0x22` resta; o llámalo como función. |
| `pixels` | `GPU_RemainingPixels` | R | int | Píxeles que quedan en este fotograma; `-1` una vez gastado el presupuesto. |

Todas son **inline**. Métodos: `clear`, `draw`, `blending`, `sync`, arriba.

## Entrada

```text
btn(id [, player])    -> boolean   held now
btnp(id [, player])   -> boolean   pressed this frame (edge)
```

`player` es un mando de 0 a 3; omitido o `nil` significa «el mando que ya esté
seleccionado» y no se escribe ningún puerto.

| id | Botón | Puerto | Nombre en `ioports.inp` |
|---|---|---|---|
| 0 | Izquierda | `INP_GamepadLeft` | `left` |
| 1 | Derecha | `INP_GamepadRight` | `right` |
| 2 | Arriba | `INP_GamepadUp` | `up` |
| 3 | Abajo | `INP_GamepadDown` | `down` |
| 4 | Start | `INP_GamepadButtonStart` | `START` |
| 5 | A | `INP_GamepadButtonA` | `A` |
| 6 | B | `INP_GamepadButtonB` | `B` |
| 7 | X | `INP_GamepadButtonX` | `X` |
| 8 | Y | `INP_GamepadButtonY` | `Y` |
| 9 | L | `INP_GamepadButtonL` | `L` |
| 10 | R | `INP_GamepadButtonR` | `R` |

Este es el orden de *Vircon32*, no el de PICO-8 ni el de TIC-80. Un id fuera de
0-10 devuelve `false`, no un error. No hay una forma sin argumentos de
«cualquier botón», ni entrada analógica, ni vibración: la consola no tiene
nada de eso.

**Cómo se compilan.**

* `btn(literal)` sin jugador es **inline**: `IN` del puerto del botón,
  comparar con 1, convertir a booleano. Tres o cuatro instrucciones.
* `btn(expr)` o `btn(id, player)` es una **call** (`__builtin_vircon32_btn`),
  porque el puerto depende del id.
* `btnp()` es siempre una **call**. El hardware solo te dice cuánto tiempo
  lleva pulsado un botón, así que v32lua guarda su propio estado anterior en
  una tabla de RAM de 44 palabras reservada por el compilador
  (`player * 11 + id`) y actualiza la entrada en cada llamada a `btnp`,
  devuelva lo que devuelva. Consecuencia práctica: llama a `btnp(id)` **como
  mucho una vez por fotograma y por botón**: la primera llamada refresca el
  estado guardado, así que un segundo `btnp(id)` en el mismo fotograma ve
  «estaba pulsado, está pulsado» y devuelve `false`. A la inversa, un botón
  que solo compruebas desde una rama a la que no se llega en todos los
  fotogramas informa de un flanco respecto a *la última vez que preguntaste*,
  no respecto al último fotograma. Un `player` fuera de rango se acota a 0-3.
* Indicar un `player` (`btn(id, 1)`, `btnp(id, 1)`) selecciona ese mando y
  **lo deja seleccionado**; una lectura directa posterior de `ioports.inp.A`
  lee entonces el mando de ese jugador. Selecciona de forma explícita
  (`ioports.inp.gamepad = 0`) cuando mezcles los dos estilos.

### ioports.inp

| Propiedad | Puerto | Acceso | Tipo | Significado |
|---|---|---|---|---|
| `gamepad` | `INP_SelectedGamepad` | R/W | int | Mando 0-3 que leen los demás. Al leerlo se obtiene el último valor *que fijaste* (los emuladores devuelven un valor incorrecto cuando se lee este puerto, así que el entorno de ejecución lo recuerda). |
| `status` | `INP_GamepadConnected` | R | bool | Mando seleccionado conectado. |
| `left`, `right`, `up`, `down` | `INP_GamepadLeft/...` | R | int | Fotogramas mantenido (`> 0`; `1` = recién pulsado) o fotogramas desde que se soltó (`<= 0`, hasta -3600). |
| `A` `B` `X` `Y` `L` `R` `START` | `INP_GamepadButton*` | R | int | La misma codificación. |
| `inputs` | todos los anteriores | R | int | Una sola máscara de bits, mantenido = 1: bit 10 Izquierda, 9 Derecha, 8 Arriba, 7 Abajo, 6 Start, 5 A, 4 B, 3 X, 2 Y, 1 L, 0 R. |

La codificación por cuenta de fotogramas es lo que permite al código directo
detectar una pulsación nueva sin estado propio: `ioports.inp.A == 1` es
«pulsado en este fotograma» (el hardware captura la entrada una vez por
fotograma, así que las lecturas no cambian a mitad de fotograma).
`ioports.inp.inputs` reúne los once puertos de una vez, algo práctico para
grabar la entrada; es una instantánea del estado mantenido y no hay versión
por flanco. Consulta [INPUT](../../asmref.es.md#input) y el
[capítulo 8](../08-input.es.md).

## Teclado y ratón

> [!IMPORTANT]
> La consola **no tiene teclado ni ratón**, solo cuatro mandos. Todas las
> llamadas de esta sección leen un teclado o un ratón que llega a la consola
> *disfrazado de mando* gracias a un dispositivo **v32io**: o bien el
> adaptador de hardware v32io (un teclado o ratón USB que tu ordenador ve como
> un mando; funciona con cualquier emulador), o bien una compilación
> modificada del emulador que lee los propios dispositivos del ordenador (la
> rama `v32io` de
> [wedge1020/ComputerSoftware](https://github.com/wedge1020/ComputerSoftware)).
> Sin uno de ellos, los programas compilan y se ejecutan, pero nunca hay
> ninguna tecla pulsada y el puntero nunca se mueve. Ofrece también controles
> con mando.

**Puertos.** El teclado usa por defecto el puerto de mando **2**, y el ratón el
puerto **3** (dejando el 0 y el 1 para los jugadores). Cámbialos con
`--keyboard N` / `--mouse N`, las indicaciones `--#keyboard N` / `--#mouse N`, o
`kbd.port(n)` / `mouse.port(n)` en tiempo de ejecución. Los puertos se cuentan
desde 0; los menús de los emuladores cuentan desde 1 (el puerto 2 es
«Gamepad 3»). Un mando real que se quede en ese puerto se lee como un teclado
y produce teclas aleatorias.

**En cada fotograma.** Los dispositivos informan de un evento por fotograma y
hay que leerlos en cada fotograma o se pierden eventos. El compilador se
encarga de ello por ti siempre que tu código fuente use estas llamadas: cada
llamada lee el dispositivo, el controlador de `game_loop()` lo lee antes de
cada fotograma, y `system.wait()` / `ioports.gpu.sync()` lo leen antes de su
`WAIT`. Un bucle con `__rawasm__("WAIT")` a secas se salta eso. Un programa
sin llamadas de teclado o ratón no recibe nada de este código, ni su RAM, ni
su lectura por fotograma. Todas las llamadas de esta sección son rutinas del
entorno de ejecución de clase **call**.

### Teclado

| Llamada | Devuelve | Significado |
|---|---|---|
| `key([k])` | booleano | Tecla `k` mantenida; sin `k`: cualquier tecla. |
| `keyp([k [, hold, period]])` | booleano | La tecla bajó en este fotograma; con `hold` y `period` ambos >= 0, se repite tras `hold` fotogramas cada `period` fotogramas (0 = en cada fotograma). Sin repetición por defecto. |
| `kbd.read()` | número o nil | La siguiente *pulsación* de tecla como el carácter que escribe (con Shift y Bloq Mayús aplicados) o, para teclas que no son caracteres, su código (Enter 13, Retroceso 8, flechas 1-4). |
| `kbd.event()` | número o nil | El siguiente evento en bruto: `+code` pulsada, `-code` soltada, sin aplicar Shift. |
| `kbd.glyph(v)` | número o nil | El carácter de la fuente de la BIOS que representa un valor de `kbd.read()`, para `print` / `string.char`; `nil` para un código de tecla. |
| `kbd.port([n])` | número | Lee o fija el puerto de mando (0-3); fijarlo borra las teclas mantenidas y la cola. |
| `kbd.capslock()` | booleano | Estado de Bloq Mayús (se cuenta a partir de las pulsaciones; empieza desactivado). |
| `kbd.connected()` | booleano | Hay *un mando* enchufado en ese puerto. La consola no puede distinguir un dispositivo v32io de un mando real. |
| `kbd.clear()` | nil | Descarta los eventos no leídos (las teclas mantenidas no se ven afectadas). |

`k` es un código o un **literal de cadena** que se resuelve en tiempo de
compilación: un carácter (`"a"`, `"/"`, `" "`; un carácter con Shift nombra su
tecla, así que `"A"` es la tecla `a`), o un nombre: `up down left right enter return tab
space backspace delete del escape esc capslock lshift rshift lctrl rctrl
lalt ralt lgui rgui f1`-`f12`, sin distinguir mayúsculas, más los cuatro
nombres de cualquiera de los dos lados `shift ctrl alt gui`. Un nombre literal
desconocido es un error de compilación; una cadena guardada en una variable no
es una tecla (`false`).

Los códigos nombran *teclas*, no caracteres. Las letras, los dígitos, el espacio y `` ` - = [ ] \ ; ' , . / ``
usan su valor ASCII de EE. UU. sin Shift (`a` = 97). El resto:

| Código | Tecla | Código | Tecla |
|---|---|---|---|
| 1-4 | Arriba, Abajo, Izquierda, Derecha | 13 | Enter |
| 5 | Bloq Mayús | 14-25 | F1-F12 |
| 6, 7 | Shift izquierdo, derecho | 26 | Alt derecho |
| 8 | Retroceso | 27 | Escape |
| 9 | Tab | 28, 29 | GUI izquierda, derecha |
| 10, 11 | Ctrl izquierdo, derecho | 127 | Supr |
| 12 | Alt izquierdo | | |

`kbd.read()` y `kbd.event()` vacían la **misma** cola de 64 eventos, así que
usa una u otra (los eventos que pasen de 64 se descartan hasta que se lean).
Los caracteres fuera del ASCII de EE. UU. (acentos, dibujo de recuadros) llegan
como códigos de la fuente de la BIOS (128-255, y los de dibujo de recuadros
14-31 se devuelven como `256 + code`); `kbd.glyph()` deshace eso.

```lua
local text = ""
function game_loop()
    local c = kbd.read()
    while c do
        if c == 8 then
            text = string.sub(text, 1, -2)       -- Retroceso
        else
            local g = kbd.glyph(c)               -- nil para las teclas que no son texto
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text .. "_")
end
```

### Ratón

| Llamada | Devuelve | Significado |
|---|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` | Puntero en píxeles de pantalla, botones como booleanos, desplazamiento siempre `0` (el protocolo no tiene sitio para una rueda). La misma forma que el `mouse()` de TIC-80. |
| `mouse.pressed([b])`, `mouse.released([b])` | booleano | Un botón de `b` bajó / subió en este fotograma. Números de botón: **1 izquierdo, 2 derecho, 4 central**, súmalos para «cualquiera de»; sin argumento: cualquier botón. |
| `mouse.buttons()` | número | Botones mantenidos, 1 + 2 + 4. |
| `mouse.delta()` | `dx, dy` | El movimiento de este fotograma en píxeles (después de la escala, antes de acotar). |
| `mouse.position([x, y])` | `x, y` | Lee el puntero, o lo coloca (acotado a los límites). |
| `mouse.bounds(x1, y1, x2, y2)` | nil | Área en la que se queda el puntero (por defecto toda la pantalla); `nil` conserva un borde. |
| `mouse.scale([n])` | número | Píxeles por paso, 2 por defecto (n >= 1). |
| `mouse.port([n])`, `mouse.connected()` | número, booleano | Como en el teclado. |

El dispositivo informa del *movimiento*, no de la posición (dos contadores en
código Gray de 12 posiciones, uno por eje), y el entorno de ejecución lo
integra en su propio puntero, que empieza en el centro de la pantalla (320,
180). Cada lectura convierte el cambio desde la lectura anterior en -5..+5
pasos por eje, así que entre lecturas no puede haber más de dos fotogramas;
tras un hueco, simplemente toma una nueva referencia y el puntero nunca salta.
`mouse.position()` y `mouse.scale()` sin argumentos solo leen.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end
    rectfill(x - 1, y - 1, x + 1, y + 1)
end
```

Una global o una función propia llamada `kbd` o `mouse` sustituye a las
integradas. Los mismos `mouse()` y `kbd.*` funcionan también en las capas de
PICO-8 y TIC-80 (en sus unidades de pantalla).

## Sonido

La SPU tiene **16 canales**. Cada uno reproduce un sonido (un recurso
`--#sound`) a la vez, con su propio volumen, velocidad, posición e indicador
de bucle; la SPU mezcla el audio de un fotograma al principio de cada
fotograma. Consulta [SPU](../../asmref.es.md#spu) y el [capítulo 9](../09-sound.es.md).

v32lua te da dos espacios de nombres por encima de los puertos en bruto.
`music.*` y `sfx.*` son la misma maquinaria con valores por defecto distintos y
una *contabilidad* distinta: `music` usa por defecto el canal 0; `sfx` reparte
por turnos entre los canales 1-15, de modo que un efecto nunca corta la música.

| Llamada | Devuelve | Coste | Notas |
|---|---|---|---|
| `music.play(snd [, ch [, loop [, vol [, start]]]])` | canal | folded | `ch` 0-15, 0 por defecto. `loop` booleano, false por defecto. `vol` 0-8, 1 por defecto. `start` posición de inicio en muestras (por defecto: ninguna). |
| `music.pause([ch])` / `music.stop([ch])` | nil | folded | **Sin argumento: los 16 canales**, sfx incluidos. `stop` reinicia la posición; `pause` la conserva. |
| `music.resume([ch])` | nil | folded | Con un canal: solo actúa si ese canal está *en pausa* (primero comprueba el estado). Sin argumento: reanuda todos los canales en pausa. |
| `music.playing([ch])` | booleano | folded | Verdadero solo mientras el canal está realmente sonando. Pregunta al hardware en lugar de mantener un indicador: un indicador se desincroniza en cuanto un sonido termina por sí solo. |
| `music.volume(vol [, ch])` | nil | ver abajo | |
| `sfx.play(snd [, ch [, vol [, speed]]])` | canal | **call** sin un canal literal | El siguiente canal de 1-15; nunca hace bucle. `speed` 1.0 = normal, también cambia el tono. |
| `sfx.stop([ch])` | nil | folded | Sin argumento: detiene **solo los canales 1-15** (la música sigue sonando). |
| `sfx.volume(vol [, ch])` | nil | ver abajo | |
| `ioports.spu.cmd(mode)` | nil | inline | Orden de la SPU en bruto sobre el canal *seleccionado* (abajo). |

**`volume` tiene tres significados, según el segundo argumento:**

| Llamada | Efecto |
|---|---|
| `music.volume(v)` | Todos los canales que `music.play` reclamó por última vez. Siempre una **call** (qué canales son suyos solo se sabe en tiempo de ejecución). |
| `music.volume(v, -1)` | El verdadero volumen **global** (`ioports.spu.volume`, acotado a 0-2): todo. |
| `music.volume(v, n)` | Solo el canal `n` (acotado a 0-8). |

`sfx.volume` es lo mismo respecto a los canales que reclamó `sfx.play`. El
compilador registra la propiedad en dos máscaras de bits reservadas en la RAM,
que solo actualiza `.play()`: un canal es «de music» o «de sfx» por
*convención según cómo reprodujiste en él la última vez*, no por nada del
hardware. Así, `sfx.volume(0.3)` baja los efectos y deja la música en paz.

**Plegado.** Si todos los argumentos son constantes en tiempo de compilación
(los nombres de `--#sound` cuentan), la llamada se convierte en una secuencia
lineal de `OUT`; un solo argumento dinámico envía la llamada entera a la rutina
del entorno de ejecución. Por tanto, `sfx.play(BLIP)` es siempre una llamada;
también es el código más pequeño, y el cursor es una única palabra reservada de
RAM. El cursor avanza sin comprobar si un canal está libre: buscar costaría
hasta 15 lecturas de puerto por efecto en un camino que se ejecuta en cada
salto y cada paso, para protegerse del caso de 15 efectos superpuestos, en el
que de todos modos lo correcto es perder el más antiguo.

**Alias en tiempo de compilación.** `play = music.play` registra un alias y no
emite nada; las llamadas posteriores a `play(...)` compilan al mismo código en
línea. Se pueden usar como alias: `music.play/pause/resume/stop/playing/volume`,
`sfx.play/stop/volume`. Un alias es un *nombre*, no un valor: meterlo en una
tabla o pasarlo como argumento es un error de compilación, y
`local p = music.play` compila pero avisa, ya que los alias valen para todo el
programa.

### Las reglas de orden de los puertos (SPU en bruto)

Tres comportamientos de la consola fallan **sin avisar** si escribes los
puertos en el orden equivocado. `music.play` y `sfx.play` ya siguen la regla;
es para el código de `ioports.spu` escrito a mano.

```text
select channel          ioports.spu.channel   = ch
stop it                 ioports.spu.cmd("stop")           -- 1
assign the sound        ioports.spu.chansound = snd
set volume              ioports.spu.chanvolume = v
play                    ioports.spu.cmd("play")
loop flag, then seek    ioports.spu.chanloop  = true      -- 2
                        ioports.spu.chanpos   = n         -- 3
```

1. Un sonido solo se puede asignar a un canal **detenido**; si no, la
   escritura se descarta.
2. y 3. `play` **sobrescribe** el indicador de bucle del canal (con el
   `soundloop` propio del *sonido*) y la posición, así que fíjalos *después*
   de la orden, incluso cuando el valor sea `false`/0.

`play` sobre un canal *en pausa* lo reanuda sin tocar la posición ni el bucle;
sobre un canal que está sonando lo vuelve a lanzar desde 0. No hay orden de
reanudar por canal (`resumeall` reanuda todos los canales en pausa). Si un
«reanudar» vuelve a empezar desde el principio, el canal estaba *detenido*, no
en pausa: el sonido se acabó, y el diagnóstico es un indicador de bucle
perdido. `pause` sobre un canal que ha terminado lo deja en pausa en la
posición 0.

Modos de `ioports.spu.cmd()`: `"play"`, `"pause"`, `"stop"`, `"pauseall"`,
`"resume"`, `"allstop"`, más los alias `"resumeall"` (= `"resume"`, que
reanuda todos los canales *en pausa*) y `"stopall"` (= `"allstop"`). Omitido o
`nil` significa `"play"`.

### ioports.spu

| Propiedad | Puerto | Acceso | Tipo | Significado |
|---|---|---|---|---|
| `volume` | `SPU_GlobalVolume` | R/W | float | Volumen maestro, acotado a 0-2. |
| `channel` | `SPU_SelectedChannel` | R/W | int | Canal 0-15 para `chan*` y `cmd()`. |
| `sound` | `SPU_SelectedSound` | R/W | int | Sonido sobre el que actúan las tres propiedades siguientes. |
| `length` | `SPU_SoundLength` | R | int | Longitud del sonido seleccionado, en muestras. |
| `soundloop` | `SPU_SoundPlayWithLoop` | R/W | bool | El sonido seleccionado hace bucle por defecto. |
| `loopstart`, `loopend` | `SPU_SoundLoopStart/End` | R/W | int | Puntos de bucle, en muestras. |
| `state` | `SPU_ChannelState` | R | int | `0x40` detenido, `0x41` en pausa, `0x42` sonando. |
| `chansound` | `SPU_ChannelAssignedSound` | R/W | int | Sonido asignado al canal. |
| `chanvolume` | `SPU_ChannelVolume` | R/W | float | Acotado a 0-8. |
| `chanspeed` | `SPU_ChannelSpeed` | R/W | float | 1.0 normal; 0-128; cambia el tono. |
| `chanloop` | `SPU_ChannelLoopEnabled` | R/W | bool | El canal hace bucle. Escríbelo **después** de `cmd("play")`. |
| `chanpos` | `SPU_ChannelPosition` | R/W | int | Posición en muestras, acotada a la longitud del sonido. |

Las escrituras de NaN o infinito en los puertos float se ignoran.

> [!NOTE]
> El ensamblador acepta nombres de puertos y de órdenes (`SPU_Command`,
> `SPUCommand_PlaySelectedChannel`) solo como operandos de `IN`/`OUT`. En
> ensamblador en línea, escribe números para todo lo demás:
> `OUT SPU_Command, 0x31` está bien, `MOV R0, SPUCommand_PauseSelectedChannel`
> es un error del ensamblador.

## Sistema y temporizador

| Llamada | Devuelve | Coste | Significado |
|---|---|---|---|
| `system.wait()` | nil | inline | `WAIT`: termina el trabajo de este fotograma y duerme hasta que empiece el siguiente. Igual que `ioports.gpu.sync()`. |
| `system.halt()` | nil | inline | `HLT`: detiene la CPU para siempre. |
| `system.frames()` | número | inline | Fotogramas desde el encendido (`TIM_FrameCounter`). Los `()` son opcionales. |
| `system.cycles()` | número | inline | Ciclos de CPU usados hasta ahora *en este fotograma* (`TIM_CycleCounter`), que vuelve a 0 en cada fotograma. Los `()` son opcionales. |
| `system.date()` | `"YYYY-MM-DD", y, m, d` | call | Reloj de tiempo real; con ceros a la izquierda, cuatro valores. |
| `system.time()` | `"HH:MM:SS", h, m, s` | call | Ídem. |

`system.cycles()` leído justo antes de `system.wait()` te dice cuánto usaste
del fotograma de 250.000 ciclos; `system.frames()` avanza libremente, así que
es la base adecuada para temporizar «cada N fotogramas». Ninguno de los dos es
tiempo de reloj de pared. `system.date()` / `system.time()` decodifican el
reloj del chip temporizador; no hay formato de `os.date`, y la regla de los
años bisiestos es la gregoriana. Un `system.foo()` desconocido es un error de
compilación.

| `ioports.tim` | Puerto | Tipo | Significado |
|---|---|---|---|
| `date` | `TIM_CurrentDate` | int, R | `year * 65536 + day of year` (año por 65536 más el día del año). |
| `time` | `TIM_CurrentTime` | int, R | Segundos desde la medianoche. |
| `frames` | `TIM_FrameCounter` | int, R | = `system.frames`. |
| `cycles` | `TIM_CycleCounter` | int, R | = `system.cycles`. |

| `ioports.rng` | Puerto | Tipo | Significado |
|---|---|---|---|
| `value` | `RNG_CurrentValue` | int, R | El siguiente número aleatorio del hardware, de 1 a 2147483646. |
| `seed` | `RNG_CurrentValue` | int, W | Fija una nueva semilla (se descarta el bit de signo; una semilla `0` se ignora). |

El generador del hardware es un pequeño generador lineal congruencial
(consulta [RNG](../../asmref.es.md#rng)): tras un reinicio produce la misma
secuencia en cada ejecución hasta que le das una semilla. Siémbralo a partir
del reloj si quieres variedad, por ejemplo `ioports.rng.seed = ioports.tim.time`.
`math.random()` lee el mismo puerto y `math.randomseed()` escribe en él, así
que `ioports.rng` y `math.random` son un único generador: cada llamada a
cualquiera de los dos consume un valor, y cambiar la semilla a través de uno
reinicia la secuencia para ambos.

| `ioports.car` / `ioports.mem` | Puerto | Tipo | Significado |
|---|---|---|---|
| `car.connected` | `CAR_Connected` | bool | Cartucho presente (siempre verdadero para código de cartucho). |
| `car.romsize` | `CAR_ProgramROMSize` | int | Tamaño de la ROM del programa, en palabras. |
| `car.numvtex`, `car.numvsnd` | `CAR_NumberOfTextures/Sounds` | int | Recursos del cartucho. |
| `mem.connected` | `MEM_Connected` | bool | Hay una tarjeta de memoria insertada. |

## Mapas de tiles

```text
tilemap.get(MAP, x, y)                                      -> number or nil
tilemap.set(MAP, x, y, v)                                   -> v
tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])
```

`MAP` es un nombre a secas declarado con `--#tilemap MAP "file.csv"` o
`--#tilemap MAP "level.tmx" ["Layer"]`, que se resuelve en tiempo de
compilación; nunca es un valor en tiempo de ejecución.
Las tres llamadas son de clase **call**.

* **Un archivo CSV** es texto simple: una línea por fila, ids de tile separados por
  comas, todas las filas de la misma longitud (un mapa irregular es un error
  de compilación en lugar de una lectura silenciosa de basura). La salida
  *Export As CSV* de Tiled funciona sin cambios. Un id de tile no tiene un
  significado fijo, pero `tilemap.render` lo trata como un id de región que
  pasar a `spr()`.
* **Un mapa de Tiled** (`.tmx`, hace falta v32lua `20261224-dev` o
  posterior) da una capa de tiles, la primera o la que se nombre. Sus números
  son los de `tiled2vircon`: los tiles se cuentan desde 0 y un hueco vacío
  también es 0, así que deja vacío el primer tile y pasa 0 como `skip`. Los
  datos de capa pueden ser CSV, XML o Base64 (sin comprimir, zlib, gzip); no
  se leen mapas infinitos.
* **Un `.vmap`** (necesita v32lua `20261229-dev` o posterior), como el que escribe
  `tiled2vircon`, solo contiene los números de los tiles, así que su tamaño va
  detrás de la ruta: `--#tilemap MAP "walls.vmap" WIDTH [HEIGHT]`, en tiles.
  Da los dos: el alto se comprueba.
* **Constantes.** `MAP_WIDTH` y `MAP_HEIGHT` (en tiles) vienen con todos los
  mapas; `MAP_TILE_WIDTH` y `MAP_TILE_HEIGHT` (en píxeles) con un `.tmx`. Un
  nombre que el propio programa declara no se toca.
* **Dónde vive.** Los datos se incrustan como literales en la ROM del
  programa, no como un recurso del XML del cartucho. `tilemap.get` los lee de
  la ROM sin coste de RAM. El **primer** `tilemap.set` sobre un mapa reserva
  una copia en RAM del mapa entero y lo copia, y a partir de ahí ese mapa es
  modificable; la promoción es por mapa. Ten en cuenta la reserva (consulta
  [Arenas](#arenas)); el entorno de ejecución la fija.
* **Las coordenadas** son `(column, row)` empezando en 0. Un `get` fuera de
  los límites devuelve `nil`; un `set` fuera de los límites no hace nada. Los
  valores no se acotan.
* **`render`** dibuja un bloque de `w` x `h` celdas empezando en la celda
  `(sx, sy)` en el píxel de pantalla `(x, y)`, separadas `tile_w` / `tile_h`
  píxeles, como un `spr()` por cada celda visible. `sx`/`sy` se acotan al
  mapa, así que puedes llevar una posición de desplazamiento más allá del
  borde sin peligro. `tile_w`/`tile_h` son obligatorios y solo fijan el
  *espaciado*: cada región se dibuja a su propio tamaño, así que una región
  más pequeña queda pegada a la esquina superior izquierda de su celda.
  `skip` (opcional): las celdas con ese valor no se dibujan en absoluto, la
  forma habitual de omitir las celdas vacías.
* **El desplazamiento es por celdas enteras.** No hay desplazamiento por
  debajo del tile; un juego de desplazamiento suave dibuja una fila/columna
  extra y desplaza él mismo el origen del bloque (consulta el
  [capítulo 12](../12-tutorial-scroller.es.md)).
* Sin ayudas para colisiones: cada capa es un mapa aparte, y se dibujan en
  orden; «¿esto es una pared?» es comparar el id del tile.

La ruta del archivo se resuelve **respecto a la carpeta del archivo fuente que
compilas** (también para una indicación en un archivo incluido), igual que las rutas
de texturas y sonidos (una ruta absoluta se usa tal cual), así que no importa
desde qué directorio compiles. Un mapa que no se encuentra detiene la
compilación con `--#tilemap 'M': could not open 'x.csv' (a tilemap path is
relative to the source file's folder, not to the current directory; tried
'dir/x.csv')`.

Consulta el [capítulo 14](../14-tilemaps-and-saves.es.md).

## Tarjeta de memoria

La tarjeta de memoria es un periférico real: almacenamiento persistente
mapeado en `0x30000000` (256K palabras), separado de la RAM y de la ROM, que el
emulador vuelve a escribir en su archivo al final de un fotograma en el que
cambió (consulta [MEMCARD](../../asmref.es.md#memcard)). La
máquina virtual está **direccionada por palabras**, así que una posición avanza
una palabra de 4 bytes cada vez, y una cadena ocupa una palabra por carácter.

| Llamada | Devuelve | Coste | Significado |
|---|---|---|---|
| `memcard.save(v, pos)` / `memcard[pos] = v` | `v` | inline | Escritura en bruto de exactamente una palabra en `pos`. Sin contabilidad. |
| `memcard.load(pos)` / `memcard[pos]` | valor | inline | Lectura en bruto de una palabra. `memcard.load()` sin posición lee la posición 0. |
| `memcard.save(v)` | `v` | call | **Añadir al final automáticamente** en un cursor guardado *en la tarjeta*, teniendo en cuenta el tipo (abajo). |
| `memcard.load_table(pos)` | tabla o nil | call | Reconstruye una tabla volcada por `memcard.save(t)`; `nil` si `pos` no contiene un volcado de tabla. `pos` es obligatorio. |
| `memcard.title(str\|table)` | nil | call | Fija el título/id de la tarjeta, de 20 palabras: una cadena (un carácter por palabra, truncada o rellenada con ceros) o una tabla de 20 números. |
| `memcard.title()` | tabla | call | El título como una tabla **nueva** de 20 elementos (empezando en 1). Reserva memoria en cada llamada: léelo una vez. |

**Disposición** (las posiciones son relativas a la zona de datos):

| Posición | Contenido |
|---|---|
| -24 .. -5 | Título/id (20 palabras), lo que escribe `memcard.title()` |
| -4 .. -2 | Reservado |
| -1 | Cursor de añadido automático: `memcard.load(-1)` es «palabras añadidas hasta ahora» |
| 0 .. 262119 | Tus datos (hasta la dirección `0x3003FFFF`) |

**La forma de añadido automático** escribe `[tag][...]` en el cursor y lo hace
avanzar: una cadena es `[1][length][chars...]`, una tabla
`[2][pair count][k, v, ...]`, y cualquier otra cosa `[0][raw value]`.
`memcard.load()` *no* sigue el cursor; para volver a leer un registro añadido,
lee su palabra de etiqueta en una posición que conozcas.

**Qué sobrevive a un apagado.** Los números, los booleanos y `nil`, siempre.
Una cadena o tabla guardada con la forma de añadido automático se copia
entera (los pares clave/valor directos de una tabla, sin recursión) y se
recupera con `load_table`. Una **cadena, tabla o función guardada con una
posición explícita** (o que aparece *dentro* de una tabla volcada) se guarda
como un puntero en bruto: válido durante la misma ejecución, sin sentido tras
un reinicio, porque no se garantiza que la disposición del montón y de la ROM
coincida. Guarda números.

Otros datos y trampas:

* Un volcado de tabla es un recorrido en bruto del almacenamiento hash de la
  tabla (de momento todas las tablas se guardan como hash), sin un orden útil.
  No dependas del orden de las claves.
* `memcard.title(...)` con un argumento incorrecto detiene el programa con una
  pantalla roja de `PANIC`, después de que ya se hayan escrito las palabras
  anteriores de una tabla. Las palabras de una tabla pasan por la conversión
  de float a entero: usa `-1` para `0xFFFFFFFF`, y quédate por debajo de 2^24
  para que sea exacto.
* No hay llamada para formatear ni borrar: escribe ceros.
* Comprueba `ioports.mem.connected` antes de contar con ella.
* Las posiciones 0..19 son libres para *ti*; la verdadera zona de firma de la
  biblioteca oficial está al principio de la tarjeta, en lo que v32lua llama el
  bloque de título, y por eso `lib/memcard.lua` traslada su firma a las
  posiciones 0..19 (consulta [Módulos de biblioteca](#módulos-de-biblioteca)).
* `memcard.*` **no** es la API de `dget`/`dset` de PICO-8 ni de `pmem` de
  TIC-80, que usan la misma tarjeta con sus propias disposiciones. Con esas
  capas, el compilador solo rechaza `memcard[...]` (consulta
  [Lo que no está disponible](#lo-que-no-está-disponible)).

Consulta el [capítulo 14](../14-tilemaps-and-saves.es.md).

## Arenas

```text
arena.mark()      -> number    open an arena (current heap top)
arena.release(m)  -> nil       free everything allocated since mark m
arena.used()      -> number    heap words in use
```

Necesita `--gc arena` (o `--#gc arena`); sin ello, usar `arena.*` es un error
de compilación. Funcionan con cualquier API. Por defecto el montón es un
asignador por desplazamiento que no libera nada por sí solo, así que cada
cadena que construyes con `..`, cada tabla y cada clausura se quedan hasta el
reinicio. Una arena es el remedio barato: reserva con libertad y luego haz
`release` en unas pocas instrucciones, independientemente de cuánto se haya
reservado.

```lua
function game_loop()
    local m = arena.mark()
    ioports.gpu.clear("black")
    print(8, 8, "score: " .. score .. "  frame " .. system.frames())
    arena.release(m)          -- las cadenas temporales desaparecen
end
```

Puede haber hasta 16 marcas abiertas a la vez; liberar una marca exterior
cierra las interiores; un `release` incorrecto o una 17.ª marca se detienen con
una pantalla roja de `ARENA ERROR`. La regla: tras liberar, nada que sobreviva a
la arena (una global, una tabla más antigua, un upvalue exterior) puede seguir
haciendo referencia a un valor creado dentro de ella. `--gc-check` encuentra
las infracciones durante el desarrollo. El capítulo
[13](../13-memory-and-arenas.es.md) explica el modelo; la explicación del
proyecto original es la
[sección 7 de USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc).

## Recolector de basura

```text
collectgarbage([option])       option: a string literal, default "collect"
```

| Llamada | Devuelve | Efecto |
|---|---|---|
| `collectgarbage()`, `collectgarbage("collect")` | 0 | Una recolección completa de marcado y barrido, ahora. |
| `collectgarbage("count")` | número | Montón en uso en KB, sin contar los bloques libres; KB enteros con `--int`. |
| `collectgarbage("step")` | `true` | Una recolección completa, ahora. |
| `collectgarbage("stop")` | 0 | Sin recolecciones al final de los fotogramas (una reserva que no encuentra sitio sigue recolectando). |
| `collectgarbage("restart")` | 0 | De nuevo recolecciones al final de los fotogramas. |
| `collectgarbage("isrunning")` | booleano | `false` después de `"stop"`. |

Necesita `--gc marksweep` (o `--#gc marksweep`); sin ello, o con otra opción,
la llamada es un error de compilación. Un programa que define su propia
función `collectgarbage` la conserva. El tiempo de una recolección crece con
los datos vivos; consulta el [capítulo
13](../13-memory-and-arenas.es.md#el-recolector-de-basura---gc-marksweep).

## Funciones integradas del lenguaje y biblioteca estándar

Todo lo de aquí viene compilado dentro; nada necesita un archivo. Los números
son float32 (24 bits significativos; enteros de 32 bits con
[`--int`](../16-advanced-features.es.md#modo-entero---int)) y las cadenas que contienen números se convierten en
las operaciones aritméticas (`"5" + 1` es 6). El capítulo [5](../05-lua-on-vircon32.es.md) cubre
el lenguaje; esto es el aspecto de la superficie de la biblioteca y dónde se
aparta del Lua real.

### Funciones integradas

| Nombre | Notas |
|---|---|
| `tostring(v)` | Exactamente un argumento. Los números enteros se imprimen sin punto decimal, los demás con hasta seis dígitos fraccionarios y sin ceros finales. |
| `tonumber(v [, base])` | Uno o dos argumentos; devuelve `nil` si el texto no es un número. La forma de dos argumentos sigue las reglas de Lua 5.4. |
| `type(v)` | Exactamente un argumento. |
| `pairs(t)`, `ipairs(t)` | Para `for k, v in ...`. Una llamada a `pairs`/`ipairs` directamente en la cabecera del `for` se compila como una llamada directa al entorno de ejecución (sin clausura). `next` no se puede llamar por sí sola. |
| `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen`, `rawequal` | Eventos admitidos: `__index` (tabla o función), `__newindex`, `__call`, `__tostring`, `__len`, `__metatable`. **No** `__add`, `__eq`, `__lt`, `__concat` y compañía: los operadores se compilan como instrucciones de float a secas. La metatabla solo se consulta cuando falta una clave o en una clave nueva. |
| `goto` / `::label::` | Con ámbito de bloque; el modismo `goto continue` funciona. |
| `#`, `..` | Longitud de cadenas y tablas; la concatenación reserva memoria (consulta [Arenas](#arenas)). |
| `//`, `%`, `^`, `& \| ~ << >> ~` | División entera (redondeando hacia abajo), módulo, potencia, operadores de bits. Los operandos de bits se redondean hacia abajo y se toman módulo 2^32, y los resultados se redondean de vuelta a float32, así que los valores con más de 24 bits significativos pierden bits bajos (`0xDEADBEEF` se redondea). Aquí `>>` es lógico. |

Los valores de retorno múltiples y `...` funcionan (hasta 32 valores por lista).

### `math`

`abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log
log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, y
las constantes `math.pi`, `math.e`, `math.huge`.

Coste y desviaciones que conviene conocer:

* **Inline** (una instrucción de hardware, a veces con una protección):
  `floor`, `ceil`, `abs`, `min`, `max`, `sin`, `acos`, `atan`, `atan2`,
  `pow`, `fmod`, `log` y `sqrt` (como `POW` con un acotado en 0). **Llamadas**
  a rutinas del entorno de ejecución: `cos` (derivado de `sin`), `tan`, `asin`,
  `exp`, `log10`, `deg`, `rad`, `sinh`, `cosh`, `tanh`, `random`. `min` y
  `max` aceptan uno o más argumentos.
* Los ángulos van en **radianes**.
* `atan(x)` toma **un** argumento; usa `atan2(y, x)` para dos. `log(x)` es el
  logaritmo natural y toma un argumento (`math.log(8, 2)` es un error de
  compilación); `log(0)` y el `log` de un número negativo dan un número
  negativo grande en lugar de un infinito, porque un infinito o un NaN se
  leerían como un valor etiquetado. El `sqrt` de un negativo es 0. La división
  por cero da igualmente un resultado finito (saturado). Consulta
  [NaN-boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md).
* `math.fmod(x, y)` toma el signo de `x`, como en el Lua real
  (`math.fmod(-7, 3)` es -1); el operador `%` toma el signo de `y` (2).
* `math.random()` está en [0, 1); `math.random(n)` es un entero en
  [1, n]; `math.random(m, n)` en [m, n]. `math.randomseed(x)` toma un
  argumento; un número negativo siembra como su valor absoluto (`-5` como `5`),
  y un valor que no es un número (una cadena, `nil`) siembra a partir del
  reloj. **No** hay `math.tointeger`, `math.type` ni `math.ult`;
  `math.maxinteger` y `math.mininteger` solo existen con `--int`. Leer un
  nombre de `math` que no existe compila, y detiene el cartucho con `ATTEMPT TO INDEX A
  NON-TABLE VALUE`; llamarlo es un error de compilación.
* `math.huge` vale unos 3,4e15, no el mayor float32 (3,4e38).
* `modf` y `frexp` devuelven dos valores.

### `string`

`byte char find format gsub len lower rep reverse sub upper`

| Función | Diferencia con el Lua real |
|---|---|
| `string.find(s, pat)` | **Solo búsqueda literal de subcadenas** (sin patrones, sin los argumentos `init`/`plain`); devuelve solo el índice inicial, no el final. |
| `string.gsub(s, pat, repl)` | **Sustitución literal de subcadenas** de cada aparición sin solapamiento; devuelve solo la cadena nueva (sin cuenta, sin límite `n`). |
| `string.format(fmt, ...)` | `%d %i %u %f %e %E %g %G %s %c %q %x %X %%`, indicadores `-` y `0`, anchura, `.precision`. Sin los indicadores `+`, espacio ni `#`, sin `%o`. |
| `string.byte(s [, i [, j]])`, `string.char(...)` | Como en Lua. `char` y `format` *no* están disponibles como métodos. |
| `string.sub(s, i [, j])` | Los índices negativos funcionan (`string.sub(s, -2)`). |
| `string.match`, `gmatch` | **No implementadas**: error de compilación. |

Los métodos funcionan sobre valores de cadena para `len sub upper lower rep byte find
reverse gsub`: `s:sub(2, #s)`, `("abc"):upper()`. Cualquier otro método sobre
un *literal* de cadena es un error de compilación que nombra la alternativa:
`("%d"):format(x)` da `string method ':format()' is not supported
(...); use string.format(fmt, ...) instead of (fmt):format(...)`. Sobre una
variable, la misma llamada (`s:format(x)`) no se diagnostica y detiene el
cartucho en tiempo de ejecución (`ATTEMPT TO INDEX A NON-TABLE VALUE`); usa la
forma con punto.
Las cadenas son inmutables y ocupan **una palabra por carácter**, así que
construir una cadena larga trozo a trozo usa una cantidad de memoria
cuadrática. Las cadenas usadas como claves de tabla se comparan por contenido.
Un carácter NUL se guarda internamente como la palabra 256 (`string.byte` lo
sigue devolviendo como 0).

### `table`

`concat insert move pack remove sort unpack`

* `table.insert(t, v)` / `table.insert(t, pos, v)`; `table.remove(t [, pos])`
  devuelve el valor eliminado.
* `table.sort(t [, comp])` ordena en el sitio; `comp(a, b)` devuelve true
  cuando `a` va antes que `b`.
* `table.concat(list [, sep [, i [, j]]])`.
* `table.pack(...)` fija `.n` a partir del número estático de argumentos; no
  puede reenviar el `...` propio de una función que la contenga.
* `table.unpack(t [, i [, j]])` se expande por completo donde se aceptan
  valores múltiples (último argumento, `return`, constructor); en otros sitios
  solo da el primer valor. No hay un `unpack` global en el modo nativo.

## Ensamblador en línea

```lua
local speed = 5.0
__asm__("MOV R0, {speed}\nFADD R0, 1.5\nMOV {speed}, R0")
__rawasm__("WAIT")
```

Ambas toman **un literal de cadena** (escribe los saltos de línea como `\n`), y
sustituyen `{name}` por el operando de memoria de esa variable: `[BP - n]` para
una local, `[BP + n]` para un parámetro, `[var_name]` para una global. Una
local capturada por una clausura contiene un puntero a su caja en lugar del
valor.

| | Comportamiento |
|---|---|
| `__asm__("...")` | El compilador guarda los registros y el puntero de pila que estaba usando y los restaura después; los cambios de registros dentro de la «burbuja» se pierden fuera de ella. Son barandillas, no una red de seguridad. |
| `__rawasm__("...")` | Se copia tal cual en la salida, sin ninguna protección. Es como están escritas las propias pruebas del compilador (etiquetas como `__debug1:` para puntos de ruptura en v32sim). |

Una función cuyo cuerpo contiene ensamblador en línea no recibe la pista
`returns=` para el optimizador v32opt, ya que el compilador no puede ver lo que
hace el ensamblador. Ten en cuenta la [regla de las constantes del ensamblador](#ioportsspu):
nombres como `SPU_Command` solo se aceptan como operandos de `IN`/`OUT`. El
conjunto de instrucciones está en la
[referencia del hardware](../../asmref.es.md), y el
[capítulo 16](../16-advanced-features.es.md) tiene ejemplos desarrollados.

## Módulos de biblioteca

Los `lib/*.lua` son fuentes de Lua normales, adaptaciones de las cabeceras de
la biblioteca de C oficial de Vircon32. **No** añaden ninguna magia del
compilador: `--#include "name.lua"` inserta el texto antes del análisis, y se
buscan en el directorio del archivo que los incluye, en el directorio de
trabajo, en cada entrada de la variable de entorno `V32LUA_INCLUDE`, después en
la ubicación de instalación
(`/usr/local/Vircon32/v32tools/include/v32lua` por defecto) y, por último, en
`include/v32lua` junto al ejecutable del compilador. Cada archivo se incluye
como mucho una vez. Todo lo que definen es global, así que solo cuestan
espacio de código por lo que incluyas, y son posibles los choques de nombres
con tus propias funciones (gana la última definición). Los siete compilan
juntos sin conflictos. Consulta el [capítulo 15](../15-libraries-and-structure.es.md).

### `video.lua` (de `video.h`)

Se compila directamente a escrituras en `ioports.gpu.*`: sin más coste en
tiempo de ejecución que los `OUT`.

| Nombre | Significado |
|---|---|
| `VIRCON32_BLEND_ALPHA`, `_ADD`, `_SUBTRACT` | `0x20`, `0x21`, `0x22`. |
| `select_texture(id)`, `select_region(id)` | Escriben el puerto. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | Se aplica a la región seleccionada. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Punto de anclaje arriba a la izquierda. |
| `define_region_center(minX, minY, maxX, maxY)` | Punto de anclaje en el centro (división entera entre 2). |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | Define `elementsX * elementsY` regiones iguales con ids consecutivos, fila a fila, a partir del rectángulo de la primera región; `gap` es la separación entre regiones en ambas direcciones. |

### `audio.lua` (de `audio.h`)

Envoltorios al estilo de C de «seleccionar y luego actuar» sobre
`ioports.spu.*`. Un complemento de `music.*` / `sfx.*`, no un sustituto:
pierdes la contabilidad de canales, y la regla del orden de los puertos la
tienes que seguir tú.

| Nombre | Significado |
|---|---|
| `sound_channels` = 16; `channel_stopped` / `channel_paused` / `channel_playing` = `0x40` / `0x41` / `0x42` | Constantes. |
| `select_sound(id)`, `select_channel(id)`, `get_selected_sound()`, `get_selected_channel()` | Acceso a los puertos. |
| `set_sound_loop(b)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Ajustes de bucle del sonido seleccionado. |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(b)` | Canal seleccionado; los dos últimos deben ir después de `play_channel`. |
| `assign_channel_sound(ch, snd)` | Selecciona el canal y asigna; se descarta salvo que el canal esté detenido. |
| `get_channel_speed(ch)`, `get_channel_position(ch)`, `get_channel_state(ch)` | Seleccionan y leen. |
| `set_global_volume(v)`, `get_global_volume()` | 0-2. |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Seleccionan y dan la orden. |
| `pause_all_channels()`, `stop_all_channels()`, `resume_all_channels()` | Órdenes para todos los canales. |
| `play_sound_in_channel(snd, ch)` | Selecciona, asigna, reproduce. |
| `play_sound(snd)` | Busca el primer canal *detenido* de 0-15 (hasta 16 lecturas de puerto), reproduce allí y devuelve el canal o `-1`. A diferencia de `sfx.play`, sí puede repartir el canal 0. |

### `time.lua` (de `time.h`)

| Nombre | Significado |
|---|---|
| `frames_per_second` = 60, `frame_time` = 1/60 | Constantes. |
| `get_cycle_counter()`, `get_frame_counter()`, `get_date()`, `get_time()` | Los puertos en bruto. |
| `end_frame()` | `system.wait()`. |
| `translate_date(date)` | De fecha empaquetada a tabla `{year, month, day}`. Años bisiestos: divisibles entre 4 y no entre 100 (sin la excepción del 400, a diferencia de `system.date()`). |
| `translate_time(time)` | De segundos desde la medianoche a `{hours, minutes, seconds}`. |
| `sleep(frames)` | Espera activa de ese número de fotogramas con `system.wait()`. |

### `memcard.lua` (de `memcard.h`)

Aquí las tablas se indexan **desde 0** por convención, para reflejar la
aritmética de punteros de C. Los tamaños van en palabras.

| Nombre | Significado |
|---|---|
| `card_is_connected()` | `ioports.mem.connected`. |
| `card_read_data(dest, offset, size)`, `card_write_data(src, offset, size)` | Copian palabras entre una tabla y las posiciones de la tarjeta `offset...`. |
| `SIGNATURE_WORDS` = 20 | |
| `card_read_signature(sig)`, `card_write_signature(sig)`, `card_signature_matches(sig)`, `card_is_empty()` | Un bloque de 20 palabras de «esta tarjeta es mía», **trasladado a las posiciones 0..19** de la zona de datos para que no choque con `memcard.title()`. No es compatible byte a byte con la firma de una compilación en C. Guarda tus propios datos en la posición 20 o posteriores. |

### `string.lua` (de `string.h`, funciones de caracteres)

Basadas en códigos de carácter (toman un entero como `string.byte(s, i)`, no
una cadena de un carácter). Sin puertos ni llamadas al entorno de ejecución.

| Nombre | Significado |
|---|---|
| `isdigit isxdigit isalpha isascii isalphanum islower isupper isspace` | Predicados; `islower`/`isupper` incluyen las letras de Windows-1252. |
| `tolower(c)`, `toupper(c)` | De código a código. |
| `strlen(s)`, `strcmp(a, b)`, `strncmp(a, b, n)` | Implementaciones reales sobre `string.len` / `string.byte`. |
| `itoa(value, buffer, base)` | Devuelve el texto (bases 2-16); también acepta `itoa(value, base)`. Exacta para todo int32 que se pueda expresar. |
| `ftoa(value, buffer)` | Devuelve texto con hasta 5 dígitos fraccionarios y sin ceros finales. |
| `strcpy strncpy strcat strncat` | **Funciones vacías** (*stubs*): imprimen "NOT IMPLEMENTED" en la esquina superior izquierda. Usa `=` y `..`. |

### `math.lua` (de `math.h`)

Nombres simples al estilo de C que pasan directamente a `math.*`: `pi`,
`INT_MIN`, `INT_MAX`, `fmod min max abs fmin fmax fabs floor ceil sin cos tan asin
acos atan2 sqrt pow exp log`. No hay `round`: `floor(x + 0.5)` no se ofrece a
propósito, porque difiere del `ROUND` del hardware con los números negativos.
Definir `min`, `max`, `abs` y similares como globales puede ocultar cosas que
hayas escrito tú.

### `misc.lua` (de `misc.h`)

| Nombre | Significado |
|---|---|
| `rand()`, `srand(seed)` | `ioports.rng.value` / `.seed` en bruto: valores de 32 bits sin acotar, a diferencia de `math.random`. |
| `memset memcpy memcmp malloc calloc realloc free` | **Funciones vacías** que imprimen "NOT IMPLEMENTED"; no hay punteros en bruto. |

(`misc.lua` afirma también que un `exit()` a secas se compila a `HLT` en el
modo nativo; no es así: consulta
[Código fuente frente a documentación](#código-fuente-frente-a-documentación).
Usa `system.halt()`.)

## Indicaciones para el compilador

Las líneas `--#` son comentarios de Lua normales que el compilador lee como
ajustes del cartucho. Ponlas al principio (y `--#api` / `--#p8` *antes* de
cualquier sintaxis exclusiva de PICO-8, ya que el analizador léxico necesita
saberlo). Una opción de la línea de órdenes con el mismo nombre tiene prioridad
sobre la indicación, y una indicación sobre los valores por defecto de
`inc/config.h`. El proceso de compilación, el XML y los scripts generados están
en el [capítulo 4](../04-build-pipeline.es.md). Un `--#texture`, `--#sound`,
`--#tilemap` o `--#include` que el compilador no puede leer (una ruta sin
comillas o con comillas simples, unas comillas sin cerrar) es un error; un
`--#title` o `--#rate` mal formado y un nombre de indicación desconocido son
avisos, y la indicación se ignora.

| Indicación | Argumento | Se aplica a | Opción de CLI | Notas |
|---|---|---|---|---|
| `--#title` | `"text"` | todas | `--title` | Comillas obligatorias. |
| `--#titleopt` | `"text"` | todas | `--titleopt` | Título del cartucho gemelo optimizado; por defecto, el título más ` [optimized]`. |
| `--#no-diff-opt-title` | ninguno | todas | `--no-diff-opt-title` | El cartucho optimizado conserva el mismo título. |
| `--#version` | `"1.2"` | todas | ninguna | Versión del cartucho en el XML. |
| `--#texture` | `NAME "path.png"` | nativa | ninguna | Añade una textura; `NAME` se convierte en una global que contiene su índice (0, 1, ... en el orden del código fuente). Comillas obligatorias. Otros formatos de imagen se convierten con [MEDIAtoVIRCON](../04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon). PICO-8 reserva la textura 0, TIC-80 las texturas 0-16. |
| `--#sound` | `NAME "path.wav"` | nativa | ninguna | Añade un sonido; `NAME` contiene su índice. Los WAV deben ser de 44100 Hz, 16 bits y estéreo para `wav2vircon`; otros formatos de sonido se convierten con MEDIAtoVIRCON. |
| `--#tilemap` | `NAME "path.csv"` o `NAME "path.tmx" ["Layer"]`, o `NAME "path.vmap" WIDTH [HEIGHT]` | nativa | ninguna | Incrusta un mapa de tiles. Ruta relativa a la carpeta del archivo fuente. Declarar un nombre dos veces es un error. |
| `--#include` | `"file.lua"` | todas | ninguna | Inserción textual antes del análisis; orden de búsqueda más arriba. |
| `--#api` | `"pico8"`, `"tic80"` o `"vircon32"` | todas | `--api` | Los mismos valores que la opción (`native` y `v32` también significan la API nativa). |
| `--#p8` | `"cart.p8"` | PICO-8 | ninguna | Toma sprites, indicadores, mapa y sonido de un `.p8`; implica `--#api "pico8"`. |
| `--#rate` | `11025`, `22050`, `44100` | PICO-8, TIC-80 | `--rate` | Frecuencia de muestreo del sonido sintetizado. `--#p8rate` es el nombre antiguo. |
| `--#bezel` | `off`, `on` o `"art.png"` | PICO-8 | `--bezel`, `--no-bezel` | Paneles laterales. |
| `--#fast-circles` | ninguno | PICO-8, TIC-80 | `--fast-circles` | |
| `--#gc` | `none`, `arena` o `marksweep` | todas | `--gc` | [Arenas](#arenas) o el [recolector de basura](#recolector-de-basura). |
| `--#gc-check` | ninguno | todas | `--gc-check` | Necesita `arena`. |
| `--#int`, `--#float` | ninguno | nativa | `--int`, `--float` | [Modo entero](../16-advanced-features.es.md#modo-entero---int); float es el valor por defecto. |
| `--#assembler` | `"v32as"` | todas | `--assembler`, `--v32as` | El ensamblador que ejecutan los scripts de compilación. |
| `--#allow-float-as-clearcolor` | ninguno | nativa, TIC-80 | `--allow-float-as-clearcolor` | |
| `--#keyboard` | `0`-`3` | todas | `--keyboard` | Puerto de mando del teclado; 2 por defecto. |
| `--#mouse` | `0`-`3` | todas | `--mouse` | Puerto de mando del ratón; 3 por defecto. |
| `--#skip-fn` | `name1, name2` | sobre todo TIC-80 | `--skip-fn` | Compila esas funciones con el cuerpo vacío. |
| `--#hook-fn` | `fn=hook[, ...]` | todas | `--hook-fn` | Inserta `if hook(params) then return end` al principio de `fn`. |
| `--#bdr-step` | `N` | TIC-80 | `--bdr-step` | Llama a `BDR` cada N filas. |

Solo en la línea de órdenes (sin indicación): `-o`, `-b` (compilación de BIOS,
solo API nativa), `-g`, `-v`, `-w`, `--titleopt`, `--xml-preserve-paths`,
`--build-scripts`, `--build-script-dir`, `-MD`, `-MF`,
`--no-build-scripts`, `--tic80-commit`, `--no-hints`, `--no-inline`,
`--no-direct-calls`, `--no-runtime-trim`, `--runtime-trim-stats`,
`--gc-stress`. Ejecuta el compilador con `--help` para ver la lista completa.

## Lo que no está disponible

| Falta | Qué ocurre | En su lugar |
|---|---|---|
| `printf` | Error de compilación que nombra la alternativa. | `print(x, y, string.format(...))` |
| `pcall`, `error`, `assert`, `select`, `next`, `unpack`, `exit`, `load`, `dofile`, `require` | Error de compilación `Undeclared function`. | Devuelve códigos de error; `table.unpack`; `system.halt()`; `--#include` |
| `string.match`, `string.gmatch`, otros `string.*` y `math.*` desconocidos | Error de compilación ("Unknown string method" / "Unknown math function"). | Bucles con `string.find` / `string.sub` |
| metamétodos `__add`, `__eq`, `__lt`, `__concat`, `__unm` | Se ignoran sin avisar. | Métodos con nombre |
| `os.*`, `io.*`, `coroutine.*`, `debug.*`, `utf8.*`, `package.*` | Error de compilación que nombra la alternativa (no afecta a un programa que define su propia global con ese nombre). | `system.*`, `print`, `memcard.*`; reestructurar como máquinas de estados |
| Recolección de basura | Ninguna por defecto; entonces `collectgarbage()` es un error de compilación. | Reutiliza tablas, [arenas](#arenas), o el [recolector](#recolector-de-basura) de `--gc marksweep` |
| Enteros | Todo número es float32; los enteros por encima de 2^24 no son exactos. | Divide los valores grandes, o compila con [`--int`](../16-advanced-features.es.md#modo-entero---int) |

El compilador informa de las lecturas de `os`, `io`, `coroutine`, `debug`,
`utf8` y `package` (las tres últimas desde `20261128-dev`), incluido un
`if os then` a secas, salvo que el propio programa defina ese nombre:

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
```

```text
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
```

> [!WARNING]
> Los casos silenciosos son los peligrosos. Cualquier otra llamada con punto
> que el compilador no reconozca (`foo.bar()`, un `sytem.wait()` mal escrito)
> se convierte en una búsqueda normal en una tabla global. En la API *nativa*
> el compilador sí comprueba `system.*`, `string.*`, `math.*` e `ioports.*` e
> informa de los nombres desconocidos, pero un prefijo equivocado pasa
> desapercibido.

**Con `--#api "pico8"` o `"tic80"`**, `ioports.*`, `system.*`, `arena.*`,
`kbd.*` y `mouse()` siguen funcionando, pero el resto de este documento no:
`spr`, `btn`, `print`, `rect`, `rectfill`, `color`, `key` y similares pasan a
ser las funciones propias de esa consola, `rgba` / `hex` / `color` (nativas)
no están declaradas, y las llamadas a `music.*`, `sfx.*`, `tilemap.*` y
`memcard.*` compilan sin error como búsquedas en tablas que no llevan a nada
(solo se rechaza `memcard[...]`). No mezcles las API en un mismo programa.

## Código fuente frente a documentación

Diferencias encontradas al escribir esta referencia. La fuente de verdad es el
compilador; estos son sitios en los que un documento del proyecto original o
un comentario del árbol dice otra cosa.

* **`tonumber(s, base)` existe.** Un comentario en el código fuente de la
  intrínseca dice que no hay argumento de base; el código que hay debajo lo
  implementa.
* **`exit()` en el modo nativo.** `lib/misc.lua` dice que un `exit()` a secas
  se compila a `HLT`. En el modo nativo `exit` no está declarado (solo lo tiene
  la capa de TIC-80, con una semántica distinta y diferida).
* **`print` con argumentos de más** ignora los sobrantes sin evaluarlos.

## Un programa que usa casi todo

[`examples/api-tour/api_tour.lua`](../examples/api-tour/api_tour.lua)
declara una textura, dos sonidos y un mapa de tiles, construye tres regiones,
dibuja el mapa, mueve y rota un sprite con el mando, reproduce un efecto,
dibuja un HUD translúcido y guarda en la tarjeta de memoria. Regenera sus
recursos provisionales con `python3 make_assets.py` y después compila (desde
cualquier directorio: la ruta del mapa de tiles es relativa al archivo fuente):

```sh
cd examples/api-tour
v32lua -o obj/api_tour.asm api_tour.lua
```

<details>
<summary>El listado completo</summary>

```lua
-- api_tour.lua: un pequeño programa que toca casi toda la API nativa.
--#title "Native API tour"
--#version "1.0"
--#texture SHEET "assets/sheet.png"
--#sound BLIP "assets/blip.wav"
--#sound LOOP "assets/loop.wav"
--#tilemap LEVEL "assets/level.csv"

local x     = 320
local y     = 180
local angle = 0

-- El compilador no crea las regiones: define cada una escribiendo en puertos.
local function region(id, x0, y0, x1, y1)
    ioports.gpu.region = id
    ioports.gpu.minX = x0       -- también fija hotX/hotY al mismo valor
    ioports.gpu.minY = y0
    ioports.gpu.maxX = x1
    ioports.gpu.maxY = y1
end

function init()
    ioports.gpu.texture = SHEET
    region(0, 0, 0, 15, 15)     -- nave
    region(1, 16, 0, 31, 15)    -- tile de pared
    region(2, 32, 0, 47, 15)    -- tile de suelo
    music.play(LOOP, 0, true, 0.4)
end

function game_loop()
    ioports.gpu.clear(16, 16, 48)

    -- 20 x 12 celdas, separadas 32 px; cada región de 16 x 16 se dibuja a su
    -- tamaño natural, pegada a la esquina superior izquierda de su celda
    tilemap.render(LEVEL, 0, 0, 20, 12, 0, 0, 32, 32, 0)

    if btn(0) then x = x - 2 end            -- Izquierda
    if btn(1) then x = x + 2 end            -- Derecha
    if btn(2) then y = y - 2 end            -- Arriba
    if btn(3) then y = y + 2 end            -- Abajo
    if btn(9)  then angle = angle - 3 end   -- L
    if btn(10) then angle = angle + 3 end   -- R
    if btnp(5) then sfx.play(BLIP) end      -- A

    spr(0, x, y, 2, 2, angle)               -- con zoom + rotado
    rectfill(8, 8, 8 + 100, 8 + 20, rgba(0, 0, 0, 160))
    print(12, 12, "x=" .. x .. " y=" .. y)

    if btnp(4) and ioports.mem.connected then   -- Start
        memcard.save(x, 0)
    end
end
```

</details>

---

← [16. Funciones avanzadas](../16-advanced-features.es.md) · [Índice](../README.es.md) · [B. API de PICO-8](pico8-api.es.md) →

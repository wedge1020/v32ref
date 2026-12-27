[English](starfall.md) | **Español** | [Français](starfall.fr.md)

# Starfall: el scroller que construye cada serie

Los tutoriales del scroller de las series de v32ref ([v32cxx](v32cxx/15-tutorial-scroller.es.md),
[v32lua](v32lua/12-tutorial-scroller.es.md), [v32cc](v32cc/12-tutorial-scroller.es.md),
[V32BASIC](V32BASIC/12-tutorial-scroller.es.md), [v32csharp](v32csharp/14-tutorial-scroller.es.md) y [v32as](v32as/13-tutorial-scroller.es.md)) están escritos en lenguajes distintos y con el estilo que sugiere cada
lenguaje: clases, arrays paralelos, structs de arrays, arrays de registros, pools dispuestos a mano. Pretenden ser **el mismo
juego**. Esta página es el acuerdo que deben cumplir: los números, las reglas y las pantallas. Si puedes
distinguir dos compilaciones jugándolas, una de ellas tiene un error, y esta página dice cuál.

La implementación de referencia es la de C++, [`v32cxx/examples/scroller`](v32cxx/examples/scroller/).
Si alguna vez esta página y ese código no coinciden, manda el código y esta página está mal.

> [!NOTE]
> Todo lo que sigue está en **píxeles del mundo** y **fotogramas** (60 por segundo), con el origen arriba a la izquierda,
> x hacia la derecha e y hacia abajo. Las posiciones de los objetos son sus **centros**; el punto de anclaje de un sprite
> también es su centro. Las cantidades son "por fotograma" salvo que se indique lo contrario.

## Contenido

- [Recursos compartidos](#recursos-compartidos)
- [Pantallas](#pantallas)
- [El mundo](#el-mundo)
- [El jugador](#el-jugador)
- [Enemigos](#enemigos)
- [Colisiones y daño](#colisiones-y-daño)
- [Oleadas](#oleadas)
- [Orden de juego dentro de un fotograma](#orden-de-juego-dentro-de-un-fotograma)
- [Sonido y música](#sonido-y-música)
- [El marcador en pantalla (HUD)](#el-marcador-en-pantalla-hud)
- [Una lista de comprobación de paridad](#una-lista-de-comprobación-de-paridad)

## Recursos compartidos

Todas las compilaciones usan **los mismos archivos de gráficos y sonido**, generados por la misma lógica de `make_assets.py` que la
compilación de C++, para que se vean y suenen igual por construcción:

| Archivo | Qué es |
|---|---|
| `sheet.png` | 18 regiones: 3 tiles de terreno (hierba 1, tierra 2, roca 3), la nave (3 fotogramas, 4-6), el dron (2 fotogramas, 7-8), el tanque (2 fotogramas, 9-10), el disparo del jugador (11), el disparo enemigo (12), la explosión (5 fotogramas, 13-17), el icono de vida (18) |
| `backdrop.png` | dos regiones: las estrellas (1, 640 x 360) y las montañas (2, 640 x 140) |
| `theme.wav` | el bucle de música |
| `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | los efectos |
| terreno 1 y 2 | dos mapas de 9 filas x 100 columnas de tiles de 40 x 40: `.` vacío, `=` hierba, `#` tierra, `R` roca |

Los rectángulos de las regiones y sus puntos de anclaje están en
[`v32cxx/examples/scroller/assets/layout.hpp`](v32cxx/examples/scroller/assets/layout.hpp). El punto de anclaje de cada sprite
es su centro. Los puntos de anclaje de los tiles de terreno son sus esquinas superiores izquierdas.

## Pantallas

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play1: START o A
    Play1 --> Play2: nivel superado
    Play2 --> End: nivel superado (YOU WIN)
    Play1 --> End: última vida perdida (GAME OVER)
    Play2 --> End: última vida perdida (GAME OVER)
    End --> Title: START
    Play1 --> Play1: START pausa y reanuda
    Play2 --> Play2: START pausa y reanuda
```

**Título.** Las estrellas y las montañas se desplazan despacio (velocidad de cámara 1.0). `STARFALL` en amarillo a escala 4,
centrado, con la parte superior en y = 110. `D-PAD: FLY    A: FIRE    START: PAUSE` en blanco a escala 1, centrado, y = 200
(cuatro espacios entre los grupos). `PRESS START` en blanco a escala 1, centrado, y = 260, mostrado mientras
`(frame / 30) % 2 == 0` (parpadea dos veces por segundo). START o A empieza el nivel 1 con puntuación 0 y 3 vidas.

**Juego.** El nivel, descrito más abajo. START pausa: el juego se congela (nada se mueve, nada se dibuja de otra forma)
y la música se pausa; START de nuevo reanuda ambos.

**Fin.** `YOU WIN` o `GAME OVER` en amarillo a escala 3, centrado, y = 110. `SCORE` en blanco a escala 1,
centrado, y = 190. La puntuación como seis dígitos rellenados con ceros en x = 290, y = 215. `PRESS START` en blanco a escala 1,
centrado, y = 280 (sin parpadear). START vuelve al título.

El texto usa la fuente de la BIOS (glifos de 10 x 20 píxeles a escala 1; la escala n multiplica ambos). "Amarillo" es el
`color_yellow` de la cabecera oficial, `0xFF00FFFF` (en el orden `0xAABBGGRR`: rojo y verde al máximo, azul a cero).

## El mundo

- El mapa tiene 100 columnas de 40 píxeles: **4000 píxeles** de ancho, y 9 filas: 360 píxeles de alto. No hay
  desplazamiento vertical.
- La cámara es la x del mundo del borde izquierdo de la pantalla. Empieza en 0 y se mueve a la derecha según la
  **velocidad de desplazamiento** del nivel en cada fotograma: **1.5** en el nivel 1 ("SECTOR 1") y **2.0** en el nivel 2 ("SECTOR 2"). Se
  detiene en `4000 - 640 = 3360`.
- **Capas de fondo**, dibujadas primero, de atrás hacia delante: las estrellas (región 1, parte superior en y = 0, se mueven a **0.1** de la
  cámara) y las montañas (región 2, parte superior en y = 220, se mueven a **0.35** de la cámara). Cada una mide 640 de ancho y
  se repite: se dibuja en `-offset` y, cuando `offset > 0`, otra vez en `640 - offset`, donde
  `offset = (int)(camera * factor) % 640`.
- **El suelo**: solo los tiles de las columnas que están en pantalla; los tiles vacíos se omiten.
  `first = (int)camera / 40`, `last = first + 16`, limitado a la última columna.
- **solid(x, y)**: el tile de la columna `(int)x / 40`, fila `(int)y / 40` no es `.`; fuera del mapa no es
  sólido.
- **ground_top(column)**: `row * 40` para la primera fila, desde arriba, cuyo tile en esa columna es hierba
  (`=`); `360` cuando la columna no tiene hierba.
- El nivel se **supera** cuando la cámara llega a 3360. En ese fotograma la cámara queda fijada ahí, suena el sonido
  de nivel superado y empieza un temporizador de 180 fotogramas; cuando se agota, empieza el siguiente nivel (o la pantalla final).
  Mientras tanto, la aparición de enemigos y el juego continúan.

## El jugador

| | |
|---|---|
| Inicio | centro en (camera + 100, 180); al inicio de un nivel y tras cada impacto |
| Movimiento | en cada fotograma `x += scroll + dx * 3`, `y += dy * 3`, donde dx y dy son -1, 0 o 1 según la cruceta. La nave va con la cámara y se mueve sobre ella |
| Límites | `x` en `[camera + 24, camera + 616]`, `y` en `[20, 340]` |
| Caja de colisión | semitamaño 18 x 9 |
| Sprite | los 3 fotogramas de llama de la nave, 4 fotogramas cada uno, en bucle |
| Disparo | mientras A está pulsado y el tiempo de recarga es 0: un disparo en (x + 24, y), recarga 7, sonido de disparo |
| Protección | 120 fotogramas tras cada aparición. Mientras `protection > 0` se decrementa primero, y la nave solo se dibuja cuando `(protection / 4) % 2 == 0` (parpadea); a 0 siempre se dibuja |
| Vidas | 3. La puntuación y las vidas pasan del nivel 1 al nivel 2 |

**Los disparos** se mueven `7 + scroll` por fotograma (así adelantan a la pantalla), tienen un semitamaño de 6 x 2 y mueren cuando
`x > camera + 640 + 20` o cuando su centro está en un tile sólido. Como máximo hay **24** vivos.

## Enemigos

Todos se dibujan con su sprite centrado en `(x - camera, y)`, y solo cuando
`x + half + 4 > camera and x - half - 4 < camera + 640`. Cuando un enemigo recibe un impacto, se **tiñe de rojo**
(`0xFF6060FF`) durante 4 fotogramas.

| | Dron | Tanque |
|---|---|---|
| Pool | 12 | 6 |
| Puntos de vida | 2 | 5 |
| Puntuación | 100 | 250 |
| Semitamaño | 13 x 12 | 19 x 15 |
| Movimiento | `x -= 1.2` por fotograma; `y = base_y + 32 * sin(phase)`, donde `phase` empieza en `spawn_x * 0.02` y crece 0.07 en cada fotograma **antes** de usarse | `x -= 0.4` por fotograma; **`y = ground_top((int)x / 40) - 15` en cada fotograma**, así que se apoya en el suelo y lo sigue |
| Animación | 2 fotogramas, 12 fotogramas cada uno | 2 fotogramas, 10 fotogramas cada uno |
| Salida | muere en silencio cuando `x < camera - 40` | muere en silencio cuando `x < camera - 60` |
| Dispara | no | `reload` empieza en 60 y se descuenta hasta 0; entonces, si la nave está viva, `tank.x - ship.x > 100` y el tanque está en pantalla (`camera < x < camera + 640`), lanza un **disparo enemigo** desde `(x, y - 14)` apuntando a la nave y pone `reload = 100` |

**La y de un tanque en la tabla de oleadas se ignora**: un tanque siempre está en el suelo.

**Disparos enemigos**: pool de 12, semitamaño 4 x 4, velocidad = el vector unitario hacia la nave en el momento de
disparar multiplicado por **2.5** (píxeles del mundo por fotograma), sin gravedad. Mueren cuando salen de la pantalla (no se cumple `camera - 8 < x <
camera + 640 + 8`), cuando `y < 0` o `y > 360`, o en un tile sólido.

**Explosiones**: pool de 12, 5 fotogramas de 4 ticks (20 fotogramas); después se libera la posición.

## Colisiones y daño

Las cajas se solapan cuando `|dx| < half_w_a + half_w_b` y `|dy| < half_h_a + half_h_b`.

| Pareja | Resultado |
|---|---|
| Nave contra terreno | la nave recibe un impacto cuando cualquiera de estos puntos es sólido: `(x+18, y)`, `(x-18, y-8)`, `(x-18, y+8)`, `(x, y+11)`, `(x, y-11)` |
| Disparo contra dron, disparo contra tanque | el enemigo recibe 1 de daño, el disparo muere, y un disparo alcanza como mucho a un enemigo (el primero que se encuentre, drones antes que tanques) |
| Nave contra dron, tanque, disparo enemigo | lo otro recibe 5 de daño (así que muere) y la nave recibe un impacto; la comprobación se hace en tres pasadas separadas (drones, luego tanques, luego disparos enemigos), y cada pasada se detiene en el primer objeto que se solape, así que un fotograma puede destruir como mucho uno de cada tipo. El enemigo se destruye incluso mientras la nave está protegida (solo se omite la pérdida de vida), y todo el paso se omite cuando la nave está muerta |

Un enemigo que llega a 0 puntos de vida muere en el acto: una explosión en su posición (con el sonido de explosión) y se suma su
puntuación. Un disparo enemigo que recibe daño simplemente muere.

**La nave recibe un impacto** (y no pasa nada si está protegida o ya muerta): una explosión en la nave, el
sonido de daño, una vida menos. Sin vidas restantes la nave desaparece, el nivel se **pierde** y, tras 150 fotogramas,
la pantalla final muestra `GAME OVER`. En caso contrario reaparece en (camera + 100, 180), protegida durante 120 fotogramas.

## Oleadas

Un nivel es su mapa, su velocidad de desplazamiento y una lista de oleadas ordenada por x. Una oleada es
`(x, kind, count, y, gap)`: cuando el **borde derecho de la pantalla más 60** alcanza `x`
(`camera + 640 + 60 >= x`), se lanzan `count` enemigos de ese tipo, el primero en la x del mundo = `x`, los siguientes
`gap` píxeles más a la derecha, todos a la altura `y` (los tanques la ignoran). Cuando un pool no tiene posiciones libres, el resto de
la oleada se omite. Pueden lanzarse varias oleadas en un mismo fotograma.

**Nivel 1** (SECTOR 1, desplazamiento 1.5):

| x | tipo | cantidad | y | separación |
|---|---|---|---|---|
| 700 | dron | 4 | 150 | 50 |
| 1000 | dron | 3 | 120 | 60 |
| 1150 | tanque | 1 | - | - |
| 1400 | dron | 5 | 180 | 45 |
| 1700 | tanque | 1 | - | - |
| 1800 | dron | 4 | 130 | 55 |
| 2050 | dron | 4 | 200 | 55 |
| 2250 | tanque | 2 | - | 140 |
| 2600 | dron | 6 | 150 | 40 |
| 2900 | tanque | 1 | - | - |
| 3050 | dron | 5 | 120 | 45 |
| 3200 | dron | 5 | 200 | 45 |
| 3400 | tanque | 2 | - | 160 |

**Nivel 2** (SECTOR 2, desplazamiento 2.0):

| x | tipo | cantidad | y | separación |
|---|---|---|---|---|
| 700 | dron | 5 | 140 | 40 |
| 900 | tanque | 2 | - | 120 |
| 1100 | dron | 6 | 190 | 35 |
| 1350 | dron | 6 | 120 | 35 |
| 1500 | tanque | 2 | - | 100 |
| 1800 | dron | 7 | 160 | 35 |
| 2000 | tanque | 3 | - | 100 |
| 2300 | dron | 6 | 130 | 40 |
| 2300 | dron | 6 | 200 | 40 |
| 2700 | tanque | 3 | - | 110 |
| 2900 | dron | 8 | 160 | 30 |
| 3150 | dron | 6 | 120 | 35 |
| 3300 | dron | 6 | 210 | 35 |
| 3450 | tanque | 3 | - | 120 |

## Orden de juego dentro de un fotograma

1. Leer los mandos.
2. `update` de la escena de juego: si se pulsó START, alternar la pausa; si está en pausa, parar aquí.
3. Si el nivel está superado o perdido, hacer avanzar su temporizador. Mover la cámara (o, al final, fijarla, y arrancar
   una sola vez el temporizador y el sonido de nivel superado).
4. Lanzar las oleadas que tocan.
5. Actualizar la nave (si está viva), luego los tanques, drones, disparos, disparos enemigos y explosiones, en ese orden.
6. Colisiones: nave contra terreno; disparos contra drones; disparos contra tanques; luego, si la nave está viva, nave contra drones,
   tanques y disparos enemigos.
7. Cuando se haya agotado el temporizador de fin, cambiar de pantalla.
8. Borrar la pantalla a negro y dibujar: estrellas, montañas, suelo, tanques, drones, disparos, disparos enemigos,
   explosiones, la nave (si está viva) y el HUD.

## Sonido y música

- La música es `theme.wav`, en bucle, en su propio canal a volumen **0.7**. **Empieza desde el principio
  cada vez que comienza un nivel**, se detiene cuando un nivel termina, se pausa con el juego y se reanuda donde estaba.
- Efectos: disparo **0.35**, explosión **0.6**, daño **0.8**, nivel superado **0.7** (1.0 es el volumen grabado). Un efecto toma
  un canal de efectos libre y se descarta cuando todos están ocupados.
- Las pantallas de título y de fin son silenciosas.

## El marcador en pantalla (HUD)

Texto blanco a escala 1, sobre la acción: `SCORE` en (10, 6); la puntuación como seis dígitos rellenados con ceros en
(70, 6); un **icono de vida** (región 18, centrado) por cada vida restante en x = `300 + 26 * i`, y = 16; el
nombre del nivel (`SECTOR 1`, `SECTOR 2`) alineado a la derecha para terminar en x = 630, y = 6.

## Una lista de comprobación de paridad

Cuando escribas o cambies una compilación, juega el primer nivel y comprueba:

- [ ] Los tanques **se apoyan en el suelo**, siguen las pendientes y te disparan cuando estás a más de 100 píxeles
      por delante de ellos.
- [ ] Los drones ondulan siguiendo un seno de 32 píxeles, desfasados respecto a sus vecinos.
- [ ] La música empieza con el nivel y se pausa con START.
- [ ] Un disparo mata a un dron en 2 impactos y a un tanque en 5; una colisión los mata en el acto.
- [ ] Los impactos producen un destello rojo; tu nave parpadea durante dos segundos tras un impacto.
- [ ] La cámara se detiene al final del mapa, suena el sonido de nivel superado y tres segundos después empieza el nivel 2
      con tu puntuación y tus vidas (tras el nivel 2: `YOU WIN`).
- [ ] Ambos niveles usan los mismos gráficos; el nivel 2 es más rápido y tiene más acción.

---

[presentación general de v32ref](README.es.md) · las series de tutoriales: [v32as](v32as/README.es.md), [v32cc](v32cc/README.es.md), [v32cxx](v32cxx/README.es.md), [v32csharp](v32csharp/README.es.md), [v32lua](v32lua/README.es.md), [V32BASIC](V32BASIC/README.es.md), [v32sim](v32sim/README.es.md)

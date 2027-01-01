[English](10-tutorial-pong.md) | **Español** | [Français](10-tutorial-pong.fr.md)

# Tutorial: Pong

Pong es el juego completo más suave que existe: dos palas, una pelota, un marcador. Eso lo
convierte en un buen primer proyecto, porque casi todo lo que necesitas aprender es *cómo funciona
la consola*, no cómo funciona el juego. En este capítulo lo construyes en ocho pasos pequeños, y
después de casi todos tienes un programa que compila y muestra algo nuevo en pantalla.

Conocerás el modelo de fotogramas (`game_loop()`), dibujar sin ninguna textura (`rectfill()` y
`print()`), leer dos mandos, una pequeña máquina de estados, colisiones de caja contra caja, un
rival controlado por el ordenador y efectos de sonido. El juego terminado está en
[`examples/pong/pong.lua`](examples/pong/pong.lua).

> [!NOTE]
> Todo lo que sigue se comprobó compilando con v32lua `20270101-release`.

## Contenido

- [El modelo de fotogramas en dos minutos](#el-modelo-de-fotogramas-en-dos-minutos)
- [Paso 1: una pista vacía](#paso-1-una-pista-vacía)
- [Paso 2: palas y dos mandos](#paso-2-palas-y-dos-mandos)
- [Paso 3: una pelota que rebota en las paredes](#paso-3-una-pelota-que-rebota-en-las-paredes)
- [Paso 4: colisiones con las palas, ángulos y aceleración](#paso-4-colisiones-con-las-palas-ángulos-y-aceleración)
- [Paso 5: estados, saque y puntuación](#paso-5-estados-saque-y-puntuación)
- [Paso 6: un rival controlado por el ordenador](#paso-6-un-rival-controlado-por-el-ordenador)
- [Paso 7: efectos de sonido](#paso-7-efectos-de-sonido)
- [Paso 8: limpieza, o lo que cuesta un marcador](#paso-8-limpieza-o-lo-que-cuesta-un-marcador)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El modelo de fotogramas en dos minutos

Una Vircon32 dibuja 60 fotogramas por segundo. La CPU ejecuta 15 millones de ciclos por segundo,
así que un fotograma son **250.000 ciclos** de trabajo, y la GPU puede rellenar en ese tiempo
unas nueve pantallas de píxeles (las cifras están en la
[referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)). Nada de lo que dibujas se
queda en pantalla por sí solo: el patrón habitual es borrar la pantalla y volver a dibujarlo todo,
en cada fotograma.

v32lua te da dos formas de organizar eso. En este tutorial usamos la más sencilla: define una
función llamada `game_loop()`, y el compilador pone el bucle a su alrededor.

```mermaid
flowchart TD
    A["encendido"] --> B["se inicializan las variables globales"]
    B --> C["init() se ejecuta una vez, si la escribiste"]
    C --> D["game_loop()"]
    D --> E["WAIT: dormir hasta que empiece el siguiente fotograma"]
    E --> D
```

El `WAIT` es lo que mantiene el juego a 60 fotogramas por segundo: tu función hace su trabajo, y
después la CPU espera sin hacer nada hasta que la consola empieza el siguiente fotograma. Si tu
función alguna vez necesita más de 250.000 ciclos, el `WAIT` simplemente llega tarde y el juego se
ralentiza. (La alternativa es escribir `main()` y tu propio
`while true do ... system.wait() end`; consulta
[06-game-loop-and-timing.md](06-game-loop-and-timing.es.md) para ambas, y para saber cómo medir tu
uso de ciclos con `system.cycles()`.)

Dos consecuencias dan forma a todo el código de este capítulo:

* **El tiempo se cuenta en fotogramas.** No hay reloj por el que multiplicar. Una velocidad son
  «píxeles por fotograma», una espera son «fotogramas que esperar». Como la consola siempre va a
  60 fotogramas por segundo, esto es exacto, y mucho más sencillo que el código de tiempo delta de
  otras plataformas.
* **Una llamada, un fotograma.** `game_loop()` debe *actualizar* el juego y después *dibujarlo*,
  rápido, y retornar. Nunca hagas un bucle dentro esperando a que pase algo; la pantalla no se
  redibujaría.

## Paso 1: una pista vacía

Empieza con el programa más pequeño que muestre algo:

```lua
--#title "Pong"

SCREEN_W = 640
SCREEN_H = 360

function game_loop()
    ioports.gpu.clear(0xFF281810)           -- fondo azul oscuro (0xAABBGGRR: el azul es 0x28)

    -- línea central discontinua: trazos de 12 px cada 24 px
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end
```

Qué está pasando:

* `--#title "Pong"` es una **indicación**: un comentario de Lua que v32lua lee como metadatos del
  cartucho. Se convierte en el título en el XML del cartucho. (Más adelante aparecen más
  indicaciones; están todas en [04-build-pipeline.md](04-build-pipeline.es.md).)
* `SCREEN_W` y `SCREEN_H` son variables globales normales. Lua no tiene constantes; escribirlas en
  mayúsculas es solo una convención. La pantalla de Vircon32 mide 640 por 360 píxeles.
* `ioports.gpu.clear(color)` fija el color de borrado y limpia la pantalla. Los colores son
  palabras de 32 bits en el orden `0xAABBGGRR`: alfa, azul, verde, rojo. El canal rojo es el byte
  *bajo*, lo que sorprende a quien está acostumbrado a `#RRGGBB`. Así que `0xFF281810` es opaco,
  con azul `0x28`, verde `0x18` y rojo `0x10`: un azul oscuro.
* `rectfill(x1, y1, x2, y2, color)` rellena un rectángulo entre dos esquinas, **ambas incluidas**.
  `rectfill(318, y, 321, y + 11)` mide 4 píxeles de ancho (318, 319, 320, 321) y 12 de alto. Sin
  argumento de color, el rectángulo es blanco opaco. No hace falta ninguna textura: `rectfill()`
  toma prestado un píxel blanco de la BIOS y lo estira.
* El bucle `for y = 0, SCREEN_H - 1, 24` es un `for` numérico normal con paso.

**Ahora deberías ver** una pantalla azul oscuro con una línea gris discontinua por el centro, y
nada moviéndose. Es el modelo de fotogramas funcionando: la función se ejecuta 60 veces por
segundo y redibuja la misma imagen cada vez.

> [!TIP]
> Los colores literales como `0xFF606060` se escriben directamente en la llamada. Un color
> guardado en una *variable* es más delicado, porque los números de Lua son floats de 32 bits y no
> pueden contener exactamente todas las palabras de color de 32 bits. Cuando necesites un color
> calculado, usa `rgba(r, g, b)`; consulta [07-graphics.md](07-graphics.es.md). A Pong le bastan los
> literales.

## Paso 2: palas y dos mandos

Ahora divide el fotograma en dos tareas, `update()` y `draw()`, y añade las palas.

```lua
PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

paddle_y = { 148, 148 }       -- borde superior de cada pala (índice = jugador)

function move_paddle(player, dir)
    local y = paddle_y[player] + dir * PADDLE_SPEED
    if y < 0 then y = 0 end
    if y > SCREEN_H - PADDLE_H then y = SCREEN_H - PADDLE_H end
    paddle_y[player] = y
end

function read_dir(player)
    local pad = player - 1                  -- jugador 1 -> mando 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Arriba
    if btn(3, pad) then dir = dir + 1 end   -- Abajo
    return dir
end

function update()
    move_paddle(1, read_dir(1))
    move_paddle(2, read_dir(2))
end

function draw()
    ioports.gpu.clear(0xFF281810)
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function game_loop()
    update()
    draw()
end
```

(Las constantes `SCREEN_W` y `SCREEN_H` del paso 1 se quedan como estaban.)

* **Por qué `update()` y `draw()` van por separado.** `game_loop()` no es más que el pegamento.
  Mantener la lógica y el dibujo separados significa que puedes cambiar el aspecto de algo sin
  tocar cómo se comporta y, como veremos en el paso 5, el dibujo puede depender del estado
  mientras la lógica sigue ordenada.
* **Las tablas empiezan en 1.** `paddle_y = { 148, 148 }` crea una tabla cuyos elementos son
  `paddle_y[1]` y `paddle_y[2]`, así que un número de jugador puede indexarla directamente. (El
  índice 0 también funciona como clave normal si alguna vez lo necesitas.)
* **`btn(id, pad)`** es verdadero mientras un botón está pulsado. Los ids siguen el orden del
  hardware: 0 Izquierda, 1 Derecha, 2 Arriba, 3 Abajo, 4 Start, 5 A, 6 B, 7 X, 8 Y, 9 L, 10 R. El
  segundo argumento elige uno de los cuatro mandos (de 0 a 3), así que el jugador 1 es el mando 0
  y el jugador 2 el mando 1. Leer un mando que no está enchufado debería leerse simplemente como
  «no pulsado». Hay más sobre la entrada en [08-input.md](08-input.es.md).
* **Limitar el rango.** La `y` de la pala es su borde superior, así que el mayor valor sensato es
  `SCREEN_H - PADDLE_H`. Limitar la nueva posición después de moverla es más sencillo y seguro que
  comprobar antes.
* **De nuevo, dibujar con esquinas inclusivas.** Una pala en `y` cubre las filas de `y` a
  `y + PADDLE_H - 1`. Olvidar el `- 1` dibuja cada caja un píxel más grande; es el error clásico
  de `rectfill()`.

**Ahora deberías ver** dos barras blancas a izquierda y derecha. Arriba y Abajo en el mando 0
mueven la izquierda; en el mando 1, la derecha. Se detienen en los bordes superior e inferior de
la pantalla.

## Paso 3: una pelota que rebota en las paredes

Añade una pelota con una posición y una velocidad en píxeles por fotograma. Estas son las globales
nuevas, la función nueva y las dos líneas que la enganchan en `update()` y `draw()`:

```lua
BALL_SIZE    = 10

ball_x  = 315                 -- esquina superior izquierda de la pelota
ball_y  = 175
ball_vx = 5                   -- velocidad, en píxeles por fotograma
ball_vy = 2
```

```lua
function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
    end

    -- de momento los bordes izquierdo y derecho también rebotan
    if ball_x < 0 then
        ball_x  = 0
        ball_vx = -ball_vx
    elseif ball_x > SCREEN_W - BALL_SIZE then
        ball_x  = SCREEN_W - BALL_SIZE
        ball_vx = -ball_vx
    end
end
```

```lua
-- en update():
    update_ball()

-- en draw(), después de las palas:
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
```

Notas:

* La posición es la **esquina superior izquierda** de la pelota, como la de las palas. Todos los
  cálculos de colisión de abajo usan la misma convención, y eso es lo que los mantiene sencillos.
* La velocidad se suma una vez por fotograma: 5 píxeles por fotograma son 300 píxeles por segundo,
  y la pelota cruza la pista en algo más de dos segundos. No hay paso de tiempo por el que
  escalarla.
* Cuando la pelota se pasa de un borde hacemos dos cosas: la devolvemos exactamente al borde, e
  invertimos el componente de la velocidad. Invertir sin recolocar puede dejar una pelota rápida
  fuera de la pared durante un fotograma, y después invertirla una segunda vez.
* Los números son floats de 32 bits, así que `ball_x` puede contener una fracción (más adelante la
  contendrá, cuando multipliquemos por un coseno). `rectfill()` redondea las coordenadas hacia
  abajo, así que una posición fraccionaria no es problema.

**Ahora deberías ver** un cuadrado blanco rebotando por la pantalla para siempre, pasando por
delante de las palas y rebotando en los cuatro bordes.

## Paso 4: colisiones con las palas, ángulos y aceleración

Es hora de la primera lógica de juego de verdad. Tres ideas: una prueba de solapamiento de cajas,
una regla para el ángulo con que sale la pelota, y una velocidad que aumenta.

### Cajas alineadas con los ejes

Una caja es un borde izquierdo, un borde superior, un ancho y un alto. Dos cajas se solapan
exactamente cuando se solapan en **ambos** ejes, y dos intervalos se solapan cuando cada uno
empieza antes de que termine el otro:

```text
        ax        ax+aw
         |---A----|
              |----B----|
             bx        bx+bw        overlap in x:  ax < bx+bw  and  bx < ax+aw
```

```lua
-- ¿Se solapan las cajas (ax, ay, aw, ah) y (bx, by, bw, bh)?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end
```

(Usar `<` y no `<=` significa que las cajas que solo se tocan no cuentan.)

### El rebote

```lua
BALL_SPEED_START = 5          -- píxeles por fotograma
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4        -- se suma en cada golpe de pala
MAX_BOUNCE       = 0.9        -- radianes: unos 52 grados respecto a la horizontal

ball_speed = BALL_SPEED_START
```

```lua
function bounce_off_paddle(player)
    local px = LEFT_X
    local dir = 1                           -- dirección en la que sale la pelota
    if player == 2 then
        px  = RIGHT_X
        dir = -1
    end

    -- solo una pelota que se mueve hacia esta pala puede golpearla
    if ball_vx * dir > 0 then return end

    if not overlap(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                   px, paddle_y[player], PADDLE_W, PADDLE_H) then
        return
    end

    -- ¿dónde ha dado?  -1 = borde superior de la pala, +1 = borde inferior
    local rel = (ball_y + BALL_SIZE / 2) - (paddle_y[player] + PADDLE_H / 2)
    rel = rel / (PADDLE_H / 2 + BALL_SIZE / 2)
    if rel < -1 then rel = -1 end
    if rel >  1 then rel =  1 end

    local angle = rel * MAX_BOUNCE
    ball_speed = math.min(ball_speed + SPEED_STEP, BALL_SPEED_MAX)
    ball_vx = dir * ball_speed * math.cos(angle)
    ball_vy = ball_speed * math.sin(angle)

    -- saca la pelota de la pala para que no pueda volver a golpearla
    if player == 1 then
        ball_x = LEFT_X + PADDLE_W
    else
        ball_x = RIGHT_X - BALL_SIZE
    end
end
```

Llámala desde `update_ball()`, después de las pruebas de las paredes:

```lua
    bounce_off_paddle(1)
    bounce_off_paddle(2)
```

Por qué está escrito así:

* **Solo cuando se acerca.** Una pala solo puede golpear una pelota que viaja hacia ella.
  `ball_vx * dir > 0` significa «la pelota ya se está alejando»; la función retorna antes de
  comprobar nada. Esto evita que una pelota que sigue solapando la pala durante un fotograma rebote
  dos veces.
* **El ángulo según dónde dio.** `rel` es la distancia del centro de la pelota al centro de la
  pala, escalada para que los extremos de la pala den -1 y +1. El ángulo de salida es
  `rel * MAX_BOUNCE`: en pleno centro es un retorno plano, y los extremos la mandan a unos 52
  grados. Es la decisión de sensación de juego más importante de Pong; es lo que permite apuntar
  al jugador.
* **Velocidad y dirección van por separado.** Guardamos `ball_speed` como un número y
  reconstruimos la velocidad a partir de él: `vx = dir * speed * cos(angle)` y
  `vy = speed * sin(angle)`. La velocidad total se mantiene constante para cualquier ángulo, y la
  aceleración es una línea (`ball_speed + SPEED_STEP`), con el tope de `math.min`.
* **El tope existe por el efecto túnel.** Una pelota que en un fotograma se mueve más que el
  grosor de lo que golpea puede saltárselo. La pelota y la pala miden 10 píxeles de grosor cada
  una, así que el solapamiento ocurre en cualquier punto de una ventana de 20 píxeles; con una
  velocidad máxima de 11 píxeles por fotograma la pelota no puede saltársela. Si subes
  `BALL_SPEED_MAX` por encima de 19 más o menos, necesitas una prueba más lista (moverte en pasos
  más pequeños, o comprobar la trayectoria).
* **Sacar la pelota.** Poner `ball_x` en la cara de la pala deja la pelota limpiamente fuera de
  ella, haya llegado a la profundidad que haya llegado.
* `math.min`, `math.cos` y `math.sin` vienen compilados; `math.cos` y `math.sin` reciben
  radianes.

**Ahora deberías ver** que ambas palas devuelven la pelota, con ángulos más pronunciados cuanto
más lejos del centro da, y cada vez más rápida con cada golpe. Todavía rebota en los bordes
izquierdo y derecho (lo arreglamos a continuación), así que una pelota fallada simplemente vuelve.

## Paso 5: estados, saque y puntuación

Un juego de verdad es algo más que una pelota: tiene una pantalla de título, una pausa antes de
cada saque, un momento para ver el marcador y un final. La forma limpia de gestionarlo es una
**máquina de estados**: una variable dice qué está haciendo el juego ahora, y cada estado tiene su
propio código de actualización.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: tras 60 fotogramas
    Play --> Point: la pelota sale de la pista
    Point --> Serve: tras 60 fotogramas
    Play --> Over: un jugador llega a 7
    Over --> Title: START
```

Los estados no son más que números, con nombre:

```lua
WIN_SCORE   = 7
SERVE_DELAY = 60          -- fotogramas que espera la pelota en el centro
POINT_DELAY = 60          -- fotogramas para ver el marcador tras un punto

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

state   = STATE_TITLE
timer   = 0               -- fotogramas pasados en el estado actual
winner  = 0
score   = { 0, 0 }
serve_dir = 1             -- +1: saque hacia la derecha, -1: hacia la izquierda

function set_state(s)
    state = s
    timer = 0
end
```

`timer` cuenta los fotogramas desde que empezó el estado. Una pausa de dos segundos es
`if timer >= 120`; no hace falta reloj.

La pelota tiene ahora una posición neutral, y un lanzamiento:

```lua
function reset_ball()
    ball_x     = (SCREEN_W - BALL_SIZE) / 2
    ball_y     = (SCREEN_H - BALL_SIZE) / 2
    ball_vx    = 0
    ball_vy    = 0
    ball_speed = BALL_SPEED_START
end

function launch_ball()
    ball_vx = serve_dir * ball_speed
    ball_vy = math.random(-3, 3)
end
```

`math.random(m, n)` devuelve un entero de `m` a `n`, ambos incluidos. En `update_ball()`, el rebote
provisional en los bordes se sustituye por la puntuación: cuando la pelota sale del todo por un
lado, el punto es para el *otro* jugador.

```lua
function award_point(player)
    score[player] = score[player] + 1
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end
```

```lua
    -- al final de update_ball(), en lugar del rebote izquierda/derecha:
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
```

Después, una pequeña función de actualización por estado, y un despachador:

```lua
function new_game()
    score[1] = 0
    score[2] = 0
    paddle_y[1] = (SCREEN_H - PADDLE_H) / 2
    paddle_y[2] = (SCREEN_H - PADDLE_H) / 2
    serve_dir = 1
    if math.random(0, 1) == 0 then serve_dir = -1 end
    reset_ball()
    set_state(STATE_SERVE)
end

function update_title()
    if btnp(4, 0) then                      -- START
        -- el tiempo de reacción del jugador es una buena semilla aleatoria
        math.randomseed(system.frames())
        new_game()
    end
end

function update_serve()
    update_paddles()
    if timer >= SERVE_DELAY then
        launch_ball()
        set_state(STATE_PLAY)
    end
end

function update_play()
    update_paddles()
    update_ball()
end

function update_point()
    update_paddles()
    if timer >= POINT_DELAY then
        reset_ball()
        set_state(STATE_SERVE)
    end
end

function update_over()
    if btnp(4, 0) then set_state(STATE_TITLE) end
end

function update()
    timer = timer + 1
    if state == STATE_TITLE then
        update_title()
    elseif state == STATE_SERVE then
        update_serve()
    elseif state == STATE_PLAY then
        update_play()
    elseif state == STATE_POINT then
        update_point()
    else
        update_over()
    end
end
```

`update_paddles()` es el código de las palas del paso 2 trasladado a su propia función, para que
todos los estados puedan reutilizarlo: las palas siguen moviéndose mientras la pelota espera, lo
que se siente mucho mejor que congelarlas. Ya que estamos, `move_paddle` gana un parámetro `speed`
(el paso 6 lo necesita) y una pequeña función auxiliar `clamp` hace la comprobación del rango:

```lua
function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    move_paddle(2, read_dir(2), PADDLE_SPEED)
end
```

Algunos detalles:

* **`btnp()` frente a `btn()`.** `btnp(id, pad)` es verdadero solo en el fotograma en que baja un
  botón. Para menús y pantallas de «pulsa start» es lo que quieres; `btn()` es verdadero en cada
  fotograma en que el botón está pulsado, así que una pulsación larga de START pasaría a toda prisa
  por varias pantallas.
* **La semilla aleatoria.** `math.random` lee el generador de números aleatorios por hardware de
  la consola. No cuentes con que empiece distinto en cada ejecución: dale una semilla con algo que
  varíe. El contador de fotogramas en el momento en que el jugador pulsa START varía lo suficiente
  (`system.frames()` cuenta los fotogramas desde el encendido).
* **Despachar con `if/elseif`.** Lua no tiene `switch`. Una cadena de comparaciones con números es
  rápida y perfectamente legible.

Y el dibujo, que también depende del estado:

```lua
function draw_scores()
    print(260, 16, score[1])
    print(370, 16, score[2])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(120, "P O N G")
        print_centered(220, "PRESS START")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end
```

`draw_court()`, `draw_paddles()` y `draw_ball()` son el código de `rectfill()` de los pasos 1 a 3
trasladado a funciones.

* **`print(x, y, value)`** dibuja texto con la fuente de la BIOS; fíjate en que **x e y van
  primero**, y después el valor, que puede ser una cadena o un número (los números se convierten
  por ti). Cada carácter mide 10 píxeles de ancho y 20 de alto (consulta
  [BIOS text](../asmref.es.md#texto-de-la-bios)), lo que la función auxiliar usa para centrar una cadena:

  ```lua
  function print_centered(y, text)
      print((SCREEN_W - #text * 10) / 2, y, text)   -- fuente de la BIOS: 10 px de ancho
  end
  ```

  `#text` es la longitud de la cadena.
* **El orden de dibujo es el orden de pintado.** La pista se dibuja primero y la pelota la última;
  los dibujos posteriores tapan a los anteriores.

El paso 5, una vez montado, es un juego completo para dos jugadores.

**Ahora deberías ver** una pantalla de título. START (en el mando 0) empieza una partida: la
pelota espera un segundo en el centro y después sale. Cuando sale por un borde, sube el marcador
del otro jugador, hay una pausa de un segundo, y la pelota vuelve a sacarse hacia el jugador que
acaba de perder el punto. A los 7 puntos se muestra el ganador; START vuelve al título.

## Paso 6: un rival controlado por el ordenador

Con un solo humano, la pala derecha necesita a alguien que la maneje. La idea de una IA sencilla
es *jugar como una persona con habilidad limitada*, no calcular el movimiento perfecto:

```lua
AI_SPEED = 4              -- el ordenador es un poco más lento que tú
players  = 1              -- 1 = contra el ordenador, 2 = dos humanos

-- El ordenador: sigue la pelota mientras viene hacia aquí; si no,
-- vuelve poco a poco al centro.  La zona muerta evita que tiemble.
function ai_dir()
    local target = SCREEN_H / 2
    if ball_vx > 0 then target = ball_y + BALL_SIZE / 2 end
    local diff = target - (paddle_y[2] + PADDLE_H / 2)
    if diff > 8 then return 1 end
    if diff < -8 then return -1 end
    return 0
end
```

`ai_dir()` devuelve el mismo -1, 0 o +1 que `read_dir()`, así que el resto del juego no nota la
diferencia. Se le puede ganar por tres razones: su velocidad (4) es menor que la de la pala (6);
sigue la posición *actual* de la pelota, no dónde va a llegar; y una pelota con mucho ángulo (con
velocidades cercanas a 11 y un ángulo de 52 grados la velocidad vertical es de unos 8 píxeles por
fotograma) la deja atrás. Ajusta `AI_SPEED` y la zona muerta (8) a tu gusto.

Ahora `update_paddles()` elige:

```lua
function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end
```

(`move_paddle` ya recibe una velocidad, así que la IA puede usar una distinta.)

La pantalla de título elige el modo. En `update_title()`:

```lua
    if btnp(2, 0) or btnp(3, 0) then        -- Arriba o Abajo: elegir modo
        players = 3 - players               -- 1 <-> 2
    end
```

`3 - players` cambia 1 por 2 y 2 por 1. Y la pantalla de título dibuja una marca junto a la opción
actual:

```lua
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
```

Por último, el texto de fin de partida puede decir quién ha ganado:

```lua
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
```

**Ahora deberías ver** un menú de modo en la pantalla de título. En el modo de un jugador, la pala
derecha se mueve sola.

> [!NOTE]
> Una ampliación elegante es detectar un segundo mando en lugar de preguntar: selecciónalo con
> `ioports.inp.gamepad = 1` y lee `ioports.inp.status`, que es verdadero cuando ese mando está
> conectado. Este capítulo usa un menú explícito porque también funciona cuando pruebas con un
> solo mando.

## Paso 7: efectos de sonido

El sonido necesita archivos. Los tres efectos los genera un script corto que usa solo la
biblioteca estándar de Python, `make_assets.py`:

```python
RATE = 44100

def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    n = int(RATE * seconds)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = freq_start + (freq_end - freq_start) * t
        phase += freq / RATE
        s = math.sin(2 * math.pi * phase)
        if square:
            s = 1.0 if s >= 0 else -1.0
        out.append(s * volume * (1.0 - t))
    return out

def write_wav(name, samples):
    ...
    with wave.open(path, "wb") as w:
        w.setnchannels(2)          # estéreo
        w.setsampwidth(2)          # 16 bits
        w.setframerate(RATE)       # 44100 Hz
        ...
```

(El script completo es [`examples/pong/make_assets.py`](examples/pong/make_assets.py); los tres
archivos generados ya están incluidos en `examples/pong/assets/`.) Lo importante es el formato: la
herramienta de Vircon32 `wav2vircon` espera **WAV estéreo de 16 bits a 44100 Hz**, así que el
script escribe exactamente eso, con la misma muestra en ambos canales. Hay más sobre cómo preparar
el sonido en [09-sound.md](09-sound.es.md).

En el código Lua, cada sonido se declara con una indicación y recibe un nombre global que contiene
su número:

```lua
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"
```

y se reproduce con `sfx.play(sound)`. Añade una llamada en cada evento:

```lua
    -- en bounce_off_paddle(), después de sacar la pelota:
    sfx.play(SND_PADDLE)

    -- en award_point(), primera línea después de cambiar el marcador:
    sfx.play(SND_SCORE)

    -- en update_ball(), en las dos ramas de las paredes:
    sfx.play(SND_WALL)
```

`sfx.play()` elige por ti el siguiente de los 15 canales de efectos (del 1 al 15), así que los
efectos que se solapan suenan juntos y nunca cortan la música, que vive en el canal 0. Un efecto de
sonido nunca va en bucle. (`music.play(snd, ch,
true)` es para sonidos en bucle; lo usamos en el scroller.)

**Ahora deberías ver**, y oír, un pitido corto y agudo al golpear una pala, un pitido más grave al
rebotar en una pared, y un tono descendente cuando se marca un punto.

## Paso 8: limpieza, o lo que cuesta un marcador

El programa está completo y es correcto, pero hay una cosa que conviene saber. Por defecto, el
montón de v32lua es un *asignador de puntero incremental sin recolector de basura*: cada cadena o
tabla que creas permanece hasta que se reinicia la consola. Mira cómo se dibuja el marcador:

```lua
    print(260, 16, score[1])
```

Esta línea es segura. `print()` convierte un número en texto en un pequeño búfer que reutiliza,
así que no se añade nada al montón, por mucho que dure la partida. La variante tentadora es la que
tiene fugas:

```lua
    print(260, 16, "P1 " .. score[1])     -- una cadena nueva en cada fotograma
```

Cada `..` crea una cadena nueva, una palabra por carácter más una, y a 60 fotogramas por segundo
las viejas se acumulan hasta que aparece la pantalla roja de «sin memoria». Los literales de cadena
que mostramos en otros sitios (`"PRESS START"`) viven en la ROM del cartucho y no cuestan nada.

Lo que sí cuesta `print(number)` es tiempo: la conversión se ejecuta en cada fotograma. Un
marcador de Pong tiene un dígito, así que podemos saltárnosla y mostrar un literal que ya existe,
unos 135 ciclos de CPU en lugar de 225. Es una gota en un presupuesto de 250.000, pero la idea,
*búscalo en lugar de construirlo*, merece verse una vez. Basta con una tabla de las cadenas de los
dígitos:

```lua
-- Dígitos del marcador como literales de cadena: viven en la ROM, así que
-- mostrarlos no reserva nada (consulta "Limpieza" en el tutorial).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
```

```lua
function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end
```

No se reserva nada por fotograma, ni aquí ni en ningún otro sitio del juego. Este es el hábito
principal que hay que llevarse de este capítulo a los dos siguientes: **en un montón sin recolector
de basura, haz tus reservas de memoria una sola vez, al arrancar, y mantén el camino de cada
fotograma libre de `..`, `tostring()`, `{}` y clausuras.** Snake muestra la misma idea con tablas,
y [13-memory-and-arenas.md](13-memory-and-arenas.es.md) trata todo el modelo de memoria y los dos
modos que sí liberan memoria, `--gc arena` y el recolector de basura de `--gc marksweep`.

## El listado completo

<details>
<summary>examples/pong/pong.lua (versión final, 339 líneas)</summary>

```lua
--#title "Pong"
--#version "1.0"
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"

-- Pong para Vircon32, escrito con v32lua (API nativa).
-- El mando 0 controla la pala izquierda, el mando 1 la derecha.
-- Arriba/Abajo mueven, START empieza una partida.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
AI_SPEED     = 4          -- el ordenador es un poco más lento que tú
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

BALL_SIZE        = 10
BALL_SPEED_START = 5      -- píxeles por fotograma
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4    -- se suma en cada golpe de pala
MAX_BOUNCE       = 0.9    -- radianes: unos 52 grados respecto a la horizontal

WIN_SCORE   = 7
SERVE_DELAY = 60          -- fotogramas que espera la pelota en el centro
POINT_DELAY = 60          -- fotogramas para ver el marcador tras un punto

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

-- Dígitos del marcador como literales de cadena: viven en la ROM, así que
-- mostrarlos no reserva nada (consulta "Limpieza" en el tutorial).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }

------------------------------------------------------------------------
-- Estado del juego
------------------------------------------------------------------------
state   = STATE_TITLE
timer   = 0               -- fotogramas pasados en el estado actual
players = 1               -- 1 = contra el ordenador, 2 = dos humanos
winner  = 0

paddle_y = { 148, 148 }   -- borde superior de cada pala (índice = jugador)
score    = { 0, 0 }

ball_x     = 315          -- esquina superior izquierda de la pelota
ball_y     = 175
ball_vx    = 0            -- velocidad en píxeles por fotograma
ball_vy    = 0
ball_speed = BALL_SPEED_START
serve_dir  = 1            -- +1: saque hacia la derecha, -1: hacia la izquierda

------------------------------------------------------------------------
-- Funciones auxiliares
------------------------------------------------------------------------
function set_state(s)
    state = s
    timer = 0
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- fuente de la BIOS: 10 px de ancho
end

-- ¿Se solapan las cajas (ax, ay, aw, ah) y (bx, by, bw, bh)?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end

function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

------------------------------------------------------------------------
-- Palas
------------------------------------------------------------------------
function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

-- Arriba/Abajo en el mando de este jugador: -1, 0 o +1
function read_dir(player)
    local pad = player - 1                  -- jugador 1 -> mando 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Arriba
    if btn(3, pad) then dir = dir + 1 end   -- Abajo
    return dir
end

-- El ordenador: sigue la pelota mientras viene hacia aquí; si no,
-- vuelve poco a poco al centro.  La zona muerta evita que tiemble.
function ai_dir()
    local target = SCREEN_H / 2
    if ball_vx > 0 then target = ball_y + BALL_SIZE / 2 end
    local diff = target - (paddle_y[2] + PADDLE_H / 2)
    if diff > 8 then return 1 end
    if diff < -8 then return -1 end
    return 0
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end

------------------------------------------------------------------------
-- Pelota
------------------------------------------------------------------------
function reset_ball()
    ball_x     = (SCREEN_W - BALL_SIZE) / 2
    ball_y     = (SCREEN_H - BALL_SIZE) / 2
    ball_vx    = 0
    ball_vy    = 0
    ball_speed = BALL_SPEED_START
end

function launch_ball()
    ball_vx = serve_dir * ball_speed
    ball_vy = math.random(-3, 3)
end

function bounce_off_paddle(player)
    local px = LEFT_X
    local dir = 1                           -- dirección en la que sale la pelota
    if player == 2 then
        px  = RIGHT_X
        dir = -1
    end

    -- solo una pelota que se mueve hacia esta pala puede golpearla
    if ball_vx * dir > 0 then return end

    if not overlap(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                   px, paddle_y[player], PADDLE_W, PADDLE_H) then
        return
    end

    -- ¿dónde ha dado?  -1 = borde superior de la pala, +1 = borde inferior
    local rel = (ball_y + BALL_SIZE / 2) - (paddle_y[player] + PADDLE_H / 2)
    rel = clamp(rel / (PADDLE_H / 2 + BALL_SIZE / 2), -1, 1)

    local angle = rel * MAX_BOUNCE
    ball_speed = math.min(ball_speed + SPEED_STEP, BALL_SPEED_MAX)
    ball_vx = dir * ball_speed * math.cos(angle)
    ball_vy = ball_speed * math.sin(angle)

    -- saca la pelota de la pala para que no pueda volver a golpearla
    if player == 1 then
        ball_x = LEFT_X + PADDLE_W
    else
        ball_x = RIGHT_X - BALL_SIZE
    end
    sfx.play(SND_PADDLE)
end

function award_point(player)
    score[player] = score[player] + 1
    sfx.play(SND_SCORE)
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end

function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    end

    bounce_off_paddle(1)
    bounce_off_paddle(2)

    -- totalmente fuera por la izquierda o la derecha: punto para el otro jugador
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
end

------------------------------------------------------------------------
-- Una función de actualización por estado
------------------------------------------------------------------------
function new_game()
    score[1] = 0
    score[2] = 0
    paddle_y[1] = (SCREEN_H - PADDLE_H) / 2
    paddle_y[2] = (SCREEN_H - PADDLE_H) / 2
    serve_dir = 1
    if math.random(0, 1) == 0 then serve_dir = -1 end
    reset_ball()
    set_state(STATE_SERVE)
end

function update_title()
    if btnp(2, 0) or btnp(3, 0) then        -- Arriba o Abajo: elegir modo
        players = 3 - players               -- 1 <-> 2
    end
    if btnp(4, 0) then                      -- START
        -- el tiempo de reacción del jugador es una buena semilla aleatoria
        math.randomseed(system.frames())
        new_game()
    end
end

function update_serve()
    update_paddles()
    if timer >= SERVE_DELAY then
        launch_ball()
        set_state(STATE_PLAY)
    end
end

function update_play()
    update_paddles()
    update_ball()
end

function update_point()
    update_paddles()
    if timer >= POINT_DELAY then
        reset_ball()
        set_state(STATE_SERVE)
    end
end

function update_over()
    if btnp(4, 0) then set_state(STATE_TITLE) end
end

function update()
    timer = timer + 1
    if state == STATE_TITLE then
        update_title()
    elseif state == STATE_SERVE then
        update_serve()
    elseif state == STATE_PLAY then
        update_play()
    elseif state == STATE_POINT then
        update_point()
    else
        update_over()
    end
end

------------------------------------------------------------------------
-- Dibujo
------------------------------------------------------------------------
function draw_court()
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end

function draw_paddles()
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function draw_ball()
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
end

function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end

------------------------------------------------------------------------
-- Punto de entrada: se llama una vez por fotograma, seguido de un WAIT automático
------------------------------------------------------------------------
function game_loop()
    update()
    draw()
end
```

</details>

## Compílalo

Desde `examples/pong/`, con las DevTools de Vircon32 (`assemble`, `packrom`, `wav2vircon`) y
`v32lua` en tu `PATH` (consulta [02-installing.md](02-installing.es.md)):

```sh
python3 make_assets.py       # opcional: los WAV ya están ahí
v32lua -o obj/pong.asm pong.lua
./Make.sh                    # en Windows: Make.bat
```

La primera ejecución de `v32lua` escribe `obj/pong.asm`, `obj/pong.xml` y los dos scripts de
compilación `Make.sh` y `Make.bat` junto a `pong.lua`. (El compilador crea `obj/` si no existe, y
el script crea `bin/`.) `Make.sh` repite la compilación, después ensambla con `assemble`, convierte
cada sonido con `wav2vircon` y empaqueta con `packrom` en `bin/pong.v32`; si `v32opt` está
instalado, construye además un `bin/pongOpt.v32` optimizado. Carga `bin/pong.v32` en el emulador de
Vircon32 o en [v32sim](https://github.com/wedge1020/v32sim). Las piezas de ese proceso de
compilación se explican en [04-build-pipeline.md](04-build-pipeline.es.md).

Ninguno de los archivos generados (`.asm`, `.xml`, `.vsnd`, `.vbin`, `.v32`, `Make.sh`,
`Make.bat`) se guarda en el repositorio; consulta `examples/.gitignore`. Todo lo que genera la
compilación está en `obj/` y `bin/`, así que `rm -rf bin obj` lo limpia.

## Ideas para ampliarlo

* **Paredes visibles y una pista más bonita.** Dibuja una barra fina
  arriba y abajo, y un borde.
* **Dígitos más grandes.** Dibuja las puntuaciones con segmentos de
  `rectfill()` o con una textura de dígitos (Snake muestra cómo
  construir una hoja de sprites).
* **Efecto.** Haz que el propio movimiento de la pala se sume al
  `ball_vy` de la pelota en el momento del golpe.
* **Una pausa.** Añade un `STATE_PAUSE` al que se entra con `btnp(4)`
  durante el juego; el diagrama mermaid muestra lo poco que cuesta.
* **Niveles de dificultad.** Convierte `AI_SPEED`, la zona muerta y la
  reacción de la IA (seguir la pelota solo cuando ha pasado la línea
  central) en una opción del menú.
* **Detecta automáticamente al segundo jugador** con
  `ioports.inp.status` (mira la nota del paso 6).
* **Una variante con dos pelotas**, usando dos juegos de variables
  `ball_*`, o una tabla por pelota. Mide lo que cuesta con
  `system.cycles()`.
* **Saques variados.** Haz aleatoria la altura del saque, o deja que
  quien saca apunte con Arriba/Abajo antes de pulsar A.

---

← [9. Sonido](09-sound.es.md) · [Índice](README.es.md) · [11. Tutorial: Snake](11-tutorial-snake.es.md) →

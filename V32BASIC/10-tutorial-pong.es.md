[English](10-tutorial-pong.md) | **Español** | [Français](10-tutorial-pong.fr.md)

# 10. Tutorial: Pong

El primer juego completo: Pong para uno o dos jugadores, con un ordenador al que se puede ganar, una pantalla de título, una pausa, sonidos, y un destello y una sacudida cuando se marca un punto. Se construye en tres programas, cada uno de ellos un cartucho que funciona: la pista y dos palas, luego una pelota y el marcador, y luego el juego completo.

El juego es el mismo que construyen las series de [v32cc](../v32cc/10-tutorial-pong.es.md) y [v32lua](../v32lua/10-tutorial-pong.es.md), con los mismos números, así que su tacto y su ajuste son los mismos. Los códigos fuente están en [examples/pong/](examples/pong/README.es.md).

![PONG en letras grandes sobre la pista, con el menú 1 PLAYER, 2 PLAYERS, DEMO y una línea de ayuda](images/ch10-title.png)

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [Los números que definen el juego](#los-números-que-definen-el-juego)
- [Los recursos](#los-recursos)
- [Paso 1: la pista y dos palas](#paso-1-la-pista-y-dos-palas)
- [Paso 2: una pelota y el marcador](#paso-2-una-pelota-y-el-marcador)
  - [El saque](#el-saque)
  - [Las paredes](#las-paredes)
  - [Golpear una pala](#golpear-una-pala)
  - [Por qué la pelota no puede atravesar una pala](#por-qué-la-pelota-no-puede-atravesar-una-pala)
- [Paso 3: el juego completo](#paso-3-el-juego-completo)
  - [Registros para las palas y la pelota](#registros-para-las-palas-y-la-pelota)
  - [Los estados](#los-estados)
  - [Quién juega una pala](#quién-juega-una-pala)
  - [El jugador controlado por el ordenador](#el-jugador-controlado-por-el-ordenador)
  - [Puntuar y ganar](#puntuar-y-ganar)
  - [Sonido](#sonido)
  - [La sensación de un punto: un destello y una sacudida](#la-sensación-de-un-punto-un-destello-y-una-sacudida)
  - [Dibujar a partir del estado](#dibujar-a-partir-del-estado)
- [¿De verdad se puede jugar?](#de-verdad-se-puede-jugar)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

Cada paso es un programa completo en [examples/pong/](examples/pong/README.es.md): `pong1.bas`, `pong2.bas` y `pong.bas`. El capítulo muestra las partes nuevas de cada paso y las explica; abre el archivo al lado para ver el conjunto. Cualquiera de ellos se compila con:

```sh
$ V32BASIC pong1.bas -o obj/pong1.vbin --rom-xml=obj/pong1.xml && ./Make.sh
```

Los dos primeros pasos son para dos jugadores (mandos 1 y 2), ya que todavía no hay ordenador.

## El diseño

Una pista de 640 x 360 con una pared arriba y otra abajo. Una pala a cada lado, que se mueve arriba y abajo. Una pelota que rebota en las paredes y en las palas, más rápida tras cada golpe de pala y con más inclinación cuanto más lejos del centro de la pala cae. Una pelota que sale de la pista por un lado es un punto para el otro lado; el primero en llegar a 7 gana.

Las posiciones y las velocidades son SINGLE: una pelota que se mueve 5 píxeles por fotograma a 20 grados avanza 4,7 en horizontal y 1,7 hacia abajo, y las fracciones se van sumando. Todo lo demás (marcadores, estados, contadores) es INTEGER.

### Los números que definen el juego

```basic
CONST PADDLESPEED = 6               ' píxeles por fotograma para un humano
CONST SERVESPEED = 5                ' la velocidad de la pelota al empezar un peloteo
CONST BALLACCEL = .5                ' lo que le suma cada golpe de pala
CONST BALLMAX = 12                  ' y lo máximo que puede alcanzar
CONST MAXANGLE = 1.0472             ' 60 grados, en radianes
CONST CPUSPEED = 4.4                ' la velocidad máxima del ordenador: más lento que un humano
CONST CPUREACTION = 14              ' fotogramas antes de que reaccione a una pelota que va hacia él
CONST WINSCORE = 7
```

Estas ocho líneas son el tacto del juego. Son los mismos números que en las versiones en C y en Lua.

## Los recursos

`make_assets.py` escribe `assets/pong.png`, una hoja de 320 x 128 dibujada toda en blanco, y cuatro sonidos cortos:

| Imagen | Dónde está en la hoja | Punto de anclaje |
|---|---|---|
| pala, 12 x 72 | (0, 0)-(11, 71) | su centro, (6, 36) |
| pelota, 16 x 16 | (16, 0)-(31, 15) | su centro, (8, 8) |
| un trazo de la red, 4 x 16 | (40, 0)-(43, 15) | esquina superior izquierda |
| dígitos del 0 al 9, de 32 x 48 cada uno | una fila en y = 80 | esquina superior izquierda |

Las palas y la pelota se colocan por su centro, porque el juego piensa en ellas como centros; la red y los dígitos se colocan en una cuadrícula, por sus esquinas. Todo es blanco para que lo coloree el tinte: el lado izquierdo es azul y el derecho naranja, a partir de una sola pala y un solo juego de dígitos ([capítulo 7](07-graphics.es.md#imágenes-blancas-coloreadas-por-el-tinte)).

## Paso 1: la pista y dos palas

[pong1.bas](examples/pong/pong1.bas) dibuja la pista y mueve las dos palas:

```basic
CONST SHEET = TEXTURE("assets/pong.png")
CONST SPPADDLE = 0, SPNET = 2
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)     ' se coloca por su centro
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)                ' se coloca por su esquina superior izquierda

DIM SHARED leftY AS SINGLE, rightY AS SINGLE
leftY = MIDY: rightY = MIDY

COLOR , RGB(12, 16, 32)
DO
    ' actualizar: leer los mandos y mover las palas
    leftY = MovePaddle!(leftY, 0)
    rightY = MovePaddle!(rightY, 1)

    ' dibujar: borrar, luego la pista, luego las palas
    CLS
    LINE (0, 0)-(639, WALLH - 1), RGB(70, 90, 150), BF
    LINE (0, FIELDBOTTOM)-(639, 359), RGB(70, 90, 150), BF
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        SPRITE SPNET, (MIDX - 2, y), , , , RGB(60, 72, 110)
    NEXT
    SPRITE SPPADDLE, (PADDLEMARGIN + PADDLEW \ 2, leftY), , , , RGB(120, 210, 255)
    SPRITE SPPADDLE, (640 - PADDLEMARGIN - PADDLEW \ 2, rightY), , , , RGB(255, 170, 90)
    VSYNC
LOOP
```

El bucle es el del [capítulo 6](06-game-loop-and-timing.es.md#el-bucle-de-fotogramas): actualizar, dibujar, `VSYNC`. Las paredes son recuadros rellenos, la red es una columna de trazos y las dos palas son el mismo sprite en dos colores.

Una sola función mueve cualquiera de las dos palas, dada su altura y su mando:

```basic
' la nueva altura de una pala en y, movida por la cruceta del mando g, mantenida entre las paredes
FUNCTION MovePaddle! (y!, g)
    ny! = y! + (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED     ' PAD vale -1 mientras se mantiene
    IF ny! < FIELDTOP + PADDLEH \ 2 THEN ny! = FIELDTOP + PADDLEH \ 2
    IF ny! > FIELDBOTTOM - PADDLEH \ 2 THEN ny! = FIELDBOTTOM - PADDLEH \ 2
    MovePaddle! = ny!
END FUNCTION
```

`PAD(BUP, g) - PAD(BDOWN, g)` vale -1 con UP mantenido (la pala sube por la pantalla, hacia y menores) y +1 con DOWN ([capítulo 8](08-input.es.md#moverse-con-la-cruceta)). Los dos límites mantienen el centro de la pala a media pala de distancia de las paredes.

![La pista: paredes, la red discontinua, una pala azul arriba a la izquierda y una naranja abajo a la derecha](images/ch10-step1.png)

## Paso 2: una pelota y el marcador

[pong2.bas](examples/pong/pong2.bas) añade la pelota, un registro para ella y el marcador dibujado con los sprites de dígitos:

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
END TYPE

DIM SHARED paddleX(1) AS SINGLE, paddleY(1) AS SINGLE
DIM SHARED ball AS BallT
DIM SHARED score(1) AS INTEGER
DIM SHARED clock AS INTEGER             ' fotogramas hasta que se saca la pelota que espera
```

Las palas se convirtieron en arrays indexados por lado, 0 la izquierda y 1 la derecha, para que un solo procedimiento mueva cualquiera de ellas y un bucle haga las dos. La pelota es un registro: su posición, su velocidad en píxeles por fotograma y su rapidez, que es la longitud de la velocidad y se guarda aparte porque los golpes la cambian.

### El saque

La pelota espera un momento en el centro y luego va hacia uno de los lados con un ligero ángulo aleatorio:

```basic
' pone la pelota en el centro a esperar; dir es el sentido en que irá: +1 derecha, -1 izquierda
SUB ServeFrom (dir)
    ball.x = MIDX: ball.y = MIDY
    ball.vx = dir: ball.vy = 0          ' hasta Launch solo importa el signo de vx
    clock = SERVEFRAMES
END SUB

' pone en marcha la pelota que espera, con un ligero ángulo aleatorio
SUB Launch
    angle! = (RND * 2 - 1) * .35
    ball.speed = SERVESPEED
    ball.vx = SGN(ball.vx) * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
END SUB
```

Un ángulo y una rapidez dan una velocidad con `COS` y `SIN`: en horizontal es `speed * COS(angle)`, hacia abajo es `speed * SIN(angle)`. 0,35 radianes son unos 20 grados hacia cualquiera de los dos lados.

El bucle principal descuenta la espera y, una vez que la pelota está en movimiento, la mueve, prueba las dos palas y comprueba los lados:

```basic
    IF clock > 0 THEN
        clock = clock - 1
        IF clock = 0 THEN Launch
    ELSE
        MoveBall
        FOR i = 0 TO 1
            HitPaddle i
        NEXT
        IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1
        IF ball.x > 640 + BALLR THEN score(0) = score(0) + 1: ServeFrom -1
        IF score(0) > 9 OR score(1) > 9 THEN score(0) = 0: score(1) = 0
    END IF
```

Las dos sentencias que siguen a `THEN` pertenecen al `IF` ([capítulo 5](05-basic-on-vircon32.es.md#control-de-flujo)): el punto y el saque ocurren a la vez. Los marcadores se dibujan como sprites de dígitos, un glifo cada uno, y por eso el paso 2 vuelve a empezar al llegar a 10:

```basic
    SPRITE SPDIGIT + score(0), (MIDX - 106, FIELDTOP + 14), , , , RGB(120, 210, 255)
    SPRITE SPDIGIT + score(1), (MIDX + 74, FIELDTOP + 14), , , , RGB(255, 170, 90)
```

### Las paredes

```basic
' mueve la pelota un fotograma y la hace rebotar en las paredes de arriba y de abajo
SUB MoveBall
    ball.x = ball.x + ball.vx
    ball.y = ball.y + ball.vy
    IF ball.y - BALLR < FIELDTOP THEN
        ball.y = FIELDTOP + BALLR
        ball.vy = -ball.vy
    ELSEIF ball.y + BALLR > FIELDBOTTOM THEN
        ball.y = FIELDBOTTOM - BALLR
        ball.vy = -ball.vy
    END IF
END SUB
```

Un rebote invierte la velocidad vertical. Además, la pelota se devuelve al interior de la pista: sin eso, una pelota que se hubiera metido 3 píxeles en la pared seguiría dentro en el fotograma siguiente, volvería a invertirse y se quedaría pegada.

### Golpear una pala

```basic
' hace rebotar la pelota en la pala i si se tocan: más inclinada cuanto más lejos del centro, y más rápida
SUB HitPaddle (i)
    IF i = 0 THEN dir = 1 ELSE dir = -1
    halfW! = (PADDLEW + BALLSIZE) / 2
    halfH! = (PADDLEH + BALLSIZE) / 2
    IF ball.vx * dir >= 0 THEN EXIT SUB                     ' se aleja de ella
    IF (ball.x - paddleX(i)) * dir < 0 THEN EXIT SUB        ' ya está detrás de ella
    IF ABS(ball.x - paddleX(i)) > halfW! OR ABS(ball.y - paddleY(i)) > halfH! THEN EXIT SUB

    angle! = (ball.y - paddleY(i)) / halfH! * MAXANGLE
    ball.speed = ball.speed + BALLACCEL
    IF ball.speed > BALLMAX THEN ball.speed = BALLMAX
    ball.vx = dir * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
    ball.x = paddleX(i) + dir * halfW!
END SUB
```

Léelo como tres filtros y un rebote:

1. **Solo una pelota que va hacia la pala.** `dir` es el sentido en que debe salir la pelota: hacia la derecha para la pala izquierda. Una pelota que ya va en ese sentido acaba de ser golpeada; déjala en paz.
2. **Solo una pelota que aún está delante de ella.** Una pelota cuyo centro está detrás del de la pala se ha fallado y va camino de salir.
3. **Solo si se solapan.** Dos rectángulos colocados por su centro se solapan cuando los centros están más cerca, en horizontal, que la suma de sus medios anchos, y más cerca, en vertical, que la suma de sus medias alturas. Una comparación con `ABS` en cada sentido.

El rebote no se limita a invertir la pelota. El punto donde golpea decide el nuevo ángulo: -1 en el borde superior de la pala, 0 en su centro, +1 en su borde inferior, multiplicado por 60 grados. Eso le da control al jugador: golpea la pelota con el borde de la pala para mandarla muy inclinada. Cada golpe también suma medio píxel por fotograma de rapidez, hasta 12, así que los peloteos se van volviendo más difíciles. Por último, la pelota se coloca en la cara de la pala, para que no pueda estar dentro de la pala en el fotograma siguiente.

![La pista con los marcadores 0 y 0 en azul y naranja, y la pelota blanca en movimiento](images/ch10-step2.png)

### Por qué la pelota no puede atravesar una pala

Una prueba que se ejecuta una vez por fotograma ve la pelota en puntos separados 12 píxeles a la máxima velocidad. ¿Podría la pelota estar delante de la pala en un fotograma y detrás en el siguiente, sin llegar a solaparse nunca? La zona de solapamiento en horizontal es el ancho de la pala más el de la pelota, 28 píxeles, más del doble de la velocidad máxima de la pelota, así que al menos un fotograma siempre encuentra la pelota dentro de ella. Sube `BALLMAX` por encima de 28 y las pelotas empezarán a atravesar las palas.

## Paso 3: el juego completo

[pong.bas](examples/pong/pong.bas), de unas 500 líneas, es el juego terminado. Conserva los pasos 1 y 2 y añade: un jugador controlado por el ordenador, una pantalla de título con un menú, una máquina de estados, una pausa, sonidos, la victoria al llegar a 7, y un destello y una sacudida al marcar un punto.

![Una partida en juego: los marcadores 0 y 0, las dos palas y la pelota cerca de la esquina inferior izquierda](images/ch10-play.png)

### Registros para las palas y la pelota

Ahora una pala necesita algo más que una altura: qué mando la juega o, en el caso del ordenador, a qué apunta. Así que también se convierte en un registro, con la memoria del ordenador dentro:

```basic
TYPE PaddleT
    x AS SINGLE
    y AS SINGLE
    gamepad AS INTEGER      ' mando 0 o 1, o NOPAD
    delay AS INTEGER        ' ordenador: fotogramas que faltan para que reaccione a la pelota que llega
    think AS INTEGER        ' ordenador: fotogramas hasta que vuelva a apuntar
    target AS SINGLE        ' ordenador: la y hacia la que se dirige
    blunder AS SINGLE       ' ordenador: cuánto ha decidido desviarse en esta devolución
    incoming AS INTEGER     ' ordenador: ¿venía la pelota hacia él en el fotograma anterior?
END TYPE

DIM SHARED paddle(1) AS PaddleT     ' 0 es la pala izquierda, 1 la derecha
```

Todo el estado del juego es una lista de líneas `DIM SHARED` cerca del principio del programa: las palas, la pelota, los marcadores, el estado, la opción del menú, los temporizadores. Lee esa lista y sabrás lo que recuerda el juego.

### Los estados

| Estado | Qué ocurre | Pasa a |
|---|---|---|
| `STTITLE` | el menú sobre la pista vacía | `STSERVE` con START |
| `STSERVE` | la pelota parpadea en el centro durante 75 fotogramas | `STPLAY`, o `STPAUSED` |
| `STPLAY` | el peloteo | `STPOINT` cuando sale la pelota, o `STPAUSED` |
| `STPOINT` | un destello, una sacudida y 90 fotogramas de descanso | `STSERVE`, o `STOVER` tras una victoria |
| `STPAUSED` | nada se mueve | el estado del que vino |
| `STOVER` | el ganador y el peloteo más largo | `STTITLE` con START |

Como en el [capítulo 6](06-game-loop-and-timing.es.md#estados), cada cambio pasa por `ChangeState`, que prepara cada estado en un solo sitio:

```basic
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STTITLE
        PaddleInit 0, NOPAD
        PaddleInit 1, NOPAD
        score(0) = 0: score(1) = 0
        BallReset
    CASE STSERVE
        BallReset
        clock = SERVEFRAMES
    CASE STPLAY
        BallServe serveDir
    CASE STPOINT
        clock = POINTFRAMES
        flash = 10
        shake = 16
        Effect SNDPOINT, CHSCORE, .8, 0
    CASE STOVER
        Effect SNDOVER, CHSCORE, .8, 0
    END SELECT
    state = nextState
END SUB
```

y la actualización del fotograma es un `SELECT CASE` sobre el estado:

```basic
SUB GameUpdate
    SELECT CASE state
    CASE STTITLE: UpdateTitle
    CASE STSERVE: UpdateServe
    CASE STPLAY: UpdatePlay
    CASE STPOINT: UpdatePoint
    CASE STPAUSED
        ' vuelta directa, no a través de ChangeState: eso volvería a preparar el estado (un saque nuevo)
        IF StartPressed THEN state = pausedFrom
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

La pausa recuerda de dónde vino (`pausedFrom`). Al volver se asigna `state` directamente en lugar de llamar a `ChangeState`, porque `ChangeState STPLAY` saca una pelota nueva: un peloteo pausado en su undécimo golpe volvería como un saque nuevo y lento. La pelota continúa exactamente donde se paró, y un saque pausado conserva su reloj. El menú de la pantalla de título lee sus etiquetas y sus números de jugadores de `DATA`:

```basic
DIM SHARED menuLabel$(2), menuPlayers(2) AS INTEGER
FOR n = 0 TO 2
    READ menuLabel$(n), menuPlayers(n)
NEXT
DATA "1 PLAYER", 1, "2 PLAYERS", 2, "DEMO", 0
```

### Quién juega una pala

El campo `gamepad` de una pala vale 0 o 1 para un humano, o `NOPAD` para el ordenador, y se fija al empezar una partida según la opción del menú:

```basic
SUB NewMatch
    players = menuPlayers(menu)
    IF players >= 1 THEN PaddleInit 0, 0 ELSE PaddleInit 0, NOPAD
    IF players = 2 THEN PaddleInit 1, 1 ELSE PaddleInit 1, NOPAD
    ...
END SUB
```

y un solo procedimiento mueve una pala, la juegue quien la juegue:

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED    ' PAD vale -1 mientras se mantiene
    END IF
    paddle(i).y = Clamp!(paddle(i).y + dy!, FIELDTOP + PADDLEH \ 2, FIELDBOTTOM - PADDLEH \ 2)
END SUB
```

El resto del juego nunca pregunta quién está jugando. La demo es el mismo juego con dos `NOPAD`.

### El jugador controlado por el ordenador

Un ordenador que mueve su pala a la altura de la pelota en cada fotograma nunca falla. Este está hecho para jugar como una persona, mal de la manera adecuada:

- **reacciona tarde**: `CPUREACTION`, 14 fotogramas, después de que la pelota se dirija hacia él;
- **apunta con un error** de hasta 22 píxeles, y solo vuelve a apuntar cada 8 fotogramas;
- en una de cada siete devoluciones **mete la pata**, apuntando a casi una pala de distancia;
- es **más lento** que un humano: 4,4 píxeles por fotograma frente a 6, así que una pelota rápida y muy inclinada puede superarlo.

```basic
FUNCTION CpuSteer! (i)
    IF ball.vx * Direction(i) >= 0 THEN
        ' la pelota se aleja: esperar en el centro, y tardar en darse cuenta de la siguiente
        paddle(i).target = MIDY
        paddle(i).delay = CPUREACTION
        paddle(i).incoming = 0
    ELSE
        IF NOT paddle(i).incoming THEN
            ' la pelota acaba de girar hacia nosotros: decidir, para esta devolución, si metemos la pata
            paddle(i).blunder = 0
            IF RandomRange(0, CPUBLUNDER - 1) = 0 THEN
                paddle(i).blunder = (RandomRange(0, 1) * 2 - 1) * PADDLEH * .8
            END IF
            paddle(i).think = 0
        END IF
        paddle(i).incoming = -1

        IF paddle(i).delay > 0 THEN
            paddle(i).delay = paddle(i).delay - 1
        ELSE
            paddle(i).think = paddle(i).think - 1
            IF paddle(i).think <= 0 THEN
                ' volver a apuntar a la altura de la pelota, con un error
                paddle(i).target = ball.y + paddle(i).blunder + RandomRange(-CPUAIMERROR, CPUAIMERROR)
                paddle(i).think = CPUTHINK
            END IF
        END IF
    END IF

    distance! = paddle(i).target - paddle(i).y
    IF ABS(distance!) < CPUDEADZONE THEN
        CpuSteer! = 0
    ELSE
        CpuSteer! = Clamp!(distance!, -CPUSPEED, CPUSPEED)
    END IF
END FUNCTION
```

El indicador `incoming` detecta el momento en que la pelota se gira hacia la pala, que es cuando se decide la metedura de pata, una vez por devolución. El indicador se guarda como -1, así que `NOT paddle(i).incoming` funciona ([capítulo 5](05-basic-on-vircon32.es.md#verdadero-falso-y-los-operadores-lógicos)). La zona muerta evita que la pala tiemble alrededor de su objetivo. Cada una de las seis constantes sube o baja la dificultad.

### Puntuar y ganar

```basic
' un punto para el lado `side`: el otro lado recibe el siguiente saque
SUB ScorePoint (side)
    score(side) = score(side) + 1
    serveDir = Direction(side)              ' hacia quien perdió el punto
    IF score(side) >= WINSCORE THEN winner = side
    ChangeState STPOINT
END SUB
```

El estado de punto dura sus 90 fotogramas en cualquier caso, y al final pasa al saque o, si hay un ganador, a la pantalla de fin de partida. Esa pantalla muestra además el peloteo más largo de la partida, contado por `HitPaddle`.

### Sonido

Cuatro sonidos, tres canales: cada tipo de sonido tiene su propio canal, así que un golpe nuevo corta el anterior en lugar de acumularse, y los sonidos de punto y de fin de partida comparten uno ([capítulo 9](09-sound.es.md#un-canal-propio)):

```basic
CONST SNDHIT = SOUNDFILE("assets/hit.wav")   ' la pelota toca una pala
CONST SNDWALL = SOUNDFILE("assets/wall.wav") ' la pelota toca una pared
CONST SNDPOINT = SOUNDFILE("assets/point.wav") ' se marca un punto
CONST SNDOVER = SOUNDFILE("assets/over.wav") ' la partida ha terminado
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2

' reproduce un sonido en su propio canal, reiniciándolo ahí, un poco más agudo o más grave cada vez
SUB Effect (snd, channel, volume!, spread!)
    PLAYSOUND snd, channel, volume!, 1 + spread! * RandomSigned!
END SUB
```

La actualización de la pelota informa de lo que ha pasado (una pared, fuera por un lado, o nada) en lugar de reproducir ella misma el sonido, así que el código de la pelota no sabe nada de sonido:

```basic
    ev = BallUpdate
    IF ev = EVWALL THEN Effect SNDWALL, CHWALL, .6, .04
```

### La sensación de un punto: un destello y una sacudida

Un punto se tiene que notar. Durante diez fotogramas la pantalla destella en blanco, desvaneciéndose, y durante dieciséis fotogramas todo se dibuja unos píxeles desplazado, en una cantidad que se va apagando. Ambos son contadores que fija `ChangeState STPOINT` y que descuenta el estado de punto, y ambos son solo dibujo:

```basic
    viewX = 0: viewY = 0
    IF shake > 0 THEN
        viewX = RandomRange(-shake, shake) \ 3
        viewY = RandomRange(-shake, shake) \ 3
    END IF
    ...
    IF flash > 0 THEN FillRect 0, 0, 640, 360, RGBA(255, 255, 255, flash * 8)
```

Para que la sacudida lo mueva todo, todo se dibuja a través de dos pequeños procedimientos que suman el desplazamiento:

```basic
' un sprite con el desplazamiento de la vista (la sacudida) sumado
SUB PutSprite (n, x!, y!, tint&)
    SPRITE n, (x! + viewX, y! + viewY), , , , tint&
END SUB

' un rectángulo sólido de w x h, con el desplazamiento de la vista sumado; el color puede ser translúcido
SUB FillRect (x, y, w, h, c&)
    LINE (x + viewX, y + viewY)-(x + viewX + w - 1, y + viewY + h - 1), c&, BF
END SUB
```

### Dibujar a partir del estado

`GameDraw` dibuja lo que dice el estado y no cambia nada del juego. La pista y las palas se dibujan en todos los estados; el título añade el menú, el juego añade la pelota (parpadeando mientras espera el saque), y la pausa y el fin de partida dibujan un recuadro negro translúcido encima de todo con sus palabras por encima:

```basic
    IF state = STPAUSED THEN
        FillRect 0, 0, 640, 360, RGBA(0, 0, 0, 140)
        TextCentered 150, "PAUSED", 4, colText
        TextCentered 220, "START to resume", 1, colText
    ELSEIF state = STOVER THEN
        ...
```

`TextCentered` es la función auxiliar del [capítulo 7](07-graphics.es.md#texto): `DRAWTEXT` según el ancho del texto, multiplicado por su escala, desde el centro.

## ¿De verdad se puede jugar?

`v32sim` juega una partida de demostración sin ningún humano: UP en el título mueve el menú hasta DEMO (da la vuelta), y START la empieza. El ordenador juega los dos lados hasta el final, lo que lleva algo más de 7.000 fotogramas, unos dos minutos:

```sh
$ v32sim -r -q --fast --max-frames=8000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=8000 --screenshot-file=pong-%d.png bin/pong.v32
```

![La pantalla de fin de partida: LEFT WINS! y LONGEST RALLY: 11, sobre la pista oscurecida con el marcador 7 a 6](images/ch10-over.png)

La partida de esta ejecución termina 7 a 6, con un peloteo más largo de 11 golpes. Los dos lados fallan, que es para lo que están las desventajas del ordenador: con ellas a cero nunca fallaría, y la partida no terminaría nunca.

Para dos humanos, `--input` e `--input2` programan los dos mandos.

## Lo que cuesta

A partir de las estadísticas de fotogramas de esa ejecución (8.000 fotogramas, una partida de demostración completa):

| | CPU por fotograma |
|---|---|
| media | 3,5% |
| el 95% de los fotogramas por debajo de | 4,3% |
| el peor, tras el arranque | 5,3% |
| el arranque (fotograma 2) | 76% |

El arranque es el único fotograma pesado: define los sprites, prepara el menú y dibuja la primera imagen. Después, los fotogramas son casi todo espera: la pelota y dos palas son unas pocas docenas de líneas de aritmética en coma flotante, y la imagen son unos veinte sprites y recuadros.

## Compílalo y ejecútalo

```sh
$ cd examples/pong
$ python3 make_assets.py                                            # assets/ (ya están)
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP y DOWN eligen en el título, START juega y pausa. El jugador 1 es el mando 1, a la izquierda; el jugador 2, el mando 2, a la derecha.

## Ideas para ampliarlo

- **Niveles de dificultad.** Pon las seis constantes del ordenador en arrays y elige una fila desde un segundo menú.
- **Efecto.** Suma parte de la velocidad de la propia pala a la velocidad vertical de la pelota cuando la golpea.
- **Marcadores de dos cifras.** Dibuja una puntuación de 10 o más como dos dígitos, y juega a 11.
- **Una prueba de efecto túnel.** Sube `BALLMAX` por encima de 28 y mira cómo las pelotas atraviesan las palas; después comprueba la trayectoria de la pelota entre dos fotogramas en lugar de su posición.
- **Guarda el peloteo más largo** en la tarjeta de memoria, como Snake guarda sus puntuaciones ([capítulo 11](11-tutorial-snake.es.md#la-tarjeta-de-memoria)).

---

← [9. Sonido](09-sound.es.md) · [Índice](README.es.md) · [11. Tutorial: Snake](11-tutorial-snake.es.md) →

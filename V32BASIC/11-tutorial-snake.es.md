[English](11-tutorial-snake.md) | **Español** | [Français](11-tutorial-snake.fr.md)

# 11. Tutorial: Snake

El segundo juego: Snake sobre una cuadrícula, con manzanas que hacen la serpiente más larga y más rápida, un ordenador que juega una demo, una pausa y una tabla de puntuaciones máximas con tres iniciales, guardada en la tarjeta de memoria. Pong trataba del movimiento en fracciones de píxel; Snake trata de datos: una cuadrícula, un búfer circular, una cola y una tabla que tiene que sobrevivir a que se apague la consola.

Es el mismo juego que en las series de [v32cc](../v32cc/11-tutorial-snake.es.md) y [v32lua](../v32lua/11-tutorial-snake.es.md), con las mismas reglas y los mismos números. Los códigos fuente están en [examples/snake/](examples/snake/README.es.md).

![SNAKE en grandes letras verdes, el menú PLAY y DEMO con una manzana junto a PLAY, una tabla de cinco puntuaciones máximas y la línea NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch11-title.png)

## Contenido

- [El diseño](#el-diseño)
  - [Solo números enteros: DEFINT A-Z](#solo-números-enteros-defint-a-z)
- [Los recursos](#los-recursos)
- [Paso 1: una serpiente que gira](#paso-1-una-serpiente-que-gira)
  - [La serpiente como búfer circular](#la-serpiente-como-búfer-circular)
  - [Las direcciones como números](#las-direcciones-como-números)
  - [Una cola de giros](#una-cola-de-giros)
  - [Dibujar la serpiente](#dibujar-la-serpiente)
- [Paso 2: manzanas, crecimiento y velocidad](#paso-2-manzanas-crecimiento-y-velocidad)
  - [La cuadrícula de ocupación](#la-cuadrícula-de-ocupación)
  - [Entrar en la celda de la cola](#entrar-en-la-celda-de-la-cola)
  - [Colocar una manzana con justicia](#colocar-una-manzana-con-justicia)
  - [Velocidad y puntuación](#velocidad-y-puntuación)
- [Paso 3: el juego completo](#paso-3-el-juego-completo)
  - [Los estados](#los-estados)
  - [El jugador controlado por el ordenador](#el-jugador-controlado-por-el-ordenador)
  - [Morir](#morir)
  - [La tabla de puntuaciones máximas](#la-tabla-de-puntuaciones-máximas)
  - [La introducción del nombre](#la-introducción-del-nombre)
  - [La tarjeta de memoria](#la-tarjeta-de-memoria)
  - [Sonido](#sonido)
- [Probar la tarjeta sin una persona](#probar-la-tarjeta-sin-una-persona)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El diseño

El tablero tiene 32 x 17 celdas de 20 x 20 píxeles: 640 x 340, bajo una franja de 20 píxeles para la puntuación. La serpiente avanza una celda cada vez, cada pocos fotogramas; la cruceta la hace girar. Una manzana la alarga 3 celdas, suma a la puntuación y, cada dos manzanas, la hace un fotograma más rápida, desde 12 fotogramas por paso (5 pasos por segundo) hasta 5 (12 por segundo). Una pared o su propio cuerpo la matan. Una puntuación que supera alguna de la tabla de cinco pide tres iniciales, y la tabla se guarda en la tarjeta de memoria.

```basic
CONST CELL = 20                     ' una celda mide 20 x 20 píxeles
CONST GRIDW = 32                    ' 32 celdas a lo ancho: 640 píxeles
CONST GRIDH = 17                    ' 17 celdas a lo alto: 340 píxeles, bajo una franja de 20 píxeles para el texto
CONST MAXLEN = GRIDW * GRIDH        ' lo más larga que puede llegar a ser una serpiente: llena el tablero
CONST STEPSTART = 12                ' fotogramas por paso al principio: 5 pasos por segundo
CONST STEPMIN = 5                   ' y el mínimo al que llega: 12 pasos por segundo
CONST FOODSPERLEVEL = 2             ' la serpiente gana un fotograma de rapidez cada tantas manzanas
CONST GROWPERFOOD = 3               ' celdas ganadas por cada manzana
CONST FOODPOINTS = 10               ' la puntuación por una manzana, más el nivel
```

### Solo números enteros: DEFINT A-Z

Snake no tiene fracciones. Cada posición es una celda, cada tiempo es una cuenta de fotogramas. Así que los tres programas empiezan con

```basic
DEFINT A-Z                          ' los nombres sin sufijo son números enteros: Snake no tiene fracciones
```

que hace INTEGER todo nombre sin sufijo ([capítulo 5](05-basic-on-vircon32.es.md#elegir-tipos-defint-y-sufijos)). El único SINGLE del juego es el ángulo de un sprite, escrito con su `!`. Los colores también caben: un INTEGER es de 32 bits, igual que un color `RGB`.

## Los recursos

`make_assets.py` escribe `assets/snake.png`, de 128 x 64, y cuatro sonidos. Cada imagen es una celda de 20 x 20, dibujada en blanco (el tinte la pinta), salvo la manzana, que es roja:

| Sprite | Dónde | Qué |
|---|---|---|
| `SPHEAD` | (0, 0)-(19, 19) | la cabeza, mirando a la derecha, con dos ojos |
| `SPBODY` | (24, 0)-(43, 19) | un cuadrado redondeado |
| `SPTAIL` | (48, 0)-(67, 19) | la cola, con la punta a la derecha |
| `SPFOOD` | (72, 0)-(91, 19) | la manzana, con sus propios colores |
| `SPDEAD` | (0, 24)-(19, 43) | la cabeza con los ojos en cruz |

Cada uno tiene su punto de anclaje en el centro, (10, 10), así que un sprite se coloca en el centro de su celda y gira alrededor de ese centro. La cabeza y la cola miran a la derecha con ángulo 0; un cuarto de vuelta las hace apuntar hacia abajo, dos a la izquierda, tres hacia arriba.

## Paso 1: una serpiente que gira

[snake1.bas](examples/snake/snake1.bas) tiene una serpiente que avanza, gira y crece al pulsar A. Una pared simplemente la hace empezar de nuevo.

![El tablero con una serpiente corta que pasa de verde oscuro en la cola a verde claro en la cabeza, y la línea D-PAD STEERS A GROWS LENGTH 5](images/ch11-step1.png)

### La serpiente como búfer circular

La forma obvia de guardar una serpiente es una lista de celdas de la cola a la cabeza, donde cada paso añade una celda en la cabeza y quita una en la cola. Quitar el primer elemento de un array implica bajar una posición todos los demás elementos: para una serpiente de 400 celdas, 400 movimientos en cada paso.

Un **búfer circular** no mueve nada. Las celdas están en dos arrays lo bastante grandes para la serpiente más larga, y dos números dicen dónde está la serpiente dentro de ellos:

```basic
' la serpiente: un anillo de celdas, la dirección en la que va, los giros pendientes y el crecimiento que se le debe
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED head, snakeLen, heading, queue(QUEUELEN - 1), queued, grow
```

`head` es el índice de la cabeza; la serpiente son las `snakeLen` celdas que terminan ahí, yendo hacia atrás y dando la vuelta de 0 a `MAXLEN - 1`. Un paso escribe la nueva cabeza en el siguiente sitio y deja atrás el sitio de la cola; las celdas de en medio no se tocan nunca:

```basic
    ' la cabeza avanza un sitio en el anillo; el sitio de la cola queda atrás ...
    head = (head + 1) MOD MAXLEN
    cellX(head) = nx
    cellY(head) = ny
    IF grow > 0 THEN                            ' ... salvo que la serpiente esté creciendo: entonces lo conserva
        grow = grow - 1
        snakeLen = snakeLen + 1
    END IF
```

Crecer ni siquiera es una operación aparte: la longitud aumenta en uno, así que la cola antigua sigue formando parte de la serpiente. Para encontrar la i-ésima celda de la serpiente, contando desde la cola:

```basic
' el índice en el anillo de la i-ésima celda de la serpiente, contando desde la cola: 0 es la cola
FUNCTION SnakeIndex (i)
    SnakeIndex = (head - snakeLen + 1 + i + MAXLEN) MOD MAXLEN
END FUNCTION
```

El `+ MAXLEN` mantiene positivo el número antes del `MOD`, porque en BASIC el `MOD` de un número negativo es negativo, como en C ([capítulo 5](05-basic-on-vircon32.es.md#aritmética-y-redondeo)).

### Las direcciones como números

Las cuatro direcciones se numeran en el sentido de las agujas del reloj desde la derecha: 0 derecha, 1 abajo, 2 izquierda, 3 arriba. Con ese orden, un giro a la derecha es +1, darse la vuelta es +2, y el ángulo de la cabeza es un cuarto de vuelta por número. Tres pequeñas tablas, leídas de `DATA`, dan el paso de cada dirección y el botón que la pide:

```basic
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3

DIM SHARED dirDX(3), dirDY(3), dirButton(3)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2
```

### Una cola de giros

La serpiente avanza cada 12 fotogramas, pero un jugador puede pulsar dos direcciones dentro de esos 12 fotogramas: yendo a la derecha, DOWN y luego LEFT, para volver sobre sí mismo una fila más abajo. Si solo contara la última pulsación, ganaría LEFT, y LEFT es darse la vuelta, así que el giro se perdería. Por eso los giros esperan en una cola de dos, y cada uno nuevo se compara con la dirección que *tendrá* la serpiente, la última de la cola:

```basic
' pide un giro: se compara con la dirección que tendrá la serpiente cuando llegue a él
SUB SnakeTurn (d)
    IF queued > 0 THEN last = queue(queued - 1) ELSE last = heading
    IF d = last OR d = (last + 2) MOD 4 THEN EXIT SUB   ' sin cambio, o darse la vuelta: ambos se ignoran
    IF queued < QUEUELEN THEN
        queue(queued) = d
        queued = queued + 1
    END IF
END SUB
```

Cada paso saca de la cola el giro más antiguo. La actualización lee la cruceta con `PADPRESSED`, así que mantener una dirección pide un giro, no uno por fotograma ([capítulo 8](08-input.es.md#padpressed-recién-pulsado)):

```basic
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN SnakeTurn d
    NEXT
```

### Dibujar la serpiente

La serpiente se dibuja de la cola a la cabeza, cada celda un tono más clara, la cabeza girada según su dirección y la cola según la dirección desde la celda que tiene delante:

```basic
SUB DrawSnake
    n = snakeLen
    FOR i = 0 TO n - 1
        k = SnakeIndex(i)
        c = RGB(TAILR + (HEADR - TAILR) * i \ n, TAILG + (HEADG - TAILG) * i \ n, TAILB + (HEADB - TAILB) * i \ n)
        IF i = n - 1 THEN
            PutCell SPHEAD, cellX(k), cellY(k), heading * HALFPI!, colHead
        ELSEIF i = 0 THEN
            k1 = SnakeIndex(1)                  ' la cola apunta en sentido contrario a la celda que tiene delante
            PutCell SPTAIL, cellX(k), cellY(k), StepDir(cellX(k1), cellY(k1), cellX(k), cellY(k)) * HALFPI!, c
        ELSE
            PutCell SPBODY, cellX(k), cellY(k), 0, c
        END IF
    NEXT
END SUB
```

El sombreado mezcla los dos colores con números enteros: `(HEADR - TAILR) * i \ n` es la parte de la diferencia que le toca a la celda i. Multiplicar antes de dividir conserva la precisión.

## Paso 2: manzanas, crecimiento y velocidad

[snake2.bas](examples/snake/snake2.bas) añade una manzana, una puntuación, un nivel y la aceleración, y hace sólido el cuerpo. Morir todavía solo hace empezar de nuevo.

![Una serpiente de seis celdas yendo a la izquierda con una manzana justo delante, y SCORE 11, LENGTH 6 y LEVEL 1 en la franja de arriba](images/ch11-step2.png)

### La cuadrícula de ocupación

¿La celda de delante forma parte de la serpiente? El búfer circular podría responder recorriendo toda la serpiente, en cada paso. Una segunda imagen de la misma serpiente responde al instante: una cuadrícula con un 1 allí donde está la serpiente.

```basic
DIM SHARED occupied(GRIDH - 1, GRIDW - 1)  ' 1 donde hay una celda de la serpiente
```

Cada paso la mantiene al día con dos escrituras: la celda de la cola pasa a 0 (salvo que la serpiente crezca) y la de la cabeza pasa a 1. El anillo conoce el orden de las celdas, la cuadrícula sabe qué celdas están ocupadas; cada uno responde a su propia pregunta de un vistazo.

### Entrar en la celda de la cola

Un paso comprueba la celda de delante y dice qué ha pasado:

```basic
FUNCTION CanEnter (x, y)
    CanEnter = 0
    IF NOT Inside(x, y) THEN EXIT FUNCTION
    IF occupied(y, x) = 0 THEN
        CanEnter = -1
    ELSEIF grow = 0 THEN
        t = SnakeIndex(0)
        IF x = cellX(t) AND y = cellY(t) THEN CanEnter = -1
    END IF
END FUNCTION
```

El segundo caso es el sutil. La celda en la que está ahora la cola está libre cuando llega la cabeza, porque la cola se mueve en el mismo paso, salvo que la serpiente esté creciendo, en cuyo caso la cola se queda. Una serpiente que persigue su propia cola en un cuadrado cerrado es legal; sin esta comprobación moriría.

### Colocar una manzana con justicia

La manzana va en una celda libre, con todas las celdas libres igual de probables. Tirar celdas al azar hasta dar con una libre funciona con el tablero vacío, y tarda cada vez más a medida que la serpiente lo llena. En su lugar, cuenta las celdas libres, elige un número menor que esa cuenta y recorre el tablero hasta la celda libre con ese número:

```basic
FUNCTION FoodPlace
    FoodPlace = 0
    freeCells = GRIDW * GRIDH - snakeLen
    IF freeCells <= 0 THEN EXIT FUNCTION
    n = INT(RND * freeCells)
    FOR y = 0 TO GRIDH - 1
        FOR x = 0 TO GRIDW - 1
            IF occupied(y, x) = 0 THEN
                IF n = 0 THEN
                    foodX = x
                    foodY = y
                    FoodPlace = -1
                    EXIT FUNCTION
                END IF
                n = n - 1
            END IF
        NEXT
    NEXT
END FUNCTION
```

Siempre cuesta como mucho un recorrido de las 544 celdas, y devuelve 0 cuando no queda ninguna celda libre: la serpiente ha llenado el tablero, lo que es una victoria.

### Velocidad y puntuación

```basic
FUNCTION StepFrames (eaten)
    frames = STEPSTART - eaten \ FOODSPERLEVEL
    IF frames < STEPMIN THEN frames = STEPMIN
    StepFrames = frames
END FUNCTION

FUNCTION LevelOf (eaten)
    LevelOf = eaten \ FOODSPERLEVEL + 1
END FUNCTION
```

La velocidad y el nivel salen ambos del número de manzanas comidas, así que no hay que mantener nada más sincronizado con ellos. Una manzana vale 10 puntos más el nivel, así que las manzanas posteriores valen más.

## Paso 3: el juego completo

[snake.bas](examples/snake/snake.bas) es el juego terminado, de unas 780 líneas. Los pasos 1 y 2 están dentro casi tal como eran; el resto son estados, el jugador controlado por el ordenador, las puntuaciones máximas y la tarjeta.

![Una serpiente larga que vuelve sobre sí misma, con la cabeza junto a la manzana, con SCORE 89, LENGTH 24 y LEVEL 4](images/ch11-play.png)

### Los estados

| Estado | Qué ocurre | Pasa a |
|---|---|---|
| `STTITLE` | el menú (PLAY, DEMO), la tabla y lo que contiene la tarjeta | `STPLAY` con START o A |
| `STPLAY` | la partida, jugada por un humano o por el ordenador | `STPAUSED` con START, `STDYING` al chocar |
| `STPAUSED` | el tablero bajo un velo oscuro | `STPLAY` con START |
| `STDYING` | la serpiente muerta parpadea en rojo durante 75 fotogramas | `STENTRY`, `STOVER`, o `STTITLE` tras una demo |
| `STENTRY` | tres iniciales para una nueva puntuación máxima | `STOVER` |
| `STOVER` | lo que ha pasado, la puntuación y la tabla | `STTITLE` con START o A |

`ChangeState` prepara cada estado, y sabe que volver de una pausa no es una partida nueva:

```basic
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STPLAY
        IF state <> STPAUSED THEN GameReset     ' volver de una pausa no es una partida nueva
    CASE STDYING
        clock = DYINGFRAMES
        Effect FXDIE
    CASE STENTRY
        FOR i = 0 TO NAMELEN - 1
            entryName(i) = ASC("A")
        NEXT
        cursor = 0
        clock = 0
        Effect FXHISCORE
    END SELECT
    state = nextState
END SUB
```

El estado de juego son los pasos 1 y 2 con el control de dirección movido detrás de una comprobación de quién juega:

```basic
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        ChangeState STPAUSED
        EXIT SUB
    END IF

    IF NOT bot THEN ReadSteering

    clock = clock - 1
    IF clock > 0 THEN EXIT SUB                  ' no es un fotograma de paso
    clock = StepFrames(foods)

    IF bot THEN ok = SnakeTurn(BotChoose)

    result = SnakeStep
    IF result <> STEPMOVED THEN
        IF result = STEPWALL THEN ending = ENDWALL ELSE ending = ENDSELF
        ChangeState STDYING
    ELSEIF cellX(head) = foodX AND cellY(head) = foodY THEN
        EatFood
    END IF
END SUB
```

### El jugador controlado por el ordenador

El ordenador de la demo mira un paso por delante: entre seguir recto, girar a la derecha y girar a la izquierda, elige el movimiento que no lo mata y que acaba más cerca de la manzana, contando celdas en horizontal y en vertical.

```basic
FUNCTION BotChoose
    best = heading
    bestDistance = 30000
    FOR i = 0 TO 2
        d = (heading + botTurn(i)) MOD 4
        CellAhead cellX(head), cellY(head), d, x, y
        IF CanEnter(x, y) THEN
            distance = ABS(x - foodX) + ABS(y - foodY)
            IF distance < bestDistance THEN     ' `<`, para que en caso de empate gane seguir recto (que se prueba primero)
                bestDistance = distance
                best = d
            END IF
        END IF
    NEXT
    BotChoose = best
END FUNCTION
```

`botTurn` contiene 0, 1 y 3: recto, un giro a la derecha y, como tres giros a la derecha hacen uno a la izquierda, un giro a la izquierda. `CellAhead` devuelve dos valores a través de sus dos últimos parámetros, que se pasan por referencia ([capítulo 5](05-basic-on-vircon32.es.md#argumentos-por-referencia)). Como solo mira un paso por delante, el ordenador acaba metiéndose en callejones sin salida tarde o temprano, que es lo que quiere una demo: partidas que terminan.

El giro del ordenador pasa por el mismo `SnakeTurn` que el de un humano, así que nunca puede hacer nada que no pudiera hacer un jugador.

### Morir

Un choque congela la serpiente durante 75 fotogramas. `DrawSnake` recibe dos indicadores: `dead` dibuja la cabeza con los ojos en cruz, y `red` dibuja toda la serpiente en rojo, algo que el estado de muerte activa y desactiva cada 8 fotogramas:

```basic
        dying = state = STDYING
        DrawSnake dying OR state = STOVER, dying AND (clock \ 8) MOD 2 = 0
```

`dying = state = STDYING` es la asignación de una comparación: el primer `=` asigna, el segundo compara, y `dying` pasa a valer -1 o 0.

### La tabla de puntuaciones máximas

La tabla son dos arrays, cinco puntuaciones y cinco nombres, de mejor a peor. El puesto de una puntuación nueva es la primera entrada que supera (un empate no desplaza a una puntuación más antigua), e insertarla baja un puesto las entradas que hay debajo y descarta la última:

```basic
FUNCTION ScoresRank (s)
    FOR i = 0 TO SCORECOUNT - 1
        IF s > hiScore(i) THEN
            ScoresRank = i
            EXIT FUNCTION
        END IF
    NEXT
    ScoresRank = SCORECOUNT
END FUNCTION

SUB ScoresInsert (r, s)
    FOR i = SCORECOUNT - 1 TO r + 1 STEP -1
        hiScore(i) = hiScore(i - 1)
        hiName$(i) = hiName$(i - 1)
    NEXT
    hiScore(r) = s
    hiName$(r) = ""
    FOR j = 0 TO NAMELEN - 1
        hiName$(r) = hiName$(r) + CHR$(entryName(j))
    NEXT
END SUB
```

Una tabla que nunca se ha guardado se rellena desde `DATA` con cinco jugadores inventados, para que un jugador nuevo tenga algo que superar. `RESTORE` con una etiqueta permite que `ScoresDefault` lea esos nombres tantas veces como se le llame, sin importar lo que se haya leído antes ([capítulo 13](13-data-includes-and-saves.es.md#data-y-read)):

```basic
DefaultNames:                       ' las iniciales de la tabla en una tarjeta nueva (las lee ScoresDefault)
DATA "ACE", "BOB", "CAT", "DOT", "EEL"

SUB ScoresDefault
    RESTORE DefaultNames
    FOR i = 0 TO SCORECOUNT - 1
        hiScore(i) = (SCORECOUNT - i) * 20      ' 100, 80, 60, 40, 20
        READ hiName$(i)
    NEXT
END SUB
```

### La introducción del nombre

![NEW HIGH SCORE en dorado, SCORE 279 PLACE 1, y tres letras grandes AAA con una barra dorada bajo la tercera](images/ch11-entry.png)

Las iniciales se guardan como tres códigos de carácter, que son fáciles de recorrer: UP suma uno, DOWN resta uno, y ambos dan la vuelta entre A y Z. Una letra sigue cambiando mientras se mantiene pulsado UP o DOWN, tras una breve espera, como la repetición de un teclado. `PADHELD` convierte eso en una función de una línea ([capítulo 8](08-input.es.md#repetir-mientras-se-mantiene)):

```basic
' -1 cuando un botón acaba de pulsarse, y de nuevo cada `interval` fotogramas una vez que se ha
' mantenido durante `delay`: como se desplaza un menú mientras se mantiene una dirección
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION

SUB UpdateEntry
    clock = clock + 1                           ' para el parpadeo del cursor
    IF PadRepeat(BUP, 20, 6) THEN
        entryName(cursor) = entryName(cursor) + 1
        IF entryName(cursor) > ASC("Z") THEN entryName(cursor) = ASC("A")
        Effect FXTURN
    END IF
    ...
    IF PADPRESSED(BRIGHT) AND cursor < NAMELEN - 1 THEN cursor = cursor + 1
    IF (PADPRESSED(BLEFT) OR PADPRESSED(BB)) AND cursor > 0 THEN cursor = cursor - 1

    IF PADPRESSED(BA) THEN
        IF cursor < NAMELEN - 1 THEN cursor = cursor + 1 ELSE FinishEntry
    ELSEIF PADPRESSED(BSTART) THEN
        FinishEntry
    END IF
END SUB
```

A pasa a la letra siguiente y, en la última, termina; START termina de inmediato. Terminar coloca la puntuación en la tabla y la guarda.

### La tarjeta de memoria

El juego da nombre a su zona de guardado una sola vez, al principio:

```basic
'$SAVEID: 'V32BASIC SNAKE'
CONST SAVEFILE$ = "SCORES1"         ' el archivo de la tabla en la tarjeta: un formato nuevo lleva un nombre nuevo
```

El ID de guardado marca la tarjeta como de este juego; el nombre de archivo es el nombre de la tabla dentro de ella. Si una versión posterior guarda la tabla de otra forma, usa un nombre de archivo nuevo y nunca lee mal uno antiguo. El [capítulo 13](13-data-includes-and-saves.es.md#guardar-en-la-tarjeta-de-memoria) explica ambas cosas.

Al empezar, el juego lee la tarjeta y decide qué es:

```basic
SUB CardLoad
    DIM s(SCORECOUNT - 1), n$(SCORECOUNT - 1)

    ScoresDefault
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 2
        cardStatus = CSBLANK
    CASE 3
        cardStatus = CSFOREIGN
    CASE ELSE                                   ' la tarjeta es de este juego
        IF NOT FILEEXISTS(SAVEFILE$) THEN
            cardStatus = CSBLANK                ' pero aún no contiene ninguna tabla
            EXIT SUB
        END IF
        LOADDATA SAVEFILE$, s(), n$(), sum
        cardStatus = CSDAMAGED
        IF sum <> Checksum(s(), n$()) THEN EXIT SUB
        FOR i = 0 TO SCORECOUNT - 1
            IF LEN(n$(i)) <> NAMELEN THEN EXIT SUB
        NEXT
        FOR i = 0 TO SCORECOUNT - 1
            hiScore(i) = s(i)
            hiName$(i) = n$(i)
        NEXT
        cardStatus = CSOK
    END SELECT
END SUB
```

Cinco casos, cada uno mostrado en la pantalla de título con sus propias palabras:

| `CARDSTATE` | Qué significa | `cardStatus` | El título dice |
|---|---|---|---|
| 0 | no hay tarjeta en la ranura | `CSNONE` | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| 2 | una tarjeta que ningún juego ha usado | `CSBLANK` | NEW MEMORY CARD: SCORES WILL BE SAVED |
| 3 | la tarjeta de otro juego | `CSFOREIGN` | CARD IS ANOTHER GAME'S: NOT USED |
| 1 | la tarjeta de este juego, la tabla se lee bien | `CSOK` | SCORES LOADED FROM THE MEMORY CARD |
| 1 | la tarjeta de este juego, pero la tabla no cuadra | `CSDAMAGED` | CARD DATA DAMAGED: STARTING A NEW TABLE |

Hay dos reglas que vale la pena copiar en cualquier juego que guarde datos:

- **Lee en arrays temporales, comprueba y luego copia.** `LOADDATA` rellena `s()` y `n$()`, locales de `CardLoad`. Solo cuando la suma de comprobación coincide y cada nombre tiene tres letras, la tabla sustituye a la predeterminada. Una tarjeta dañada nunca deja media tabla en el juego.
- **Nunca escribas en una tarjeta que no es tuya.** La tarjeta de otro juego no se toca, y tampoco la ranura si estaba vacía al empezar. `CardSave` vuelve a consultar `CARDSTATE` antes de escribir, porque la tarjeta puede cambiarse mientras el juego está en marcha:

```basic
FUNCTION CardSave
    CardSave = 0
    IF cardStatus = CSNONE OR cardStatus = CSFOREIGN THEN EXIT FUNCTION
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 3
        cardStatus = CSFOREIGN                  ' se ha puesto otra tarjeta desde la carga
    CASE ELSE
        SAVEDATA SAVEFILE$, hiScore(), hiName$(), Checksum(hiScore(), hiName$())
        cardStatus = CSOK
        CardSave = -1
    END SELECT
END FUNCTION
```

`SAVEDATA` escribe los dos arrays y un número en un único registro, y `LOADDATA` los vuelve a leer en el mismo orden. La suma de comprobación (*checksum*) es un número calculado a partir de cada puntuación y cada letra, que se guarda con ellas; una tarjeta cuyos números han cambiado da otra suma de comprobación al leerla:

```basic
FUNCTION Checksum (scores(), names$())
    sum = 23063
    FOR i = 0 TO SCORECOUNT - 1
        sum = (sum * 31 + scores(i)) MOD 65521
        FOR j = 1 TO LEN(names$(i))
            sum = (sum * 31 + ASC(MID$(names$(i), j, 1))) MOD 65521
        NEXT
    NEXT
    Checksum = sum
END FUNCTION
```

El `MOD 65521` tras cada paso mantiene `sum` por debajo de 65521, así que `sum * 31` queda muy por debajo del límite de 32 bits y nada se desborda. Los arrays se le pasan enteros, con `()` ([capítulo 5](05-basic-on-vircon32.es.md#arrays)).

### Sonido

Cuatro efectos en tres canales: comer, girar, y un canal compartido por la muerte y una nueva puntuación máxima, que nunca ocurren a la vez. Comer y girar reciben cada vez un tono ligeramente aleatorio, para que una racha de manzanas no suene a máquina:

```basic
SUB Effect (fx)
    SELECT CASE fx
    CASE FXEAT
        PLAYSOUND SNDEAT, CHEAT, .7, 1 + .05 * RandomSigned!
    CASE FXTURN
        PLAYSOUND SNDTURN, CHTURN, .5, 1 + .08 * RandomSigned!
    CASE FXDIE
        PLAYSOUND SNDDIE, CHEVENT, .8
    CASE FXHISCORE
        PLAYSOUND SNDHISCORE, CHEVENT, .8
    END SELECT
END SUB
```

## Probar la tarjeta sin una persona

Las partidas de la demo no entran en la tabla, ya que nadie las ha jugado. Para hacer pruebas, `CONST DEMOSAVES = 1` las deja entrar, y A termina la introducción de un nombre letra a letra. Así, una copia del juego con `DEMOSAVES = 1`, una tarjeta vacía y A pulsado cada 50 fotogramas juega una demo tras otra, introduce cada buena puntuación como AAA y guarda la tabla:

```sh
$ sed 's/^CONST DEMOSAVES = 0 /CONST DEMOSAVES = 1 /' snake.bas > snaketest.bas
$ V32BASIC snaketest.bas -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc   # o una tarjeta creada por Vircon32
$ v32sim -r -q --fast --max-frames=20000 -M card.memc \
      --input="DOWN@20,$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")" \
      bin/snaketest.v32
```

DOWN en el título elige DEMO. Después, A inicia cada demo, termina cada introducción de nombre y sale de cada pantalla de fin de partida. Tras la ejecución, el juego real, arrancado con la misma tarjeta, carga la tabla:

```sh
$ v32sim -r -q --fast --max-frames=12 -M card.memc --screenshot-at=10 bin/snake.v32
```

![La pantalla de título con cinco puntuaciones AAA, de 871 a 104, y SCORES LOADED FROM THE MEMORY CARD](images/ch11-loaded.png)

Cambia un byte de una puntuación en `card.memc` y vuelve a ejecutarlo: la suma de comprobación ya no coincide, y el juego lo dice y empieza con la tabla inventada.

![La pantalla de título con la tabla inventada, de ACE a EEL, y CARD DATA DAMAGED: STARTING A NEW TABLE en ámbar](images/ch11-damaged.png)

Sin `-M`, la ranura está vacía y el título dice NO MEMORY CARD, como en la primera imagen de este capítulo.

## Lo que cuesta

Según las estadísticas por fotograma de la ejecución de demo de 20.000 fotogramas anterior:

| | CPU por fotograma |
|---|---|
| media | 6,9% |
| el 95% de los fotogramas por debajo de | 12,7% |
| el peor, después del inicio | 34% |
| el inicio (fotograma 2) | 73% |

Los peores fotogramas son los que recorren todo el tablero: el primer fotograma de una partida, que vacía las 544 casillas de la cuadrícula y coloca la primera manzana, y los fotogramas que colocan una manzana detrás de una serpiente larga. Son raros y caben sin problema. Las pantallas de título y de fin de partida son las más caras de los fotogramas normales, porque el texto es lo más costoso de dibujar ([capítulo 6](06-game-loop-and-timing.es.md#el-presupuesto)): unas veinte líneas de `DRAWTEXT`.

## Compílalo y ejecútalo

```sh
$ cd examples/snake
$ V32BASIC snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Pon una tarjeta de memoria en la consola (o deja que Vircon32 cree una) para conservar las puntuaciones máximas.

## Ideas para ampliarlo

- **Paredes que dan la vuelta.** Pon `WRAPWALLS` a 1: el tablero da la vuelta por los bordes, y `StepDir` ya sabe orientar la cola a través del borde.
- **Una demo más lista.** Haz que `BotChoose` cuente las casillas libres que aún podría alcanzar tras cada movimiento (un relleno por inundación sobre `occupied`) y evite los movimientos que dejen demasiado pocas.
- **Obstáculos.** Añade rocas a `occupied` al principio de cada nivel; la serpiente, la manzana y el ordenador las respetan sin ningún otro cambio.
- **Dos serpientes.** Pon las variables de la serpiente en un registro y mantén dos, una por mando.
- **Un nombre más largo.** `NAMELEN` se usa en todos los sitios donde aparece el nombre; cambia también el nombre del archivo, ya que los nombres de la tabla antigua ya no pasan la comprobación de longitud.

---

← [10. Tutorial: Pong](10-tutorial-pong.es.md) · [Índice](README.es.md) · [12. Tutorial: Scroller](12-tutorial-scroller.es.md) →

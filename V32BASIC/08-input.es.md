[English](08-input.md) | **Español** | [Français](08-input.fr.md)

# 8. Entrada

La consola tiene cuatro puertos de mando, y cada mando tiene una cruceta y siete botones: A, B, X, Y, L, R y START. V32BASIC los lee con tres funciones: `PAD` para "¿está pulsado?", `PADPRESSED` para "¿se acaba de pulsar?" y `PADHELD` para "¿desde hace cuánto?". Este capítulo trata las tres, varios jugadores, menús que se repiten mientras se mantiene una dirección, las pruebas con entrada programada y el teclado.

El ejemplo es [examples/ch08-input/pads.bas](examples/ch08-input/pads.bas): un tablero que muestra los cuatro mandos, botón a botón.

![Cuatro filas de once casillas de botones rotuladas de LEFT a START, una fila por mando; debajo, un cuadrado verde y una línea que cuenta las pulsaciones](images/ch08-pads.png)

## Contenido

- [Los botones](#los-botones)
- [PAD: mantenido](#pad-mantenido)
- [PADPRESSED: recién pulsado](#padpressed-recién-pulsado)
- [PADHELD: cuánto tiempo](#padheld-cuánto-tiempo)
- [Moverse con la cruceta](#moverse-con-la-cruceta)
- [Repetir mientras se mantiene](#repetir-mientras-se-mantiene)
- [Varios jugadores](#varios-jugadores)
- [Pruebas con entrada programada](#pruebas-con-entrada-programada)
- [El teclado](#el-teclado)

## Los botones

| Número | Botón | Nombre que le dan los ejemplos |
|---|---|---|
| 0 | cruceta izquierda | `BLEFT` |
| 1 | cruceta derecha | `BRIGHT` |
| 2 | cruceta arriba | `BUP` |
| 3 | cruceta abajo | `BDOWN` |
| 4 | A | `BA` |
| 5 | B | `BB` |
| 6 | X | `BX` |
| 7 | Y | `BY` |
| 8 | L | `BL` |
| 9 | R | `BR` |
| 10 | START | `BSTART` |

Todos los programas de esta serie nombran los que usan con una línea `CONST`, para que el código diga `PAD(BUP)` y no `PAD(2)`:

```basic
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BB = 5, BSTART = 10
```

Las tres funciones reciben el puerto del mando como segundo argumento, de 0 a 3, y sin él leen el puerto 0, el primer mando. Un mando que no está conectado se lee como si no hubiera nada pulsado. Un número de botón fuera de 0 a 10 o un puerto fuera de 0 a 3 produce `Illegal function call`.

## PAD: mantenido

`PAD(button[, port])` vale **-1 mientras el botón está pulsado** y 0 mientras no lo está. Es la pregunta para todo lo continuo: una pala que se mueve mientras se mantiene la cruceta, una nave que dispara mientras se mantiene A.

```basic
IF PAD(BUP) THEN y = y - SPEED
```

## PADPRESSED: recién pulsado

`PADPRESSED(button[, port])` vale -1 solo en **el primer fotograma** en que el botón está pulsado, y 0 después hasta que se suelta y se vuelve a pulsar. Es la pregunta para todo lo que ocurre una vez por pulsación: START para pausar el juego, un menú que baja una línea, un giro de la serpiente.

```basic
IF PADPRESSED(BSTART) THEN ChangeState STPAUSED
```

Con `PAD` ahí, el juego se pausaría y se reanudaría en cada fotograma en que se mantuviera START: sesenta veces por segundo.

La consola cuenta los fotogramas por sí misma, así que `PADPRESSED` no depende de lo que preguntó el programa en el fotograma anterior. Se puede preguntar cualquier número de veces en un fotograma, desde cualquier procedimiento, y da la misma respuesta cada vez. (Si un fotograma del juego llega a ir con retraso, una pulsación que dure exactamente un fotograma se puede perder; una pulsación humana dura varios).

## PADHELD: cuánto tiempo

`PADHELD(button[, port])` es el número de fotogramas que lleva pulsado el botón: 1 en el primer fotograma (cuando `PADPRESSED` vale -1), 2 en el siguiente, y 0 mientras no está pulsado. En el ejemplo, una barra bajo cada botón crece mientras se mantiene:

```basic
held = PADHELD(b, port)                 ' fotogramas mantenido: 0 cuando no está pulsado
IF held > 0 THEN LINE (bx, top + 34)-(bx + held MOD 48, top + 39), colBar, BF
```

Responde a preguntas como "¿se ha mantenido A durante un segundo?" (`PADHELD(BA) >= 60`), para un disparo cargado, y es de lo que está hecha la repetición de teclas ([más abajo](#repetir-mientras-se-mantiene)).

## Moverse con la cruceta

Como un botón mantenido vale -1, la diferencia entre dos de ellos es -1, 0 o +1, que es la dirección en la que moverse:

```basic
x = x + 3 * (PAD(BLEFT) - PAD(BRIGHT))   ' +3 cuando se mantiene RIGHT, -3 con LEFT, 0 con los dos o con ninguno
y = y + 3 * (PAD(BUP) - PAD(BDOWN))
```

Al principio los signos parecen al revés: mantener RIGHT hace que `PAD(BRIGHT)` valga -1, y `0 - (-1)` es +1. Escríbelo una vez en una función auxiliar y olvídate. Lo mismo funciona con `PADPRESSED` para movimientos de un paso por pulsación, como hace el laberinto del [capítulo 13](13-data-includes-and-saves.es.md):

```basic
nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)    ' una celda a la izquierda o a la derecha por pulsación
```

Mantener una diagonal mueve en los dos sentidos a la vez, así que en diagonal se va unas 1,4 veces más rápido que en línea recta. En un juego en el que eso importe, multiplica el paso por 0.7071 cuando los dos son distintos de cero.

## Repetir mientras se mantiene

Un menú debería bajar una línea por pulsación y seguir moviéndose, algo más deprisa, mientras se mantiene la dirección, igual que repite un teclado. `PADHELD` lo convierte en una función:

```basic
' -1 cuando un botón se acaba de pulsar, y de nuevo cada `interval` fotogramas una vez mantenido durante
' `delay`: así se desplaza un menú mientras se mantiene una dirección
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION
```

La introducción del nombre de Snake ([capítulo 11](11-tutorial-snake.es.md#la-introducción-del-nombre)) cambia una letra con `PadRepeat(BUP, 20, 6)`: una vez al pulsar y, pasado un tercio de segundo, diez veces por segundo.

## Varios jugadores

Cada jugador lee su propio puerto. Pong le da al jugador 1 el puerto 0 y al jugador 2 el puerto 1, y guarda el puerto en el registro de la pala, de modo que un único procedimiento mueve cualquiera de las dos palas:

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)                          ' esta la juega el ordenador
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED
    END IF
    ...
END SUB
```

Un puerto no es un jugador hasta que el juego lo decide. Decide qué puertos pueden pausar el juego: Pong deja que el START del mando 1 pause siempre, y el del mando 2 solo en una partida a dos jugadores, para que un segundo mando olvidado en el suelo no pueda pausar la partida de otra persona.

## Pruebas con entrada programada

`v32sim` puede mantener botones pulsados en los fotogramas que elijas, así que una prueba puede jugar al juego. `--input` es para el mando 1 y `--input2` para el mando 2. Un guion es una lista de `BUTTON@FIRST-LAST` (o `@FRAME` para un solo fotograma), con los botones llamados `LEFT RIGHT UP DOWN A B X Y L R START`, y `+` para mantener varios a la vez:

```sh
$ v32sim -r -q --fast --max-frames=400 \
      --input='START@30-31,UP@60-120,A+RIGHT@130-200' --input2='DOWN@60-90' \
      --screenshot-at=150 --screenshot-file=pads-%d.png bin/pads.v32
```

El fotograma 0 es el primer fotograma del cartucho. Para que `PADPRESSED` cuente dos pulsaciones, hay que soltar y volver a pulsar: `START@100-101,START@110-111`, no `START@100-111`. Todos los juegos de esta serie se jugaron así antes de tomar sus imágenes.

## El teclado

La entrada por teclado de QBasic también funciona, para programas que son más programa que juego:

- `INKEY$` devuelve la siguiente tecla pulsada, o `""` (y espera al siguiente fotograma) cuando no hay ninguna. Las teclas especiales llegan como dos caracteres, como en QBasic: `CHR$(0) + "H"` es arriba, `"P"` abajo, `"K"` izquierda, `"M"` derecha.
- `INPUT` y `LINE INPUT` leen una línea.
- `KEYDOWN(key)` vale -1 mientras se mantiene una tecla: una letra o un dígito por su código (`KEYDOWN(ASC("A"))`), o de 1 a 4 para las flechas.

Leen un **teclado v32kbd**, que se conecta a un puerto de mando, cualquiera salvo el primero: el programa lo encuentra cuando se pulsa una tecla (hace falta V32BASIC `20261218-dev` o posterior). `--kbd-port=N` fija el puerto, de 1 a 3, y `--kbd-port=0` significa sin teclado. Sin teclado, escribe el mando 1: la cruceta da las teclas de flecha, A y START dan Enter, B da Esc y X un espacio, así que un programa escrito para las teclas de flecha se puede jugar con un mando. `INPUT` sin teclado abre un teclado en pantalla (cruceta y A para escribir, START para Enter). Un juego que lee el primer mando con `PAD` y además admite escritura desde un teclado puede poner `'$PADKEYS: 'OFF'` al principio, para que el mando no escriba nada.

---

← [7. Gráficos](07-graphics.es.md) · [Índice](README.es.md) · [9. Sonido](09-sound.es.md) →

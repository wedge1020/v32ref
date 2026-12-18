[English](08-input.md) | **Español** | [Français](08-input.fr.md)

# 8. Entrada

Un mando de Vircon32 tiene once controles (las cuatro direcciones de la cruceta, START, A, B, X, Y, L y R), y la consola tiene cuatro mandos. El hardware no dice "se ha pulsado un botón"; dice **durante cuántos fotogramas ha estado un control en su estado actual**, y todo lo demás que necesita un juego (mantenido, recién pulsado, recién soltado, autorrepetición) es aritmética sobre ese único número. Este capítulo muestra lo que devuelve una lectura, con valores reales, construye a partir de ahí las comprobaciones que usa todo juego, maneja la cruceta y sus diagonales, reúne la entrada de un fotograma en un struct, construye un menú con autorrepetición, usa dos (y cuatro) mandos, se las arregla cuando se desconecta un mando y termina con una demo completa para dos jugadores con un menú de pausa y una capa de depuración.

Necesitas el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma: la entrada se captura cuando empieza) y, para la última demo, un poco del [capítulo 7](07-graphics.es.md) (regiones, rotación, mezcla). El lado del hardware está en la [referencia de ensamblador](../asmref.es.md#input). Los programas están en [`examples/ch08-input/`](examples/ch08-input/); compila cada uno con `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.

## Contenido

- [El modelo del mando](#el-modelo-del-mando)
  - [Cuatro puertos, uno seleccionado](#cuatro-puertos-uno-seleccionado)
  - [Capturado una vez por fotograma](#capturado-una-vez-por-fotograma)
- [Lo que devuelve una lectura](#lo-que-devuelve-una-lectura)
  - [Una traza de valores reales](#una-traza-de-valores-reales)
  - [El monitor](#el-monitor)
- [Mantenido, pulsado, soltado](#mantenido-pulsado-soltado)
  - [Por qué el hardware te lo da gratis](#por-qué-el-hardware-te-lo-da-gratis)
- [La cruceta](#la-cruceta)
  - [Diagonales y normalización](#diagonales-y-normalización)
- [Un struct de entrada, leído una vez por fotograma](#un-struct-de-entrada-leído-una-vez-por-fotograma)
- [Autorrepetición y un menú](#autorrepetición-y-un-menú)
- [Varios mandos](#varios-mandos)
  - [Entrada programada en cualquier puerto](#entrada-programada-en-cualquier-puerto)
  - [Conectado y desconectado](#conectado-y-desconectado)
- [Una demo completa: dos naves y un menú de pausa](#una-demo-completa-dos-naves-y-un-menú-de-pausa)
  - [La capa de depuración](#la-capa-de-depuración)
- [Errores comunes](#errores-comunes)
- [Resumen](#resumen)

## El modelo del mando

```mermaid
flowchart LR
    subgraph host [el lado del jugador]
        K[teclado, mandos]
    end
    subgraph console [la consola]
        L["captura<br/>(inicio del fotograma)"]
        subgraph ports [4 puertos de mando]
            P0[puerto 0]
            P1[puerto 1]
            P2[puerto 2]
            P3[puerto 3]
        end
        SEL["INP_SelectedGamepad"]
    end
    K --> L --> ports
    ports --> SEL --> R["INP_GamepadLeft ... ButtonR<br/>INP_GamepadConnected"]
    R --> CPU[tu programa]
```

### Cuatro puertos, uno seleccionado

La consola tiene **cuatro puertos de mando** (numerados de 0 a 3), y cada mando tiene **once controles digitales**: Left, Right, Up, Down, START, A, B, X, Y, L, R. Digital significa que un control está pulsado o no; no hay sticks analógicos ni presión. La biblioteca de C los expone en `input.h` ([`inc/vircon32/input.h`](https://github.com/wedge1020/v32cc/blob/main/inc/vircon32/input.h)) así:

| Función | Qué hace |
|---|---|
| `select_gamepad( id )` | elige el puerto (0-3) que leen las funciones de abajo |
| `get_selected_gamepad()` | el puerto elegido ahora |
| `gamepad_is_connected()` | `1` si el puerto seleccionado tiene un mando conectado, si no `0` (un simple sí o no) |
| `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()` | las cuatro direcciones |
| `gamepad_button_start()`, `_a()`, `_b()`, `_x()`, `_y()`, `_l()`, `_r()` | los siete botones |
| `gamepad_direction( &dx, &dy )` | la cruceta como dos enteros, cada uno -1, 0 o 1 |
| `gamepad_direction_normalized( &dx, &dy )` | la cruceta como dos floats cuyo vector mide 1 también en las diagonales |

**No hay ninguna función que reciba un puerto**: la consola tiene un único juego de registros de entrada (`INP_GamepadLeft` y sus vecinos) y siempre muestran el mando **seleccionado**. Cada función de arriba es una instrucción `in` sobre uno de esos puertos (por ejemplo, `gamepad_button_a()` es `in R0, INP_GamepadButtonA`). Seleccionar un número fuera de 0-3 se ignora, y el puerto 0 está seleccionado cuando arranca la consola. [`ports.c`](examples/ch08-input/ports.c) imprime los cuatro puertos; es el programa de [la sección sobre varios mandos](#varios-mandos).

### Capturado una vez por fotograma

El mando **no** se lee en directo. Al empezar cada fotograma la consola copia el estado de cada control en los registros que lee tu programa, y ahí se queda hasta el siguiente fotograma ([capítulo 6](06-game-loop-and-timing.es.md#el-modelo-de-fotogramas)). Leer un control dos veces en un fotograma devuelve el mismo valor, y un botón pulsado a mitad de un fotograma aparece al inicio del siguiente. Por eso la entrada se puede leer en mitad de un fotograma (no puede haber carrera con el jugador), y por eso [un struct de entrada](#un-struct-de-entrada-leído-una-vez-por-fotograma) es una cuestión de estructura del código, no de captar cambios.

## Lo que devuelve una lectura

Cada dirección y cada botón devuelven una **cuenta de fotogramas con signo**, nunca solo 0 o 1:

| Valor | Significado |
|---|---|
| `N > 0` | **pulsado**, durante `N` fotogramas. `1` es el fotograma en que bajó |
| `N < 0` | **no pulsado**, durante `-N` fotogramas. `-1` es el fotograma en que se soltó |
| `-3600` | un control que nadie ha tocado (las cuentas se detienen en 3600 en ambos sentidos: un minuto) |

En esta consola una cuenta nunca vale exactamente 0 (el primer fotograma de una pulsación lee 1, el primer fotograma de una suelta lee -1), pero un programa debería tratar "0 o menos" como no pulsado, como dice la referencia del hardware. `gamepad_is_connected()` es la excepción: es un simple 0 o 1.

### Una traza de valores reales

[`trace.c`](examples/ch08-input/trace.c) lee `gamepad_button_a()` y `gamepad_left()` una vez en cada uno de 60 fotogramas, los guarda en dos arrays y luego muestra los arrays. El núcleo es solo esto:

```c
    // lee los controles una vez en cada fotograma
    while( i < FRAMES )
    {
        a_log[ i ] = gamepad_button_a();
        left_log[ i ] = gamepad_left();
        i++;
        end_frame();
    }
```

Se ejecuta con un guion que pulsa y suelta los controles (la [sintaxis del guion](#entrada-programada-en-cualquier-puerto) está más abajo): A baja en el fotograma 5 del programa, sube cuatro fotogramas después y se vuelve a pulsar brevemente en el fotograma 18; Left baja con A y se queda pulsado.

```text
# trace.script
0 connect 0 1
255 press 0 a
255 press 0 left
259 release 0 a
268 tap 0 a
```

![El registro: los fotogramas 0 a 4 leen -3600 en ambos controles; desde el fotograma 5 A lee 1, 2, 3, 4, luego -1, -2, ... y Left sigue contando hacia arriba; A vale 1 en el fotograma 18 y -1 en el fotograma 19](images/ch08-trace.png)

Los mismos números en una tabla (el primer fotograma del cartucho es el 0; el fotograma de la consola es 250 más alto, así que los guiones dicen 255 para el fotograma 5):

| Fotograma | 0 a 4 | 5 | 6 | 7 | 8 | 9 | 10 | ... | 17 | 18 | 19 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `gamepad_button_a()` | -3600 | **1** | 2 | 3 | 4 | **-1** | -2 | ... | -9 | **1** | **-1** |
| `gamepad_left()` | -3600 | **1** | 2 | 3 | 4 | 5 | 6 | ... | 13 | 14 | 15 |

Hay tres cosas que leer aquí. Una pulsación que dura cuatro fotogramas muestra cuatro valores positivos, de `1` a `4`, y luego **el fotograma siguiente lee -1**: la suelta es tan visible como la pulsación, durante exactamente un fotograma. Una pulsación breve que dura un solo fotograma lee `1` y luego `-1` en el siguiente. Y un control que sigue pulsado sigue contando hacia arriba.

### El monitor

[`monitor.c`](examples/ch08-input/monitor.c) es el primer programa que hay que escribir para cualquier esquema de entrada nuevo: muestra la cuenta en bruto de cada control del mando 0 en cada fotograma.

```c
        select_gamepad( 0 );
        print_at( 40, 16, "GAMEPAD 0" );
        print_at( 200, 16, gamepad_is_connected() ? "connected" : "NOT CONNECTED" );

        show( 0,  "LEFT   ", gamepad_left() );
        show( 1,  "RIGHT  ", gamepad_right() );
        // ... los otros nueve controles de la misma forma
        show( 10, "R      ", gamepad_button_r() );
```

![El monitor 30 fotogramas después de pulsar A: A lee 31, Right 21, START -15 (se pulsó brevemente), todo lo demás -3600](images/ch08-monitor.png)

En la imagen A se pulsó 30 fotogramas antes, Right 20 fotogramas antes, y START se pulsó brevemente 15 fotogramas antes. Pulsa y suelta un botón en un mando real y mira cómo el número sube, pasa a -1 durante un fotograma y baja.

## Mantenido, pulsado, soltado

Con las cuentas, las tres preguntas que hace un juego son comparaciones simples:

| Pregunta | Comprobación | Es verdadera... |
|---|---|---|
| ¿Está pulsado? (**mantenido**) | `count > 0` | en cada fotograma en que está pulsado |
| ¿Se acaba de pulsar? (**recién pulsado**) | `count == 1` | en un fotograma por pulsación |
| ¿Se acaba de soltar? (**recién soltado**) | `count == -1` | en un fotograma por suelta |

Usa *mantenido* para lo que ocurre de forma continua (moverse, cargar, acelerar) y *recién pulsado* para lo que ocurre una vez por pulsación (disparar un solo tiro, elegir una entrada de menú, pausar). [`edges.c`](examples/ch08-input/edges.c) cuenta las tres cosas para el botón A, y además mide cuánto duró cada pulsación, ya que la cuenta justo antes del `-1` es la duración de la pulsación:

```c
    previous = count;
    count = gamepad_button_a();

    if( count > 0 )
        frames_held++;

    if( count == 1 )
        presses++;

    if( count == -1 )
    {
        releases++;
        last_hold = previous;       // en el fotograma de la suelta, la cuenta anterior es la duración de la pulsación
    }
```

![En el fotograma en que se suelta A: count -1, held no, pressed no, released YES; 7 fotogramas pulsado, 1 pulsación, 1 suelta, la última pulsación duró 7 fotogramas](images/ch08-edges.png)

A se mantuvo pulsado 7 fotogramas: `frames with A down` vale 7, pero `presses` vale 1. Esa diferencia es el fallo de entrada más común, tratado en [los errores](#errores-comunes).

### Por qué el hardware te lo da gratis

En muchos sistemas un juego tiene que recordar el estado del fotograma anterior para saber que un botón *acaba* de bajar: leer el botón, compararlo con una copia guardada, guardarlo otra vez, y hacerlo con cada control. Aquí la consola lleva esa contabilidad en el propio mando: una cuenta que vuelve a 1 al pulsar y a -1 al soltar lleva el flanco en sí misma, sin estado guardado en tu programa y sin posibilidad de desincronizarse. Además da algo que la versión que detecta flancos no puede: **cuánto tiempo** lleva un control en su estado, que es de lo que están hechos la [autorrepetición](#autorrepetición-y-un-menú), los disparos cargados y el "mantén START un segundo para salir".

## La cruceta

Las cuatro direcciones son cuatro controles, cada uno con su propia cuenta. Una cruceta no puede informar de Left y Right (ni de Up y Down) a la vez: cuando pulsas uno, su opuesto se suelta en el acto (el opuesto lee -1 mientras el otro lee 1), así que un programa nunca tiene que decidir qué significa "izquierda y derecha". `input.h` envuelve el uso habitual en dos funciones que leen el estado *mantenido* de las cuatro direcciones (`> 0`, nunca los flancos):

```c
    int dx, dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );      // dx vale -1, 0 o 1, dy vale -1, 0 o 1

    player_x += dx * 3;
    player_y += dy * 3;
```

La y de la pantalla crece hacia abajo, así que Up es `dy == -1` y Down es `dy == 1`. Los valores son enteros, así que `gamepad_direction` va bien para juegos de tiles y menús, y para todo lo que avanza en unidades enteras. `gamepad_left()` y las otras tres siguen disponibles para cuando necesitas las cuentas, como en la [autorrepetición](#autorrepetición-y-un-menú).

### Diagonales y normalización

El vector entero `( 1, 1 )` es **1,41 veces más largo** que `( 1, 0 )`: una nave que se mueve `dx * speed` y `dy * speed` va más rápido en diagonal, por la raíz cuadrada de dos. `gamepad_direction_normalized( &fx, &fy )` recibe floats y, en una diagonal, escala ambos por 0,70710678 (la raíz cuadrada de dos entre dos), así que la longitud del vector es 1 en las ocho direcciones y 0 cuando no hay nada pulsado. [`dpad.c`](examples/ch08-input/dpad.c) mueve dos naves a 4 píxeles por fotograma con cada función y deja una estela de un punto por fotograma:

```c
    gamepad_direction( &ix, &iy );                      // cada uno en -1, 0, 1
    gamepad_direction_normalized( &fx, &fy );           // longitud 0 o 1

    move_ship( &square_ship, ix, iy );
    move_ship( &round_ship, fx, fy );
```

![Arriba, yendo a la derecha: las dos naves se mueven 4 píxeles por fotograma. Abajo, derecha y abajo a la vez: la nave S se mueve 5.65685 por fotograma y la nave N 4](images/ch08-dpad.png)

La estela de la nave S es más larga en la diagonal, y el paso impreso dice por qué: 5,65685 píxeles por fotograma frente a 4. Usa la versión normalizada para el movimiento libre; quédate con la versión entera donde una diagonal es otra cosa (una cuadrícula, un cursor, una elección entre dos direcciones). Los valores normalizados son floats, así que la posición que mueven debería ser también un float (el [capítulo 5](05-c-on-vircon32.es.md) sobre la aritmética de coma flotante): una posición guardada en un `int` perdería las fracciones y resbalaría por las paredes.

## Un struct de entrada, leído una vez por fotograma

Leer once controles con once llamadas, tras acordarse de seleccionar el puerto, es algo que conviene hacer una vez y en un solo sitio. Los programas de este capítulo comparten [`pad.h`](examples/ch08-input/pad.h), un pequeño struct que es una **instantánea** de un mando:

```c
// un mando: su puerto, si está conectado, y la cuenta de fotogramas con signo de cada control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// lee todos los controles de un mando (la única función de aquí que toca el hardware)
void pad_read( Pad* pad, int port )
{
    select_gamepad( port );             // todas las lecturas de abajo son de este puerto

    pad->port = port;
    pad->connected = gamepad_is_connected();
    pad->count[ PAD_LEFT ]  = gamepad_left();
    pad->count[ PAD_RIGHT ] = gamepad_right();
    // ... UP, DOWN, START, A, B, X, Y, L
    pad->count[ PAD_R ]     = gamepad_button_r();
}

int pad_held( Pad* pad, int control )     { return pad->count[ control ] > 0; }
int pad_pressed( Pad* pad, int control )  { return pad->count[ control ] == 1; }
int pad_released( Pad* pad, int control ) { return pad->count[ control ] == -1; }
```

`PadControl` es un enum en el orden de los puertos del hardware (`PAD_LEFT` a `PAD_R`), así que un bucle sobre `0 .. PAD_CONTROLS - 1` recorre todos los controles, que es lo que hace una capa de depuración. El fotograma tiene entonces la forma

```mermaid
flowchart LR
    A["update:<br/>pad_read para cada puerto<br/>(las únicas lecturas del hardware)"] --> B["decidir:<br/>pad_pressed, pad_held,<br/>pad_direction ... sobre los structs"] --> C["draw:<br/>solo lee el estado del juego,<br/>nunca el mando"]
```

¿Para qué molestarse, si el hardware ya muestra los mismos valores todo el fotograma ([capturado](#capturado-una-vez-por-fotograma))?

- **Un solo sitio dice qué puerto.** `select_gamepad` es estado global, y una función que lee "el mando" depende de cuál se seleccionó por última vez. Con un struct por jugador, una función recibe el `Pad*` que debe mirar y no puede leer el equivocado.
- **La entrada se convierte en datos.** Un struct se puede rellenar desde un guion, desde una grabación o desde una prueba en vez de desde el hardware; una repetición, un modo demostración o una IA que juega a través del mismo `Pad` no necesitan cambios en el código del juego.
- **La coherencia es explícita.** Todo lo que decide el fotograma sale de una copia, así que nadie puede añadir más tarde en el fotograma una lectura que vea algo distinto. (El hardware no cambia dentro de un fotograma, pero un programa que además cambia el *puerto seleccionado* en mitad de un fotograma lo consigue con facilidad).
- **Mantiene honrado el bucle del [capítulo 6](06-game-loop-and-timing.es.md).** `update` lee y cambia el estado, `draw` solo lo muestra; con un struct, leer el mando en `draw` ni siquiera resulta cómodo.

## Autorrepetición y un menú

Un menú quiere un paso al pulsar y luego, si el jugador sigue manteniendo la dirección, más pasos: primero tras una pausa, y luego rápidos. Como la cuenta dice cuánto tiempo lleva pulsado el control, eso es aritmética, sin temporizador propio:

```c
// para menús: verdadero en el fotograma de la pulsación, y de nuevo cuando el control lleva pulsado 'delay'
// fotogramas, y después cada 'interval' fotogramas
int pad_repeat( Pad* pad, int control, int delay, int interval )
{
    int held = pad->count[ control ];

    if( held == 1 )
        return 1;

    return held >= delay && ( held - delay ) % interval == 0;
}
```

Con un retardo de 20 y un intervalo de 4 es verdadero en las cuentas 1, 20, 24, 28, 32, ... Un control soltado tiene una cuenta negativa y nunca coincide. [`menu.c`](examples/ch08-input/menu.c) es un menú de ajustes: ARRIBA y ABAJO mueven el cursor (dando la vuelta en los extremos), IZQUIERDA y DERECHA cambian el valor bajo él dentro de su rango, y A elige en el fotograma en que se pulsa.

```c
    // ARRIBA y ABAJO: el cursor da la vuelta
    if( pad_repeat( &pad, PAD_DOWN, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + 1 ) % ITEMS;
        moves++;
    }
    if( pad_repeat( &pad, PAD_UP, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + ITEMS - 1 ) % ITEMS;
        moves++;
    }
```

![El menú con el cursor en PLAY después de mantener ABAJO 20 fotogramas; la cuenta de DOWN lee 20 y se han disparado 3 movimientos](images/ch08-menu.png)

El guion pulsa ABAJO brevemente una vez y luego lo mantiene 40 fotogramas. El cursor se mueve con la pulsación breve, en la cuenta 20 (la imagen: DOWN lee 20 y se han contado 3 movimientos: la pulsación breve, la pulsación que inicia el mantenido y la repetición en 20) y después cada 4 fotogramas, y en total el mantenido produce 7 movimientos. Mantener DERECHA 35 fotogramas sobre SPEED lo subió de 5 a 10, de nuevo en 1, 20, 24, 28 y 32.

> [!TIP]
> Los valores típicos son un retardo de 15 a 30 fotogramas (de un cuarto a medio segundo) y un intervalo de 3 a 6. Guárdalos como constantes con nombre: son el "tacto" del menú y lo primero que hay que ajustar. La misma función sirve para el disparo rápido: `pad_repeat( pad, PAD_B, 8, 8 )` dispara al pulsar y cada 8 fotogramas, como hace [la demo](#una-demo-completa-dos-naves-y-un-menú-de-pausa).

## Varios mandos

[`ports.c`](examples/ch08-input/ports.c) toma una instantánea `Pad` por puerto y las imprime todas:

```c
Pad pads[ PAD_PORTS ];

void update( void )
{
    // una instantánea por puerto, todas tomadas al principio del fotograma
    for( int port = 0; port < PAD_PORTS; port++ )
        pad_read( &pads[ port ], port );
}
```

Dos jugadores son dos puertos, 0 y 1, y la regla que importa es la que ya se ha dicho: **cada lectura es del puerto seleccionado**. El código que lee la A del segundo jugador con `gamepad_button_a()` sin un `select_gamepad( 1 )` antes lee lo que se seleccionó por última vez, normalmente el del jugador 1. `pad_read` selecciona primero, siempre, y un juego que lee a través de ella no puede olvidarlo. El número de un puerto es un dato del hardware, no un "jugador": di una vez, en un solo sitio, que el puerto 0 es el jugador 1.

### Entrada programada en cualquier puerto

`v32shot` (una captura de los fotogramas que elijas de un cartucho, a partir de un guion) recibe un comando por línea, `<frame> press|release|tap <port> <control>` y `<frame> connect <port> <0|1>`, con el número de fotograma de la consola (el cartucho empieza hacia el 250, después del logotipo de la BIOS). `tap` pulsa un control y lo suelta en el fotograma siguiente. El mando 0 está conectado por defecto; cualquier otro puerto lo tiene que conectar el guion, y un puerto que no está conectado **ignora sus controles**:

```text
# ports.script
0 connect 0 1
0 connect 1 1
270 press 2 a           # ignored: port 2 is not connected
280 press 0 start
290 connect 2 1
300 press 2 a
310 press 1 b
330 connect 1 0         # unplugged
```

```sh
$ v32shot $V32_BIOS bin/ports.v32 ports.script obj/ports 320 340
```

![ports.c en el fotograma 320: los puertos 0, 1 y 2 conectados; START lee 41 en el puerto 0, B 11 en el puerto 1, A 21 en el puerto 2; la pulsación en el puerto 2 antes de conectarlo no dejó rastro](images/ch08-ports.png)

La ejecución responde a las preguntas que plantea el modelo. La pulsación en el puerto 2 antes del fotograma 290 no hizo nada (A lee 21 solo desde el fotograma 300). El puerto 3 nunca se conectó y lee -3600 todo el tiempo. Y en el fotograma 330, cuando se "desconecta" el puerto 1, su cuenta de B no siguió contando: **una desconexión reinicia todos los controles del puerto a -3600**. La última línea de la pantalla, `get_selected_gamepad()`, vale 3: leer los mandos dejó seleccionado el último, que es por lo que la siguiente lectura de cualquier cosa debe volver a seleccionar.

`v32orun -p` programa solo el mando 0 (`-p "300:Right=1;330:Right=-1"`); usa `v32shot` para dos jugadores.

### Conectado y desconectado

`gamepad_is_connected()` es la forma de distinguir un puerto vacío de un mando que nadie está tocando: ambos leen -3600. Un juego tiene que decidir qué significa un mando ausente, y hay tres políticas razonables:

- **Ignorarlo.** Un juego de un jugador lee solo el puerto 0.
- **Tratarlo como "no está jugando".** La segunda nave solo existe mientras el mando 1 está conectado: omite su actualización y su dibujo, y dilo en el HUD. [La demo](#una-demo-completa-dos-naves-y-un-menú-de-pausa) lo hace con un mando que nunca llegó.
- **Detenerse y esperar.** Un mando que estaba conectado y **desaparece** en mitad de la partida (un cable, una pila, un jugador que se va) no debería dejar una nave volando con la última entrada, y su cuenta ya bajó a -3600. La demo hace una pausa y lo espera. Para notarlo, recuerda el `connected` del fotograma anterior: `was_connected && !connected` es el momento de la pérdida.

## Una demo completa: dos naves y un menú de pausa

[`ships.c`](examples/ch08-input/ships.c) lo junta todo, sobre las texturas y regiones del [capítulo 7](07-graphics.es.md#regiones-y-puntos-de-anclaje) (la nave, un disparo y un bloque que se estira en paneles; `make_assets.py` escribe el PNG). Dos naves vuelan con dos mandos:

| Control | Acción |
|---|---|
| Cruceta | volar: `pad_direction_normalized`, así que las diagonales son tan rápidas como las rectas; la nave se orienta hacia la última dirección |
| A | un disparo por pulsación: `pad_pressed` |
| B | mantener para disparo rápido: `pad_repeat( pad, PAD_B, 8, 8 )` |
| START | pausa (el jugador que lo pulsó controla el menú de pausa) |
| Y | mostrar u ocultar la capa de depuración |

Un disparo que acierta suma un impacto y hace parpadear al objetivo. El estado es una pequeña máquina, `STATE_PLAY`, `STATE_PAUSED` y `STATE_LOST_PAD` ([capítulo 6](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida)), y `update` tiene cuatro pasos. El primero es el único que toca el hardware, y el segundo vigila si un mando desaparece:

```c
void update( void )
{
    // 1. lee cada mando, una vez; nada de lo de abajo vuelve a tocar el hardware
    for( int i = 0; i < PLAYERS; i++ )
        pad_read( &players[ i ].pad, i );

    // 2. un mando que estaba hace un fotograma y ya no está detiene el juego
    if( state != STATE_LOST_PAD )
    {
        for( int i = 0; i < PLAYERS; i++ )
        {
            if( players[ i ].was_connected && !players[ i ].pad.connected )
            {
                state_before_lost = state;
                lost_player = i;
                state = STATE_LOST_PAD;
            }
        }
    }
    // ... se actualiza was_connected, el interruptor de depuración y luego la máquina de estados
```

La máquina de estados juega, maneja el menú desde el mando del jugador que pausó, o espera:

```c
        case STATE_PLAY:
            for( int i = 0; i < PLAYERS; i++ )
            {
                if( !players[ i ].pad.connected )
                    continue;               // nadie pilota esta nave

                if( pad_pressed( &players[ i ].pad, PAD_START ) )
                {
                    menu_owner = i;
                    cursor = MENU_RESUME;
                    state = STATE_PAUSED;
                }
                update_player( &players[ i ] );
            }
            update_shots( &players[ 0 ], &players[ 1 ] );
            update_shots( &players[ 1 ], &players[ 0 ] );
            break;

        case STATE_PAUSED:
            update_menu( &players[ menu_owner ].pad );
            break;

        case STATE_LOST_PAD:
            if( players[ lost_player ].pad.connected )
                state = state_before_lost;      // vuelve a lo que estaba haciendo, jugar o el menú
            break;
```

`update_player` es donde se usan los controles, cada uno de la forma que le conviene:

```c
    float dx, dy;
    pad_direction_normalized( pad, &dx, &dy );

    player->x += dx * SHIP_SPEED;
    player->y += dy * SHIP_SPEED;

    // A: un disparo por pulsación. B: un disparo al pulsar, y luego cada 8 fotogramas mientras se mantiene
    if( pad_pressed( pad, PAD_A ) )
        fire( player );

    if( pad_repeat( pad, PAD_B, 8, 8 ) )
        fire( player );
```

El guion de [`ships.script`](examples/ch08-input/ships.script) hace que el jugador 1 vuele hacia arriba y a la derecha y dispare, que el jugador 2 vuele a la izquierda manteniendo B, luego Y, START y ABAJO en el mando 0, y desconecta y vuelve a conectar el mando 1:

![Jugando: la nave cian ha hecho un disparo; la naranja ha hecho cinco, disparo rápido con 8 fotogramas de separación mientras vuela a la izquierda](images/ch08-ships-play.png)

![En pausa por el jugador 1: el cursor en Debug overlay (movido con ABAJO), la capa mostrando las cuentas de los dos mandos, el juego detenido](images/ch08-ships-pause.png)

![Mando 2 desconectado: el juego muestra PAD DISCONNECTED, plug in pad 2; la capa muestra el mando 2 NOT conn. con todas las cuentas a -3600, y el mando 1 sigue contando su RIGHT mantenido](images/ch08-ships-lost.png)

En la última imagen el Right del mando 0 sigue contando (171) mientras nada se mueve en el juego: el *hardware* sigue, y es el *programa* el que ha dejado de usarlo. Cuando el guion vuelve a conectar el mando 1 (en el fotograma 460 de la consola), la partida continúa donde estaba.

### La capa de depuración

Cuando la entrada "no funciona", la primera pregunta es siempre qué le están diciendo al programa. `draw_debug` en `ships.c` es el monitor de [antes](#el-monitor), como un panel sobre el juego para los dos mandos: cada control en una fila, en amarillo mientras está pulsado, con su cuenta, y el estado de conexión arriba. Se activa y desactiva con Y en cualquier estado, porque una ayuda de depuración a la que no puedes llegar mientras el juego está en pausa sirve de poco. El bucle es la razón de ser del enum:

```c
        for( int control = 0; control < PAD_CONTROLS; control++ )
        {
            set_multiply_color( pad->count[ control ] > 0 ? color_yellow : color_gray );
            print_at( x, 190 + control * 15, pad_names[ control ] );
            draw_int( x + 70, 190 + control * 15, "", pad->count[ control ] );
        }
```

## Errores comunes

**Comprobar `> 0` cuando quieres decir `== 1`.** `if( gamepad_button_a() > 0 ) fire();` dispara en cada fotograma en que el botón está pulsado: sesenta disparos por segundo, y una sola pulsación de una décima de segundo dispara seis. En `edges.c` la misma pulsación de 7 fotogramas contó 7 con `> 0` y 1 con `== 1`. Usa `== 1` para "una vez por pulsación", y `> 0` para "mientras está pulsado".

**Comprobar `== 1` para algo que tiene que verse.** `== 1` es verdadero durante **un fotograma**, y solo lo es si el programa lee en ese fotograma. Un fotograma que se pasa del presupuesto ([capítulo 6](06-game-loop-and-timing.es.md#qué-pasa-cuando-te-pasas-del-presupuesto)) es un fotograma en el que el programa no lee. [`slow.c`](examples/ch08-input/slow.c) hace demasiado trabajo, de modo que cada pasada lleva dos fotogramas, y cuenta seis pulsaciones de dos fotogramas de dos maneras:

![slow.c tras seis pulsaciones: == 1 contó 3, la comprobación de flanco contó 6](images/ch08-slow.png)

`A == 1` captó tres de ellas. Las otras tres se leyeron en su *segundo* fotograma (cuenta 2). La comprobación "pulsado ahora y no pulsado en la lectura anterior", que guarda la cuenta anterior, las capta las seis:

```c
        if( a == 1 )
            by_count++;
        if( a > 0 && previous <= 0 )
            by_edge++;
        previous = a;
```

(Una pulsación más corta que la pasada, de un solo fotograma, aún puede escapársele a ambas: empezó y terminó mientras el programa estaba ocupado). La cura es mantener el fotograma dentro de su presupuesto, [que el capítulo 6 mide](06-game-loop-and-timing.es.md#el-presupuesto-de-ciclos); la comprobación con la cuenta anterior es la segunda línea de defensa para una entrada que no debe perderse.

**Olvidar `select_gamepad` al cambiar de jugador.** Los registros muestran el mando seleccionado, así que una lectura para el jugador 2 sin un `select_gamepad( 1 )` antes lee el que se seleccionara por última vez, y entonces los dos jugadores se mueven con el mismo mando. Lee a través de una función que seleccione (`pad_read`), y hazlo para cada puerto en cada fotograma.

**Leer el mando en `draw`.** Dibujar no debe cambiar nada ([capítulo 6](06-game-loop-and-timing.es.md#la-forma-de-un-bucle-de-juego)), y una lectura en `draw` hace que dependa, sin que se note, del puerto seleccionado y de si el dibujo se ejecuta en este fotograma. Lee en `update`, en un struct, y dibuja a partir del estado del juego.

**Tratar -3600 como un error.** Es lo que lee un control que nadie ha tocado, y lo que leen *todos* los controles de un mando ausente. Comprueba `gamepad_is_connected()` para lo segundo, y `> 0` para lo primero.

**Cambiar de estado con un botón mantenido.** Un START que pausa con `> 0` pausa y reanuda en fotogramas alternos mientras está pulsado. Todo lo que conmuta es un `== 1` (o un `== -1`, "al soltar": útil para botones que no deben dispararse cuando el jugador los mantiene para otra cosa).

**Usar `gamepad_direction` para los flancos.** Solo informa del estado mantenido. Un menú que se mueve con `gamepad_direction` recorre toda la lista en unos pocos fotogramas; usa las cuentas, con [`pad_repeat`](#autorrepetición-y-un-menú).

## Resumen

- Cuatro puertos, once controles digitales cada uno. `select_gamepad( n )` elige el puerto; todas las lecturas posteriores son de él. `gamepad_is_connected()` es un simple sí o no.
- Una lectura es una cuenta de fotogramas con signo: positiva es pulsado durante esos fotogramas (`1` es el fotograma en que bajó), negativa es suelto durante esos fotogramas (`-1` es el fotograma en que se soltó), y `-3600` es sin tocar o ausente. Pulsado es `> 0`, recién pulsado `== 1`, recién soltado `== -1`; el hardware lleva la contabilidad.
- La entrada se captura al inicio de cada fotograma. Lee cada mando una vez, en un struct, en `update`; `draw` nunca toca el mando.
- `gamepad_direction` da enteros (-1, 0, 1), y `gamepad_direction_normalized` floats que hacen que una diagonal sea tan larga como una recta.
- Las cuentas hacen sencillos la autorrepetición (`held == 1`, o `held >= delay` y cada `interval`), los tiempos de carga y las pulsaciones largas.
- Dos jugadores son dos puertos, cada uno leído a través de su propio `Pad`; un mando desconectado lee -3600 en todo, y un juego decide si ignorarlo o esperarlo.
- Prueba la entrada programada con `v32shot` (cualquier puerto, `connect`, `press`, `tap`, `release`) o con `v32orun -p` (puerto 0).

El [capítulo 9](09-sound.es.md) le da sonido al juego.

---

← [7. Gráficos](07-graphics.es.md) · [Índice](README.es.md) · [9. Sonido](09-sound.es.md) →

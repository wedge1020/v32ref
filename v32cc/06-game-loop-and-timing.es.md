[English](06-game-loop-and-timing.md) | **Español** | [Français](06-game-loop-and-timing.fr.md)

# 6. Bucle de juego y temporización

Un juego de Vircon32 es un bucle que se ejecuta una vez por **fotograma**, sesenta veces por segundo, y hace las mismas cuatro cosas cada vez: leer el mando, cambiar el estado del juego, dibujarlo y decirle a la consola que ha terminado. Este capítulo trata de ese bucle y del **tiempo**: qué hace la consola en el límite entre fotogramas y qué le pide `end_frame()`, cuánto puede hacer un programa en un fotograma y cómo medirlo, qué pasa cuando hace demasiado, cómo contar fotogramas y convertirlos en segundos, cómo obtener números aleatorios y cómo organizar un juego entero (título, partida, fin de partida) como una máquina de estados. Termina con un juego pequeño y completo que lo usa todo, y una lista de los errores que comete la gente.

Necesitas el [capítulo 5](05-c-on-vircon32.es.md) (la máquina de palabras, las cabeceras) y una compilación que funcione ([capítulo 4](04-the-build-pipeline.es.md)). Los programas están en [`examples/ch06-loop/`](examples/ch06-loop/README.es.md). El dibujo aquí es deliberadamente mínimo (texto, un sprite, rectángulos); el [capítulo 7](07-graphics.es.md) trata los gráficos como es debido, y el [capítulo 8](08-input.es.md) trata el mando.

## Contenido

- [El modelo de fotogramas](#el-modelo-de-fotogramas)
  - [Qué hace end_frame](#qué-hace-end_frame)
  - [Qué pasa cuando te pasas del presupuesto](#qué-pasa-cuando-te-pasas-del-presupuesto)
- [La forma de un bucle de juego](#la-forma-de-un-bucle-de-juego)
- [El presupuesto de ciclos](#el-presupuesto-de-ciclos)
  - [Medir con el contador de ciclos](#medir-con-el-contador-de-ciclos)
  - [Medir desde fuera: v32orun -b](#medir-desde-fuera-v32orun--b)
  - [Qué aspecto tiene pasarse del presupuesto](#qué-aspecto-tiene-pasarse-del-presupuesto)
- [Contadores de fotogramas y temporizadores](#contadores-de-fotogramas-y-temporizadores)
  - [Fotogramas, no segundos](#fotogramas-no-segundos)
  - [Una cuenta atrás y texto parpadeante](#una-cuenta-atrás-y-texto-parpadeante)
  - [La fecha y la hora del día](#la-fecha-y-la-hora-del-día)
- [Números aleatorios](#números-aleatorios)
- [Una máquina de estados para título, partida y fin de partida](#una-máquina-de-estados-para-título-partida-y-fin-de-partida)
  - [Con un enum y un switch](#con-un-enum-y-un-switch)
  - [Con una tabla de funciones](#con-una-tabla-de-funciones)
  - [Cuál elegir](#cuál-elegir)
- [Una demo completa: bounce](#una-demo-completa-bounce)
- [Trampas comunes](#trampas-comunes)
- [Resumen](#resumen)

## El modelo de fotogramas

La consola funciona por **fotogramas**, 60 por segundo ([referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)). La CPU va a 15.000.000 de ciclos por segundo, ejecuta una instrucción por ciclo y, por tanto, dispone de **250.000 ciclos por fotograma** para trabajar. No hay nada más en el sistema que se ejecute "en segundo plano" para tu programa: cuando el fotograma termina, se muestra la imagen que ha construido la GPU y empieza el siguiente fotograma.

Un fotograma tiene tres partes ([cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)):

```mermaid
flowchart LR
    A["<b>1. Inicio del fotograma</b><br/>TIM_FrameCounter + 1<br/>TIM_CycleCounter = 0<br/>se borra la marca de espera<br/>se rellena el presupuesto de píxeles de la GPU<br/>la SPU genera el audio de este fotograma<br/>se captura el estado del mando"] --> B["<b>2. La CPU ejecuta</b><br/>una instrucción por ciclo,<br/>hasta WAIT o HLT,<br/>o 250.000 ciclos,<br/>o un error de la CPU"]
    B --> C["<b>3. Fin del fotograma</b><br/>se muestra la imagen<br/>una tarjeta de memoria modificada<br/>se vuelve a escribir"]
    C --> A
```

Hay cuatro consecuencias que dan forma a cualquier juego:

- **El límite entre fotogramas es el latido.** El contador de fotogramas avanza una vez por fotograma, nada más le dice al programa la hora, y todo lo que tu programa hace en un fotograma (todos sus comandos de dibujo y de sonido) se ve como un único lote.
- **La entrada se captura al inicio del fotograma.** Leer el mando dos veces en un fotograma da la misma respuesta; lo que lees no puede cambiar mientras trabajas.
- **Un fotograma tiene un presupuesto fijo de ciclos**, y **un fotograma que termina antes no hace más largo el siguiente.** Si tu programa termina su trabajo en 20.000 ciclos y espera, los otros 230.000 ciclos de ese fotograma simplemente no se usan.
- **La GPU también tiene un presupuesto**: nueve pantallas de píxeles por fotograma ([presupuesto de píxeles de la GPU](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)). Lo que se dibuja por encima se descarta. El [capítulo 7](07-graphics.es.md) lo trata; este capítulo solo lo menciona cuando un error en el bucle lo agota.

### Qué hace end_frame

`end_frame()` está en `time.h`, y es una instrucción:

```c
// espera a que termine el fotograma actual
// (la CPU se bloquea hasta que empieza el siguiente fotograma)
void end_frame()
{
    asm{ "wait" }
}
```

`WAIT` activa la marca de espera de la CPU; la CPU deja de ejecutar y **continúa al inicio del siguiente fotograma**, en la instrucción posterior a `WAIT` ([`WAIT`](../asmref.es.md#wait)). Ese es todo el mecanismo de ritmo. No hay temporizador que programar ni espera que ajustar: llama a `end_frame()` una vez por pasada del bucle y el bucle se ejecuta a 60 pasadas por segundo, siempre que el trabajo quepa en el presupuesto. La espera cede el resto de los ciclos del fotograma.

Donde se encuentran la BIOS y el cartucho: la consola arranca con la BIOS, que muestra su logotipo durante unos 250 fotogramas y luego arranca el cartucho. El contador de fotogramas no se reinicia, así que **en un programa el contador no empieza en 0**; empieza donde lo dejó la BIOS. (En las ejecuciones de este capítulo el primer fotograma del cartucho es el 250). Los temporizadores deberían ser diferencias ([más abajo](#fotogramas-no-segundos)).

### Qué pasa cuando te pasas del presupuesto

Si el programa no llega a `WAIT` en 250.000 ciclos, la consola **corta el fotograma**: se muestra la imagen, empieza el siguiente fotograma, el contador de ciclos vuelve a 0 y el programa **sigue donde estaba**. No se pierde nada ni se repite nada; el trabajo simplemente tarda más de un fotograma en terminar. Un bucle de juego cuyas pasadas llevan 1,5 fotogramas de trabajo se ejecuta a 40 pasadas por segundo, lo que parece cámara lenta. [Más abajo](#qué-aspecto-tiene-pasarse-del-presupuesto) se muestra con números reales.

## La forma de un bucle de juego

El bucle tiene la misma forma en todos los juegos, y esa forma es lo que lo mantiene sencillo. [`loop.c`](examples/ch06-loop/loop.c) es todo él:

```c
// todo el estado del juego: una posición y una cuenta de fotogramas
int player_x = 316;
int player_y = 170;
int frames = 0;

// 1. lee el mando y cambia el estado (aquí no se dibuja)
void update( void )
{
    int dx, dy;

    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );

    player_x += dx * 3;
    player_y += dy * 3;
    frames++;
}

// 2. muestra el estado (aquí no se cambia)
void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, "Move the @ with the D-pad" );
    draw_int( 8, 28, "frames run by this program: ", frames );
    draw_int( 8, 48, "get_frame_counter():        ", get_frame_counter() );
    print_at( player_x, player_y, "@" );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();       // 3. espera al siguiente fotograma
    }
    return 0;
}
```

![La pantalla de loop.c después de mantener el mando a la derecha y luego abajo: una @ abajo y a la derecha del centro, y los dos contadores](images/ch06-loop.png)

(`draw_int` es una función auxiliar de dos líneas de `hud.h`; convierte una etiqueta y un número en texto con `itoa`, como hacía `show.h` en el capítulo 5).

```mermaid
flowchart LR
    S(["inicio"]) --> I["inicializa el juego"]
    I --> U["update:<br/>lee la entrada,<br/>cambia el estado"]
    U --> D["draw:<br/>borra, dibuja cada<br/>objeto a partir del estado"]
    D --> E["end_frame:<br/>espera al siguiente fotograma"]
    E --> U
```

La razón para mantener **update** y **draw** como dos funciones, incluso en un programa diminuto, es que tienen reglas distintas:

- **Update cambia el estado y no dibuja nada.** Se puede ejecutar sin pantalla: para una prueba, para una repetición, para un avance rápido, o dos veces en un fotograma si alguna vez quieres ponerte al día. Lee el mando, mueve cosas, cuenta temporizadores, decide qué pasa.
- **Draw lee el estado y no cambia nada.** Se puede omitir, o ejecutar en cualquier orden, sin alterar el juego. Borra la pantalla y luego dibuja cada objeto a partir del estado, así que nunca tiene que recordar lo que dibujó en el fotograma anterior.
- **Borra y luego dibuja, en cada fotograma.** `clear_screen` primero: la consola no borra la imagen anterior por ti, y un fotograma que no dibuja algo no lo muestra. Redibujarlo todo en cada fotograma es el modelo; no hay memoria de sprites que mantenga un objeto en pantalla.

Los juegos de esta serie siguen además tres costumbres. El estado vive en **globales normales o en un struct**, no repartido entre variables locales, para que `draw` pueda verlo. El movimiento va en **unidades por fotograma** (píxeles por fotograma, fotogramas de un temporizador): el fotograma es el reloj, así que una velocidad de 3 significa 3 píxeles en cada fotograma, y 180 píxeles por segundo. Y `end_frame()` se **llama exactamente una vez** por pasada, al final.

## El presupuesto de ciclos

El presupuesto es de **250.000 ciclos por fotograma**, y un ciclo es una instrucción. Parece mucho, y para la mayoría de los juegos lo es: un fotograma de [`loop.c`](examples/ch06-loop/loop.c) cuesta unos 5.400 ciclos, el 2% del presupuesto, casi todo en dibujar texto. Las cifras de las siguientes secciones son para código tal como lo escribe v32cc, que **no optimiza nada**: cada local vive en memoria, así que cada sentencia carga y almacena ([capítulo 5](05-c-on-vircon32.es.md#qué-hace-el-hardware-y-cuánto-cuesta); el [capítulo 18](18-advanced-features.es.md) cuenta lo que recupera `v32opt`).

### Medir con el contador de ciclos

`get_cycle_counter()` devuelve los ciclos transcurridos **dentro del fotograma actual**: vale 0 al inicio del fotograma y sube uno por instrucción ([puerto de tiempo](../asmref.es.md#time)). Léelo lo más tarde posible en el fotograma y sabrás cuánto del fotograma ha usado tu programa. [`budget.c`](examples/ch06-loop/budget.c) hace eso y te deja cambiar la cantidad de trabajo con la cruceta (ARRIBA añade 1.000 unidades de trabajo ficticio por fotograma, ABAJO las quita):

```c
// algo de trabajo: unos 14 ciclos por unidad tal como lo compila v32cc
void do_work( int count )
{
    for( int i = 0; i < count; i++ )
        sink += i * 3;
}

int main( void )
{
    while( 1 )
    {
        // update
        select_gamepad( 0 );
        if( gamepad_up() == 1 )   units += 1000;
        if( gamepad_down() == 1 ) units -= 1000;
        if( units < 0 ) units = 0;
        do_work( units );

        // draw (la cifra del fotograma anterior: la de este aún no se conoce)
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        draw_int( 8,  8, "units of work:    ", units );
        draw_int( 8, 28, "cycles used:      ", used );
        draw_int( 8, 48, "percent of frame: ", used * 100 / CYCLES_PER_FRAME );
        draw_int( 8, 68, "frame counter:    ", get_frame_counter() );

        // el coste de todo el fotograma hasta aquí, leído lo más tarde posible
        used = get_cycle_counter();
        end_frame();
    }
    return 0;
}
```

Con 12.000 unidades de trabajo (doce pulsaciones de ARRIBA):

![La pantalla de budget.c: 12000 unidades de trabajo, 174517 ciclos usados, el 69 por ciento del fotograma](images/ch06-budget.png)

La cifra que se muestra es la del fotograma **anterior** (un programa no puede mostrar un número que aún no ha medido), y es *todo* hasta la última instrucción antes de `end_frame()`, incluido el dibujo: 174.517 ciclos, el 69% del presupuesto. Más o menos 14 ciclos por unidad de trabajo, una base de unos 6.000 ciclos para las cuatro líneas de texto, y a partir de ahí puedes saber dónde está el techo: (250.000 - 5.900) / 14 = unas 17.000 unidades.

> [!TIP]
> El texto es la parte cara de una pantalla sencilla: `print_at` dibuja un glifo por carácter con sus propios comandos de GPU, unos 60 ciclos cada uno. Cien caracteres son 6.000 ciclos. Una pantalla de juego con una puntuación y unas pocas etiquetas paga poco; una pantalla llena de texto paga mucho. El [capítulo 7](07-graphics.es.md) tiene las cifras.

### Medir desde fuera: v32orun -b

También puedes medir **sin cambiar el programa**: el ejecutor sin interfaz de v32sim, `v32orun`, imprime los ciclos de cada fotograma con `-b`, una línea por fotograma:

```text
FC <frame> <cycles> <overrun 0 or 1>
```

Ejecuta `budget` con tres pulsaciones de ARRIBA programadas (`-p` programa el mando 0; `Up=1` pulsa y `Up=-1` suelta, una por fotograma) y mira cuatro fotogramas:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -b \
      -p "300:Up=1;301:Up=-1;330:Up=1;331:Up=-1;360:Up=1;361:Up=-1" \
      | awk '/^FC/ && ($2==296||$2==302||$2==332||$2==362)'
FC 296 5923 0
FC 302 20267 0
FC 332 34353 0
FC 362 48353 0
```

La primera línea es el fotograma anterior a cualquier pulsación (5.923 ciclos: el texto), y cada 1.000 unidades añade unos 14.000 ciclos, como dice la propia lectura del programa. `-q` oculta los mensajes de exceso de cada fotograma, `-f` es el número de fotogramas a ejecutar (la BIOS se lleva 250 de ellos), y el final de la salida es una línea `STATUS` con el número de fotogramas, el total de ciclos y `overruns=`. Algunas cifras reales de los programas de este capítulo:

| Programa | Ciclos por fotograma | De 250.000 |
|---|---|---|
| `loop.c` (unos 90 caracteres de texto) | 5.443 | 2,2% |
| `states.c`, pantalla de título | 1.256 | 0,5% |
| `states.c`, jugando | 1.452 | 0,6% |
| `ball.c`, título / jugando | 579 / 1.640 | 0,2% / 0,7% |
| `budget.c` con 12.000 unidades | unos 175.000 | 69% |

Lo importante de la tabla es cuánto margen hay: un juego como `ball.c` usa bastante menos del uno por ciento. El presupuesto importa cuando tienes cientos de objetos que mover o hacer colisionar en cada fotograma, que es donde entran la organización de datos del [capítulo 5](05-c-on-vircon32.es.md#structs-y-arrays) y el optimizador del [capítulo 18](18-advanced-features.es.md).

### Qué aspecto tiene pasarse del presupuesto

[`overrun.c`](examples/ch06-loop/overrun.c) hace unos 340.000 ciclos de trabajo por pasada de su bucle, y cuenta pasadas y fotogramas:

```c
while( 1 )
{
    // unos 340.000 ciclos: más que los 250.000 de un fotograma
    for( int i = 0; i < 28000; i++ )
        sink += i * 3;

    loops++;

    clear_screen( make_color_rgb( 60, 20, 20 ) );
    draw_int( 8,  8, "passes of the loop:   ", loops );
    draw_int( 8, 28, "frames that went by:  ", get_frame_counter() - first_frame );
    draw_int( 8, 48, "frames per pass x100: ", ( get_frame_counter() - first_frame ) * 100 / loops );
    end_frame();
}
```

![La pantalla de overrun.c: 75 pasadas del bucle, pasaron 149 fotogramas, 198 fotogramas por pasada multiplicado por 100](images/ch06-overrun.png)

75 pasadas llevaron 149 fotogramas: **dos fotogramas por pasada**, así que el bucle se ejecuta a 30 pasadas por segundo. La vista por fotograma muestra por qué:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/overrun.v32 -f 270 -b | awk '/^FC/ && $2>=249 && $2<=254'
FC 249 20 0
FC 250 250000 1
FC 251 119093 0
FC 252 250000 1
FC 253 119018 0
FC 254 250000 1
```

Uno de cada dos fotogramas usa los 250.000 ciclos completos y se **corta** (la última columna, 1 = exceso); el fotograma siguiente termina la pasada con los 119.000 ciclos restantes, llega a `WAIT` y cede el resto de ese fotograma. El ejecutor también lo dice en su salida: `F250: frame budget exhausted without WAIT`, y `overruns=` en la línea `STATUS` final los cuenta.

Pasarse del presupuesto no es un cuelgue, y nada se lo señala al programa. Un juego que lo hace **va lento, a saltos**: cada pasada es un múltiplo de un fotograma, así que los objetos que se mueven "3 píxeles por fotograma" se mueven 3 píxeles por *pasada*. Dos cosas lo ocultan y una lo revela:

- En un emulador rápido el exceso parece fluido, porque el anfitrión muestra los fotogramas de todos modos.
- El contador de fotogramas lo revela, como antes: si `get_frame_counter()` avanza 2 o más entre dos pasadas de tu bucle, te has saltado un fotograma. Imprime la diferencia durante el desarrollo.
- **El contador de ciclos miente después de un exceso.** Se reinicia a 0 al inicio de cada fotograma, así que un programa que lo lee al final de una pasada que se ha pasado del presupuesto solo ve los ciclos de la *cola* (la propia medición del programa muestra entonces una cifra demasiado pequeña):

![La pantalla de budget.c con 20000 unidades de trabajo: 36431 ciclos usados, el 14 por ciento, aunque el fotograma se pasó del presupuesto](images/ch06-budget-over.png)

Eso es `budget.c` con 20.000 unidades: el 14% no es el coste del fotograma (unos 290.000 ciclos, el equivalente a dos fotogramas), sino lo avanzado que estaba el programa en el *segundo* fotograma cuando leyó el contador. Mide con `v32orun -b` cuando sospeches un exceso: cuenta los ciclos por fotograma desde fuera.

## Contadores de fotogramas y temporizadores

`time.h` te da:

| Función o macro | Devuelve |
|---|---|
| `get_frame_counter()` | los fotogramas desde el encendido o el reinicio; vale 1 durante el primer fotograma |
| `get_cycle_counter()` | los ciclos transcurridos en el fotograma actual |
| `get_date()` | la fecha de la consola: el año en los 16 bits altos, los días transcurridos del año en los 16 bajos (0 es el 1 de enero) |
| `get_time()` | los segundos transcurridos desde las 00:00 del día actual (de 0 a 86399) |
| `translate_date( date, &d )` | rellena un `date_info` con `year`, `month` (de 1 a 12) y `day` |
| `translate_time( time, &t )` | rellena un `time_info` con `hours`, `minutes` y `seconds` |
| `end_frame()` | espera al siguiente fotograma |
| `sleep( frames )` | `end_frame()` en un bucle hasta que pasen esos fotogramas (**fotogramas**, no segundos; bloquea el programa) |
| `frames_per_second` | la macro 60 |
| `frame_time` | la macro `( 1.0 / frames_per_second )`, un fotograma en segundos |

### Fotogramas, no segundos

**Cuenta en fotogramas.** El tiempo en un juego es el número de fotogramas que han pasado: es exacto (un fotograma es un fotograma tanto si el anfitrión es rápido como si es lento), se detiene cuando dejas de contar, se repite igual cada vez y no necesita conversión hasta que lo muestras. Los segundos (`get_time()`) vienen del reloj del anfitrión, avanzan una vez por segundo y sirven para mostrar la hora del día, no para la jugabilidad.

Hay dos maneras de cronometrar algo en fotogramas:

- **Comparar con el contador de fotogramas.** Guarda `start = get_frame_counter()` y comprueba `get_frame_counter() - start`. El temporizador sigue corriendo cuando el juego está en pausa, y es una *diferencia*, así que no importa que el contador no empezara en 0.
- **Contar una variable hacia abajo (o hacia arriba).** Cada actualización hace `time_left--`. Este **se detiene cuando dejas de actualizar** (una pausa, un menú), que suele ser lo que quiere un juego. `ball.c`, más abajo, lo usa.

### Una cuenta atrás y texto parpadeante

[`timers.c`](examples/ch06-loop/timers.c) muestra el primer tipo, con todas las conversiones que vas a necesitar:

```c
#define COUNTDOWN_FRAMES ( 10 * frames_per_second )     // diez segundos

int start = get_frame_counter();

while( 1 )
{
    int elapsed   = get_frame_counter() - start;
    int remaining = COUNTDOWN_FRAMES - elapsed;
    if( remaining < 0 )
        remaining = 0;

    draw_int(   8,  28, "whole seconds:          ", elapsed / frames_per_second );
    draw_float( 8,  48, "seconds (float):        ", elapsed * frame_time );
    draw_int(   8,  88, "countdown, seconds left: ", ( remaining + frames_per_second - 1 ) / frames_per_second );

    // texto parpadeante: visible 30 fotogramas, oculto 30 fotogramas
    if( ( elapsed / 30 ) % 2 == 0 )
        print_at( 8, 118, "** BLINK **" );
    ...
```

![La pantalla de timers.c, 230 fotogramas después del inicio: 3 segundos enteros, 3.83333 segundos, quedan 370 fotogramas de cuenta atrás, quedan 7 segundos, milisegundos 3000 frente a 3833, y el reloj](images/ch06-timers.png)

- **Los segundos a partir de fotogramas** son una división por `frames_per_second`. En enteros trunca (230 fotogramas son 3 segundos enteros); como float, `elapsed * frame_time` da 3.83333.
- **Una cuenta atrás mostrada en segundos redondea hacia arriba**: `( remaining + 59 ) / 60`. Con un simple `/ 60` la pantalla muestra 0 durante todo el último segundo, y un jugador espera ver 1 hasta que se acaba el tiempo.
- **El parpadeo** es la cuenta de fotogramas dividida por el semiperiodo, módulo 2. `( elapsed / 30 ) % 2` está encendido 30 fotogramas y apagado 30: dos parpadeos por segundo. Cuenta `elapsed` desde el propio inicio del estado (la pantalla de título lo hace desde `title_frames` en `ball.c`) para que el parpadeo empiece siempre "encendido".
- **La división entera del tiempo**, el despiste clásico, es el penúltimo par de líneas de la captura. `elapsed / 60 * 1000` divide primero y va a saltos de 1000 (3000); `elapsed * 1000 / 60` multiplica primero y es exacto (3833). Multiplica primero y divide al final; el producto solo se desborda pasados unos 2 millones de fotogramas, nueve horas de juego. Y `1 / 60` en enteros es 0, así que `elapsed * ( 1 / 60 )` siempre es 0: escribe `1.0 / 60`, o usa `frame_time`.

### La fecha y la hora del día

`get_date()` y `get_time()` son el reloj de la consola, que viene de la máquina anfitriona. Son lo que usa una pantalla de reloj, una marca de "última partida" o un puzle con semilla diaria; **no** son un temporizador de juego (resolución de un segundo), y no son estables entre anfitriones ni entre ejecuciones. `translate_date` y `translate_time` rellenan los structs de `time.h`; la mitad inferior de la captura anterior muestra el resultado:

```c
date_info date;
time_info time;
translate_date( get_date(), &date );
translate_time( get_time(), &time );
// date.year, date.month, date.day; time.hours, time.minutes, time.seconds
```

(La captura muestra el reloj de la máquina que la tomó. `v32orun --fixed-time` fija una fecha y una hora para ejecuciones que deben repetirse, como las pruebas). Los structs `date_info` y `time_info` son los de las cabeceras originales y se usan por sus nombres de etiqueta, como señaló el capítulo 5.

> [!NOTE]
> `translate_date` en la cabecera original trata un año como bisiesto cuando es divisible por 4 y no por 100, así que se equivoca en años como 2000, que son divisibles por 400. Solo importa si muestras fechas de esos años.

## Números aleatorios

`misc.h` tiene el generador de números aleatorios de la consola, dos funciones que leen y escriben un puerto de E/S ([RNG](../asmref.es.md#rng)):

```c
int rand()                  // el valor actual del generador, y luego avanza
void srand( int seed )      // fija el valor actual (una semilla de 0 se ignora)
```

El generador es congruencial lineal, `next = ( current * 48271 ) mod 2147483647`, así que `rand()` devuelve un número de **1 a 2.147.483.646**: nunca negativo y nunca 0. De ahí salen tres reglas:

- **Sin semilla, la secuencia es la misma en cada encendido.** Tras un reinicio los primeros valores son 1, 48271, 182605794, etc. A veces es lo que quieres (una prueba, una repetición, un puzle fijo). Para un juego que deba ser distinto cada vez, ponle una semilla.
- **La misma semilla da la misma secuencia.** `srand( 12345 )` hace que los siguientes valores sean 12345, 595905495, ... siempre.
- **Saca el rango con `%`, no con `&`.** Los bits bajos de este tipo de generador son débiles, y `rand() % n` para un `n` pequeño va bien.

[`random.c`](examples/ch06-loop/random.c) lo hace todo:

```c
// un entero aleatorio de low a high, ambos incluidos
int random_range( int low, int high )
{
    return low + rand() % ( high - low + 1 );
}

// un float aleatorio desde 0 hasta 1 (sin incluirlo)
float random_unit( void )
{
    return ( rand() % 10000 ) / 10000.0;
}
```

![La pantalla de random.c: el primer rand() es 1 y el segundo 48271; srand(12345) da 12345, luego 595905495 y otra vez 12345; 6000 tiradas de un dado dan unas 1000 de cada cara; un float aleatorio y un entero aleatorio de -5 a 5](images/ch06-random.png)

Las dos primeras líneas son el inicio sin semilla (1 y 48271); luego `srand( 12345 )` reinicia la secuencia y la misma semilla la repite. Las seis caras de 6.000 tiradas caen cerca de 1.000 cada una, dentro de lo normal por azar.

**Poner la semilla a partir del reloj** es la forma habitual de obtener una partida distinta cada vez. Hay dos fuentes disponibles, y ninguna es buena por sí sola: `get_time()` solo cambia una vez por segundo, y `get_frame_counter()` vale lo mismo en el mismo punto de cada encendido. Combínalas, como hace `random.c` (`srand( get_time() * 60 + get_frame_counter() )`), o mejor, **pon la semilla en el momento en que el jugador pulsa START en la pantalla de título**: el ritmo del humano es la parte impredecible, y el contador de fotogramas ahí es distinto cada vez. `ball.c` lo hace así:

```c
srand( get_frame_counter() + 1 );     // una partida distinta cada vez que se pulsa START
```

(El `+ 1` evita que la semilla sea nunca 0, que `srand` ignora).

## Una máquina de estados para título, partida y fin de partida

Un juego rara vez es un único cuerpo de bucle. Tiene una pantalla de título, el juego, una pausa, una pantalla de fin de partida, y cada una lee la entrada y dibuja de forma distinta. La herramienta para eso es una **máquina de estados**: el juego está siempre en exactamente un *estado*, `update` y `draw` hacen lo que dice ese estado, y el estado cambia en momentos definidos.

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: se acaba el tiempo
    GAME_OVER --> TITLE: START
```

### Con un enum y un switch

El estado es un `enum`, una global guarda el valor actual, y `update` y `draw` hacen cada uno un switch sobre él. [`states.c`](examples/ch06-loop/states.c) es un juego pequeño con tres estados: START empieza, A suma un punto, a los cinco segundos se acaba la partida y START vuelve al título:

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER };

enum State state = STATE_TITLE;
int score     = 0;
int time_left = 0;            // fotogramas

// todo cambio de estado pasa por aquí, así que entrar en un estado tiene un solo sitio donde prepararse
void change_state( enum State next )
{
    if( next == STATE_PLAY )
    {
        score = 0;
        time_left = 5 * frames_per_second;
    }
    state = next;
}

void update( void )
{
    select_gamepad( 0 );

    switch( state )
    {
        case STATE_TITLE:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_PLAY:
            if( gamepad_button_a() == 1 )
                score++;
            time_left--;
            if( time_left <= 0 )
                change_state( STATE_GAME_OVER );
            break;

        case STATE_GAME_OVER:
            if( gamepad_button_start() == 1 )
                change_state( STATE_TITLE );
            break;
    }
}
```

`draw` es un segundo `switch` sobre el mismo enum. El bucle de `main` es el de [`loop.c`](#la-forma-de-un-bucle-de-juego) y no tiene ni idea de que hay estados.

![Cuatro pantallas de states.c: el título, la partida con la puntuación y los segundos restantes, el fin de partida con la puntuación, y otra vez el título](images/ch06-states.png)

Dos detalles merecen convertirse en costumbre. **Todo cambio de estado pasa por una función**, `change_state`, que es donde va el código de "entrar en el estado" (reiniciar la puntuación, arrancar el temporizador, reproducir un sonido): escrito en `update`, se repetiría en cada sitio que cambia de estado. Y **`gamepad_button_start() == 1` es una pulsación, no mantener pulsado**: un botón informa de cuántos fotogramas lleva pulsado, 1 en el primero, así que `== 1` se dispara una vez. Si se mantiene pulsado en el título y se comprueba con `> 0`, START empezaría la partida y, todavía pulsado, la pondría en pausa en el siguiente fotograma. (El [capítulo 8](08-input.es.md) lo trata).

Como un `switch` sobre un enum con cinco o más casos próximos es una [tabla de saltos](05-c-on-vircon32.es.md#enums-switch--static-e-inline), el despacho cuesta un puñado de instrucciones haya los estados que haya.

### Con una tabla de funciones

El mismo juego, con el despacho al revés: [`states_table.c`](examples/ch06-loop/states_table.c) da a cada estado tres funciones propias, **enter**, **update** y **draw**, y una **tabla** de ellas indexada por el enum:

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER, STATE_COUNT };

// lo que puede hacer un estado: prepararse, actualizar, dibujar (los tipos de puntero se comprueban)
typedef struct
{
    void ( *enter )( void );
    void ( *update )( void );
    void ( *draw )( void );
} StateFunctions;

// la tabla: una fila por estado, en el orden del enum (datos constantes, así que vive en ROM)
const StateFunctions states[ STATE_COUNT ] =
{
    [ STATE_TITLE ]     = { title_enter, title_update, title_draw },
    [ STATE_PLAY ]      = { play_enter,  play_update,  play_draw  },
    [ STATE_GAME_OVER ] = { over_enter,  over_update,  over_draw  },
};

void change_state( enum State next )
{
    state = next;
    states[ state ].enter();
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );
        states[ state ].update();

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        states[ state ].draw();

        end_frame();
    }
    return 0;
}
```

Las funciones son normales (`play_update` es el caso `STATE_PLAY` de la primera versión, palabra por palabra). El bucle principal llama **a través de un puntero**, `states[ state ].update()`, y `change_state` llama al `enter` del nuevo estado. Un puntero a función, `void ( *update )( void )`, es una palabra, una dirección del cartucho, y llamarlo es un `call` indirecto. Esta es otra construcción **más allá del dialecto original**, que no tiene declaradores de puntero a función (el compilador original responde `expected a type`); en v32cc es C normal, y la tabla es un array `const` de structs, así que está en ROM como cualquier otro ([capítulo 5](05-c-on-vircon32.es.md#const-la-rom-y-dónde-viven-los-datos)). Los inicializadores designados `[ STATE_PLAY ] = ...` mantienen cada fila ligada a su valor del enum sea cual sea el orden en que se escriban.

Las dos versiones se comportan igual y cuestan casi lo mismo: **1.452 ciclos por fotograma jugando con el switch, 1.446 con la tabla**, medidos con `v32orun -b`. Las capturas son idénticas, así que aquí están los cuatro momentos de la versión con tabla:

![Cuatro pantallas de states_table.c: el título, la partida, el fin de partida, otra vez el título: lo mismo que states.c](images/ch06-states_table.png)

### Cuál elegir

| | enum y `switch` | tabla de funciones |
|---|---|---|
| el código de un estado | repartido entre `update`, `draw` y `change_state` | junto, en sus propias funciones |
| añadir un estado | un caso en cada switch, más el enum | el enum, una fila, tres funciones |
| código compartido entre estados | fácil: va encima del switch | necesita una función a la que llamen varios estados |
| el bucle | no sabe nada de los estados | tampoco sabe nada de los estados |
| un caso olvidado | el compilador no avisa; el switch no hace nada | **una fila que falta es un cero**: `states[ n ].update()` llama a la dirección 0, lo que es un cuelgue; mantén `STATE_COUNT` y la tabla juntos |
| coste | unas pocas instrucciones de despacho | una carga y una llamada indirecta; lo mismo, en la práctica |

Usa el **switch** para un puñado de estados pequeños: es el que menos código lleva, y puedes ver todo el juego en un sitio. Pasa a la **tabla** cuando cada estado tenga código propio de verdad (un menú con un cursor, el juego, una pantalla de récords, una página de ajustes), porque entonces el archivo deja de ser tres switches largos que no comparten nada más que el enum. También escala a lo que hacen los tres tutoriales: Pong, Snake y el scroller tienen cada uno un título, el juego y un fin de partida, y la máquina de estados es lo que mantiene `main` en tres líneas.

## Una demo completa: bounce

[`ball.c`](examples/ch06-loop/ball.c) lo junta todo: un juego con una pantalla de título, una pelota que rebota en las paredes, una pausa con START, una cuenta atrás de 15 segundos mostrada como una barra y una pantalla de fin de partida con el número de rebotes. Usa todo lo anterior: el bucle de update/draw, los fotogramas como reloj, los números aleatorios y una máquina de estados con cuatro estados (del tipo enum y switch, ya que cada estado es corto).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START (pone la semilla de los números aleatorios)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: 900 fotogramas de juego
    GAME_OVER --> TITLE: START
```

El programa empieza con las indicaciones del cartucho (una textura, `sprites.png`, hecha por [`make_assets.py`](examples/ch06-loop/make_assets.py): una pelota blanca sombreada en los primeros 32 x 32 y un bloque sólido a su lado), y su **estado** es un struct y unas pocas globales:

```c
#title "bounce"
#texture TEX_SPRITES "assets/sprites.png"

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_GAME_OVER };

// la pelota: centro, velocidad en píxeles por fotograma, tinte
typedef struct
{
    int x, y;
    int vx, vy;
    int color;
} Ball;

enum State state = STATE_TITLE;
Ball ball;
int bounces   = 0;
int time_left = 0;               // fotogramas de juego restantes
int title_frames = 0;            // fotogramas pasados en el título (para el parpadeo)
```

**Empezar una partida** pone la semilla del generador y elige una dirección y una velocidad aleatorias. `change_state` es el único sitio que sabe qué significa entrar en un estado:

```c
// una velocidad aleatoria: de 2 a 5 píxeles por fotograma, en una dirección aleatoria
int random_speed( void )
{
    int speed = 2 + rand() % 4;
    return ( rand() % 2 ) ? speed : -speed;
}

void start_game( void )
{
    srand( get_frame_counter() + 1 );     // una partida distinta cada vez que se pulsa START

    ball.x = ( FIELD_LEFT + FIELD_RIGHT ) / 2;
    ball.y = ( FIELD_TOP + FIELD_BOTTOM ) / 2;
    ball.vx = random_speed();
    ball.vy = random_speed();
    ball.color = color_white;

    bounces = 0;
    time_left = PLAY_FRAMES;
}

void change_state( enum State next )
{
    if( state == STATE_TITLE && next == STATE_PLAY )
        start_game();

    if( next == STATE_TITLE )
        title_frames = 0;

    state = next;
}
```

Volver de la pausa a la partida *no* llama a `start_game`, porque `change_state` comprueba que el estado anterior era el título: reanudar conserva la pelota y el tiempo. **Update** es la parte que hay que leer con atención, porque la pausa no es más que *no llamar a `update_play`*:

```c
case STATE_PLAY:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PAUSED );
    else
        update_play();
    break;

case STATE_PAUSED:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PLAY );
    break;
```

`update_play` mueve la pelota según su velocidad, la hace rebotar invirtiendo la velocidad y limitando la posición cuando cruza una pared, cuenta un rebote y hace `time_left--`, que es por lo que la cuenta atrás se queda quieta durante una pausa (es el temporizador del tipo variable). **Draw** tiene un caso para PLAY y PAUSED a la vez (la pausa dibuja la misma escena y añade una palabra), una pantalla distinta para el título y el fin de partida, y el parpadeo del título:

```c
case STATE_TITLE:
    print_at( 270, 140, "B O U N C E" );

    // parpadeo: visible medio segundo, oculto medio segundo
    if( ( title_frames / 30 ) % 2 == 0 )
        print_at( 250, 200, "press START" );
    break;

case STATE_PLAY:
case STATE_PAUSED:
    draw_field();
    draw_ball();
    print_at( 16, 14, "TIME" );
    draw_int( 540, 14, "bounces ", bounces );

    if( state == STATE_PAUSED )
        print_at( 275, 170, "PAUSED" );
    break;
```

Las paredes y la barra de tiempo son una sola región, el bloque sólido, **estirada** a cualquier tamaño con la escala de dibujo (`fill_rect` fija la escala, dibuja y restaura el color), y el ancho de la barra es la fracción de tiempo restante, **multiplicando primero** (`time_left * 400 / PLAY_FRAMES`) para que la división entera no redondee a cero. La pelota se tiñe con `set_multiply_color`, y A le da un color aleatorio. El [capítulo 7](07-graphics.es.md) explica las regiones, los puntos de anclaje, la escala y el tinte; el programa solo los usa.

Las capturas salen de una ejecución con guion: START en el fotograma 300 empieza la partida, A en el 380 cambia el color de la pelota, START en el 450 pone la pausa y en el 520 la quita, y la cuenta atrás termina hacia el fotograma 1270:

```text
1 connect 0 1
300 tap 0 start
380 tap 0 a
450 tap 0 start
520 tap 0 start
```

| Título (fotograma 275) | Jugando (fotograma 420) |
|---|---|
| ![La pantalla de título: B O U N C E y las palabras press START](images/ch06-ball-title.png) | ![El juego: paredes, una pelota verde, la barra de tiempo casi llena y el número de rebotes](images/ch06-ball-play.png) |
| **En pausa (fotograma 480)** | **Fin de partida (fotograma 1330)** |
| ![La misma escena con la palabra PAUSED en el centro; la barra de tiempo es más corta que antes](images/ch06-ball-paused.png) | ![La pantalla de fin de partida: GAME OVER, bounces 16, press START](images/ch06-ball-gameover.png) |

```sh
$ v32shot StandardBios.v32 bin/ball.v32 ball.script obj/shot 275 420 480 1330
```

(`v32shot` escribe `obj/shot275.ppm`, etc.; cualquier herramienta de imágenes los convierte a PNG). El juego cuesta unos 1.640 ciclos por fotograma mientras se juega, el 0,7% del presupuesto.

## Trampas comunes

**Olvidar `end_frame()`.** El programa no deja de funcionar, y ahí está el problema: la consola corta cada fotograma a los 250.000 ciclos y el bucle da vueltas por las pasadas entre medias. [`noendframe.c`](examples/ch06-loop/noendframe.c) es un bucle que dibuja un número y se olvida de esperar. En 150 fotogramas hizo 11.004 pasadas, unas 73 por fotograma, cada una con un `clear_screen` y dos líneas de texto enviadas a la GPU:

![La pantalla de noendframe.c: pasadas del bucle 11004, contador de fotogramas 401](images/ch06-noendframe.png)

```text
F299: frame budget exhausted without WAIT
STATUS FRAMES_EXHAUSTED frames=300 cycles=12536059 ip=20000038 overruns=50 gpu_dropped=136410 (in 50 frames, first F250: over the GPU's 9-screen pixel budget)
```

Cada fotograma se pasa del presupuesto, y la GPU descartó 136.410 dibujos en 50 fotogramas: lo que se agota primero es el presupuesto de píxeles, no la CPU. Un juego escrito así ejecutaría su lógica docenas de veces por fotograma (así que todo se mueve a la velocidad equivocada), quemaría la CPU del anfitrión y dibujaría de forma poco fiable. Si algo va demasiado rápido, comprueba que `end_frame()` está en el bucle y se alcanza en cada pasada (un `continue` que se lo salta es una forma habitual de perderlo).

**Bucles de espera activa.** Esperar a algo dando vueltas, `while( get_frame_counter() < until ) { }`, no usa `end_frame()`, así que el programa no hace nada visible ni lee la entrada hasta que termina. [`busywait.c`](examples/ch06-loop/busywait.c) espera dos segundos cuando pulsas B; el contador sigue avanzando, y lo mismo el informe del ejecutor:

```text
FC 300 2420 0
FC 301 250000 1
FC 302 250000 1
...
FC 420 250000 1
FC 421 11 0
```

Cada fotograma de la espera son 250.000 ciclos completos de nada (y la pantalla conserva la última imagen: ni actualización, ni dibujo, ni lectura de la entrada). Espera **por fotogramas en el bucle principal**: un contador que decrementas en cada actualización, como en `states.c`. `sleep( frames )` de `time.h` es correcto (llama a `end_frame()` por dentro), pero también bloquea: no pasa nada más hasta que vuelve. Úsalo para una pantalla de presentación, nunca en un juego que deba seguir respondiendo.

**Hacer trabajo después de `end_frame()`.** El código posterior a `end_frame()` se ejecuta al *inicio del siguiente fotograma*, y lo que dibuja lo borra el siguiente `clear_screen`, que es lo primero que hace el bucle. [`afterframe.c`](examples/ch06-loop/afterframe.c):

```c
clear_screen( make_color_rgb( 20, 24, 40 ) );
print_at( 8, 8, "drawn before end_frame: visible" );
end_frame();
print_at( 8, 28, "drawn after end_frame: never seen" );
```

![La pantalla de afterframe.c: solo se ve la primera línea de texto](images/ch06-afterframe.png)

Solo se llega a ver la primera línea. La regla: **todo lo que deba verse se dibuja antes de `end_frame()`, y `end_frame()` es la última sentencia del bucle.** Lo mismo vale para los comandos de sonido y cualquier otra cosa enviada a un dispositivo: tiene efecto en el fotograma en que se emite. (Las actualizaciones del estado después de `end_frame()` no hacen daño; esto trata solo del orden entre dibujar, borrar y esperar).

**División entera del tiempo.** `elapsed / 60 * 1000` va a saltos de un segundo, `1 / 60` es 0, una cuenta atrás que redondea hacia abajo muestra 0 durante todo su último segundo; consulta [fotogramas, no segundos](#una-cuenta-atrás-y-texto-parpadeante) más arriba.

**Leer el contador de ciclos después de un exceso**, que solo mide la cola del segundo fotograma ([más arriba](#qué-aspecto-tiene-pasarse-del-presupuesto)).

**Usar segundos para la jugabilidad.** `get_time()` tiene una resolución de un segundo y viene del reloj del anfitrión; un temporizador de juego construido sobre él va a tirones, no se puede pausar y cambia entre ejecuciones. Usa fotogramas.

**Movimiento que depende de la tasa de fotogramas sin darte cuenta.** Una velocidad escrita como "píxeles por fotograma" es correcta mientras el bucle llegue a tiempo a su fotograma. Si un nivel tiene tanto en pantalla que se pasa del presupuesto, todo el juego se ralentiza, a saltos, no un poco. Mide la pantalla más cargada con `v32orun -b` antes de decidir que es lo bastante rápida.

**Poner una semilla constante.** `srand( 1234 )` en el código hace que todas las partidas sean idénticas, lo que es un fallo en un juego y una ventaja en una prueba. Y `srand( 0 )` no hace nada.

## Resumen

- La consola funciona a **60 fotogramas por segundo**, de 250.000 ciclos cada uno, una instrucción por ciclo. `end_frame()` es la instrucción `WAIT`: cede el resto del fotograma y continúa al inicio del siguiente. Ese es todo el ritmo.
- Un bucle de juego es **leer la entrada, actualizar, dibujar, `end_frame()`**. **Update** cambia el estado y no dibuja nada; **draw** lee el estado, borra y lo dibuja todo; `end_frame()` va al final, una vez por pasada.
- Más de 250.000 ciclos entre dos `WAIT` es un **exceso**: el fotograma se corta y el trabajo termina en el siguiente, así que el juego va lento, en fotogramas enteros. Mide con `get_cycle_counter()` leído al final del fotograma, o desde fuera con `v32orun -b`, que imprime los ciclos por fotograma y señala los excesos.
- **El tiempo son fotogramas.** `get_frame_counter()` cuenta desde el encendido (no desde tu programa), así que un temporizador es una diferencia o una variable que cuenta hacia abajo. Los segundos son `frames / 60`; multiplica antes de dividir. `get_date()` y `get_time()` son el reloj del anfitrión, solo para mostrarlo.
- **`rand()`** devuelve de 1 a 2.147.483.646 a partir de un generador que se repite en cada encendido hasta que lo inicializas con **`srand`**; pon la semilla cuando el jugador pulse START; saca los rangos con `%`.
- Una **máquina de estados** es un enum y un switch, o una tabla const de funciones enter/update/draw (punteros a función, más allá del dialecto original); todos los cambios pasan por un único `change_state`.
- Los errores clásicos son un `end_frame()` que falta, un bucle de espera activa, dibujar después de `end_frame()`, la división entera del tiempo y fiarse del contador de ciclos después de un exceso.

Lo siguiente: los gráficos, que aquí se han mantenido al mínimo. El [capítulo 7](07-graphics.es.md) trata de las texturas, las regiones y los puntos de anclaje, del dibujo con zoom, rotación, tinte y mezcla, y del presupuesto de píxeles con el que chocaron las trampas de arriba.

---

← [5. C en Vircon32](05-c-on-vircon32.es.md) · [Índice](README.es.md) · [7. Gráficos](07-graphics.es.md) →

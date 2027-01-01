[English](15-the-c-library.md) | **Español** | [Français](15-the-c-library.fr.md)

# 15. La biblioteca de C

Todo lo anterior usaba las cabeceras estándar de Vircon32: pequeñas, orientadas a palabras y suficientes para un juego. v32cc también puede enlazar una **biblioteca de C** de verdad, que se elige con `--hosted`: `printf` y `scanf`, `malloc` con un montón que puedes inspeccionar, `<string.h>`, `<stdlib.h>` (`qsort`, `strtod`), `<math.h>`, una **terminal de texto** dibujada con la fuente de la BIOS, curses, **archivos en la tarjeta de memoria** y un asignador experimental por arenas. Este capítulo muestra cómo funciona cada parte en esta máquina, qué cuesta y, con franqueza, para qué sirve un programa hospedado.

Necesitas el [capítulo 5](05-c-on-vircon32.es.md) y una compilación que funcione ([capítulo 4](04-the-build-pipeline.es.md)). La parte de la tarjeta se apoya en el [capítulo 13](13-data-tilemaps-and-saves.es.md), que trata de las partidas guardadas de un juego; este capítulo trata de la biblioteca en conjunto y limita el solapamiento a un ejemplo. Los programas están en [`examples/ch15-libc/`](examples/ch15-libc/README.es.md).

**Qué se ejecutó.** Todos los programas se compilaron con v32cc `20270101-release` (`--hosted`), se ensamblaron con v32as `20270101-release`, se empaquetaron con `packrom` y se ejecutaron sin interfaz en v32sim `20270101-release` con `--console` (que imprime la pantalla de texto en la terminal), entrada programada y un archivo de tarjeta de memoria. La salida que se cita abajo es esa salida.

## Contenido

- [Qué hace --hosted](#qué-hace---hosted)
- [Para qué sirve un programa hospedado](#para-qué-sirve-un-programa-hospedado)
- [printf en la terminal de texto](#printf-en-la-terminal-de-texto)
- [malloc en esta máquina](#malloc-en-esta-máquina)
- [Arenas: v32arena.h](#arenas-v32arenah)
- [Cadenas, números y matemáticas](#cadenas-números-y-matemáticas)
- [La terminal, el mando y curses](#la-terminal-el-mando-y-curses)
- [Archivos en la tarjeta de memoria](#archivos-en-la-tarjeta-de-memoria)
- [Qué cuesta](#qué-cuesta)
- [Errores comunes](#errores-comunes)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)

## Qué hace --hosted

Según la guía de usuario de v32cc, y confirmado con el compilador:

- las cabeceras de la biblioteca se buscan **antes** que las estándar (donde las dos tienen un `string.h`, `math.h` o `time.h`, gana el de la biblioteca; `video.h`, `input.h` y las demás cabeceras de la consola siguen disponibles, y el `time.h` de la biblioteca sigue declarando `end_frame()` y `get_cycle_counter()`);
- **`NULL` vale 0**, no -1, porque la biblioteca está escrita para eso (`--null` lo cambia);
- se enlaza `libc.v32a` (`libc-std.v32a` con `--standard`; `--hosted-libc=v32nix` elige la variante para el núcleo v32nix, que no tiene terminal), y volver de `main` llama a `exit`;
- el enlace sigue eliminando lo que nada usa, así que solo pagas por lo que llamas. Pasa `--hosted` también al enlace cuando compiles con `-c`.

La consola no tiene terminal ni sistema de archivos, así que la biblioteca no da por supuesto ninguno: la salida pasa por un **gancho** (hook). Hasta que se conecta uno, la salida de `printf` se tira. El programa conecta la pantalla propia de la biblioteca con `v32_stdio_terminal()` (abajo), o un arnés de pruebas conecta la suya.

Todo se cuenta en palabras: `char` es una palabra, `sizeof( int )` vale 1, `double` es un float de 32 bits y `long long` tiene 32 bits. Los modificadores de longitud de `printf` (`l`, `ll`, `h`, `z`) se aceptan y se ignoran. Los tamaños que se pasan a `malloc`, `fread` y `qsort` están en **palabras**.

## Para qué sirve un programa hospedado

Seamos francos: **un juego rara vez necesita la biblioteca de C.** Cuesta decenas de miles de palabras de ROM (la tabla de [más abajo](#qué-cuesta)) frente a los pocos cientos de un programa estándar; el texto mediante `printf` es mucho más lento que `print_at`; y las cabeceras estándar ya te dan dibujo, sonido, entrada y un montón. Un juego que cabe en `video.h` debería quedarse ahí.

Hospedado es la elección correcta para:

- **Herramientas y utilidades en modo texto** en la consola: una calculadora, un visor hexadecimal, un inspector de tarjetas, un pequeño intérprete. `printf`, `scanf` y una terminal son justo lo que quieren.
- **Pruebas y arneses**: `printf` a la pantalla de texto es la forma más rápida de sacar números de un programa, y `v32sim --console` imprime esa pantalla en tu terminal, así que una prueba puede ser un programa hospedado cuya salida se compara.
- **Ports** de programas de C existentes que ya usan `stdio`, `qsort`, `malloc`, `strtod`.
- **Prototipos**: un programa hospedado puede desarrollarse con `printf` y reescribirse después sobre las cabeceras estándar.

Lo hospedado y los juegos se mezclan: `video.h` sigue funcionando en un programa hospedado, así que un juego puede usar `snprintf` para una línea de puntuación, o los archivos de la tarjeta para una partida guardada ([capítulo 13](13-data-tilemaps-and-saves.es.md#el-mismo-trabajo-con-archivos)), y pagar solo por eso.

## printf en la terminal de texto

[`hello.c`](examples/ch15-libc/hello.c):

```c
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();                           // stdout, stderr y stdin van a la pantalla de texto

    printf( "Hello, %s!\n", "v32cc" );
    printf( "6 * 7 = %d, in hex %#x, in a field |%6d| and left-aligned |%-6d|\n", 6 * 7, 6 * 7, 6 * 7, 6 * 7 );
    printf( "pi = %.5f, 1/3 = %8.3f, big = %e\n", 3.14159265, 1.0 / 3.0, 123456.789 );
    ...
```

![La terminal de texto mostrando la salida de hello.c y, en amarillo, [Press START]](images/ch15-hello.png)

`<v32term.h>` es una pantalla de texto de **80 x 24** celdas de 8 x 15 píxeles dibujadas con la fuente de la BIOS, con 12 colores de tinta y vídeo inverso. `v32_stdio_terminal()` le conecta `stdout`, `stderr` y `stdin` (`stdin` línea a línea, escrita en un teclado en pantalla que se maneja con el mando). Los caracteres solo se dibujan donde han cambiado, en el siguiente `end_frame` o vaciado. Cuando `main` termina, la biblioteca muestra `[Press START]` y, al pulsar START, **reinicia el cartucho**; `v32_exit_prompt = NULL` se lo salta. `printf` admite los flags, la anchura y la precisión habituales, `%d %i %u %o %x %X %c %s %p %f %e %g %a`; la conversión de coma flotante es exacta (`%.40f` de 0.1 imprime el valor real del float).

Lo que cuesta una llamada, medido con el contador de ciclos de la consola por [`measure.c`](examples/ch15-libc/measure.c) (cada cifra es una llamada, menos 8 ciclos por leer el contador, en un fotograma de 250.000 ciclos):

| Operación | Ciclos |
|---|---|
| `putchar( 'x' )` | 150 |
| `puts( "Hello, 42" )` | 1.337 |
| `printf( "Hello, %d\n", 42 )` | 2.207 |
| `printf( "Hello, %.2f\n", 42.5 )` | 6.051 |
| `snprintf( buf, 40, "%d", 42 )` | 637 |
| `v32term_flush()` después de escribir cuatro líneas | 9.007 |
| `malloc( 100 )` y después `free` | 410 |

Un `printf` con un float cuesta 2,7 veces un `printf` con un entero, y el **vaciado**, la parte que dibuja, es el mayor coste de todos (un dibujo de la GPU por cada celda cambiada). Una pantalla de texto por fotograma es asumible; un `printf` por fotograma en el bucle de un juego para mostrar una puntuación no es para lo que está `print_at`. Para una línea de puntuación en un juego, `snprintf` a un búfer y `print_at` cuesta una fracción.

## malloc en esta máquina

El `misc.h` estándar también tiene un `malloc`; la biblioteca hospedada lo sustituye por el suyo, descrito en `man v32-heap`. Los dos empiezan en la palabra 1.048.576, así que **usa solo uno**.

**Distribución.** El montón es una región de la RAM: por defecto, de la palabra 1.048.576 (1M) a la 3.932.159; las palabras por debajo son para las globales y, por encima, el último cuarto de megapalabra es la pila. Es una secuencia de **bloques, cada uno con una cabecera de tres palabras** (su tamaño, si está libre y el bloque anterior). Una petición toma el **bloque libre más pequeño que sea suficientemente grande** (mejor ajuste) y lo divide; `free` fusiona el bloque con un vecino libre a cualquiera de sus lados. Los datos más pequeños son 2 palabras. Cuando nada cabe, `malloc` devuelve `NULL` y pone `errno` a `ENOMEM`. `v32_set_heap( start, end )` mueve el montón a otra región, antes del primer `malloc`.

```mermaid
flowchart LR
    g["0: globales, desde la palabra 1"] --> h["1M: inicio del montón"]
    h --> b1["cab. 3 + bloque"] --> b2["cab. 3 + bloque"] --> b3["cab. 3 + bloque libre"]
    b3 --> e["3.75M: fin del montón"] --> s["la pila, desde 4M hacia abajo"]
```

[`heap.c`](examples/ch15-libc/heap.c) reserva, libera e imprime el montón con `v32_heap_info`, que informa de las palabras de datos usadas, las libres y el mayor bloque libre:

```text
-- the library's heap (all sizes are words)
at the start             used       0  free 2883581  largest 2883581
a = malloc( 100 )        used     100  free 2883478  largest 2883478
b = malloc( 1000 )       used    1100  free 2882475  largest 2882475
free( a )                used    1000  free 2882575  largest 2882475
c = malloc( 50 )         used    1050  free 2882522  largest 2882475
c is in a's old place: yes
everything freed         used       0  free 2883581  largest 2883581
malloc( 4000000 ) gives NULL, errno says: out of memory
```

Léelo: cada reserva mueve `free` en su tamaño más 3 (la cabecera: de 2.883.581 a 2.883.478 hay 103); después de `free( a )` el hueco es el mejor ajuste para `c`, así que `c` cae en el sitio que tenía `a`, y liberarlo todo devuelve los números a donde empezaron. El primer montón del que haces `malloc` es un único bloque libre grande, así que `largest` es la mayor petición que puede tener éxito. La memoria es un recurso que un juego rara vez necesita pedir a `malloc`: los capítulos [5](05-c-on-vircon32.es.md#structs-y-arrays) y [11](11-tutorial-snake.es.md#un-mundo-de-celdas) dimensionan sus arrays por su máximo, que es la respuesta habitual.

## Arenas: v32arena.h

`<v32arena.h>` es una alternativa **experimental** (desde `20261124-dev`): una arena es una región **que tú le das** (un array static, por ejemplo), repartida con un puntero que avanza. Reservar es una comparación y una suma, **sin cabecera**; y **marcar / liberar** libera de un solo paso todo lo reservado desde una marca. Está pensada para programas con *fases* (un nivel, un fotograma) en los que todo lo creado en la fase muere con ella.

| Llamada | Qué hace |
|---|---|
| `v32_arena_init( &a, region, words, flags )` | una arena sobre `words` palabras de RAM |
| `v32_arena_alloc( &a, n )`, `v32_arena_zalloc` | `n` palabras, sin sobrecoste; no se pueden liberar por separado |
| `v32_arena_malloc( &a, n )` | un bloque al estilo de malloc: 2 palabras de sobrecoste, `v32_arena_free` funciona con él |
| `v32_arena_mark_top( &a )` / `v32_arena_release( &a, m )` | recordar la cima / liberar todo lo posterior |
| `v32_arena_info( &a, &used, &left, &peak )` | estadísticas |

Quedarse sin memoria tiene arreglo: `NULL`, la arena sin cambios y `a.failures` incrementado. La segunda mitad de `heap.c`:

```text
-- an arena over a 4096-word array
empty                    used     0  left  4096  peak     0
level loaded             used  1202  left  2894  peak  1202
tiles at pool + 0, names at pool + 1001
level released           used     0  left  4096  peak  1202
alloc( 5000 ): NULL, failures counted: 1
```

El bloque en bruto de 1000 palabras ocupó exactamente 1000; el bloque al estilo de malloc de 200 palabras ocupó 202 (una palabra de cabecera y otra de pie, por eso `names` está en `pool + 1001`); y la liberación devolvió las 1.202 de golpe, mientras `peak` recuerda el máximo. En un cartucho **desnudo**, sin `--hosted`, un archivo fuente escribe `#define V32ARENA_IMPLEMENTATION` antes del include y la arena no necesita nada de ninguna biblioteca (ver [la tabla de costes](#qué-cuesta): 1.168 bytes de salida de v32as, unas 290 palabras). `V32_ARENA_CHECK` envenena las palabras liberadas y detecta liberaciones incorrectas, para depurar. La API todavía puede cambiar; consulta `docs/ARENA.md` en el proyecto v32cc.

## Cadenas, números y matemáticas

La biblioteca ofrece el `<string.h>` ISO (con un `strcpy` que devuelve su destino, `strdup`, `strtok`, `strerror`), `<ctype.h>`, `<stdlib.h>` (`strtod`, `strtol`, `qsort`, `bsearch`, `rand`) y `<math.h>` (el conjunto de C99, construido sobre las instrucciones `SIN`, `ACOS`, `ATAN2`, `LOG` y `POW` de la CPU, con precisión de `float` para `double`). [`strmath.c`](examples/ch15-libc/strmath.c) es una pequeña herramienta de texto: lee números de un texto con `strtod`, los ordena con `qsort`, imprime estadísticas con `printf` y `sqrt`, y después cuenta palabras con `strtok` y un `qsort` de cadenas:

![La terminal: los números ordenados, media 15.500 y desviación 32.110, y trece palabras con sus cuentas](images/ch15-strmath.png)

Dos detalles de máquina de palabras. `qsort( base, count, size, compare )` recibe el tamaño del elemento en **palabras**, así que para `float` o `char*` es **1**; y la comparación recibe punteros a los elementos (`*(const float*)a`, y para cadenas `*(const char* const*)a`). Y `strtok` escribe en su cadena, así que dale una copia en RAM (aquí, `strdup`), no un literal, que está en ROM.

## La terminal, el mando y curses

`<v32term.h>` es más que un destino para `printf`: `v32term_goto`, `v32term_text( y, x, s, attr )`, `v32term_box`, acceso a nivel de celda, y un mando (`v32pad_poll()` una vez por fotograma, y después `v32pad_hit( V32PAD_A )`, `v32pad_down`, `v32pad_any_hit`). El teclado es `v32term_getkey()`, que por defecto muestra el teclado en pantalla; un programa que tenga su propia idea de las teclas pone en `v32term_key_source` su propia función.

`<curses.h>` es el curses clásico sobre la terminal (ventanas, `box`, `printw`, `mvaddch`, `getch`; sin pares de colores, pads ni paneles). [`bounce.c`](examples/ch15-libc/bounce.c) instala una fuente de teclas que devuelve `h j k l` para la cruceta y ERR cuando no se pulsa nada, y después escribe un bucle de curses normal:

![curses en la consola: un recuadro, un título y una línea de estado, un * y unos cuantos puntos que deja atrás](images/ch15-bounce.png)

Las llamadas de modo (`cbreak`, `noecho`, `nodelay`) solo anotan flags en esta implementación; las teclas siempre vienen de la fuente de teclas, una por cada `getch`. El programa de arriba se ejecutó con entrada de mando programada.

## Archivos en la tarjeta de memoria

`#include <v32card.h>` y `v32_card_use( "SIGNATURE" )` antes del primer `fopen` hacen de la tarjeta de memoria el lugar donde viven los archivos. A partir de ahí, `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `fscanf`, `rename`, `remove` y `stat` funcionan sobre archivos que siguen ahí la próxima vez. La disposición (una firma, una cabecera, un directorio de 16 nombres de hasta 23 caracteres y después los archivos, cada uno en una pieza) y la comparación con `memcard.h` están en el [capítulo 13](13-data-tilemaps-and-saves.es.md#dos-formas-de-usar-la-tarjeta). El estado se devuelve como `V32CARD_NONE`, `READY`, `BLANK` o `FOREIGN`; una tarjeta que falta o es ajena nunca se escribe (`errno` es `ENODEV` o `EACCES`).

[`journal.c`](examples/ch15-libc/journal.c) añade una línea a un archivo `journal` en cada ejecución, lleva un contador en `runs` y **rota** el diario a `journal.old` después de cinco líneas. Ejecutado seis veces con el mismo archivo de tarjeta (`-M`), la sexta ejecución imprimió:

```text
this is run 6; 261668 words are still free on the card

journal:
  run 6
journal.old:
  run 1
  run 2
  run 3
  run 4
  run 5
```

y, ejecutado sin ninguna tarjeta, `No memory card: the journal cannot be kept.` Un archivo abierto vive en RAM y va a la tarjeta cuando se cierra, se vacía o se rebobina, así que cierra lo que hayas escrito. Los tamaños están en palabras (un carácter ocupa una palabra en la tarjeta). Los archivos no tienen versiones, sumas de comprobación ni migración: eso sigue siendo trabajo tuyo, como explica el [capítulo 13](13-data-tilemaps-and-saves.es.md#diseñar-un-formato-de-guardado).

## Qué cuesta

Los programas de [`examples/ch15-libc/cost/`](examples/ch15-libc/cost/) hacen la misma cosa pequeña de formas distintas. Las cifras son el tamaño del `.vbin` que escribió v32as (4 bytes por palabra) y la palabra de RAM más alta que alcanzan las globales (`--print-kept`):

| Programa | ROM (palabras) | RAM (palabras) |
|---|---|---|
| cabeceras estándar: `print_at`, sin biblioteca (`stock.c`) | 174 | 0 |
| `memcard.h` estándar, una palabra escrita (`memcard_raw.c`) | 140 | 21 |
| asignador por arenas, desnudo (`arena.c`) | 292 | 1.025 (su pool de 1.024 palabras) |
| hospedado: `malloc` y `free`, nada más (`malloc.c`) | 1.596 | 46 |
| hospedado: un archivo en la tarjeta (`card.c`) | 5.896 | 2.112 |
| hospedado: terminal y `puts` (`puts.c`) | 6.492 | 6.479 |
| hospedado: curses, una cadena (`curses.c`) | 4.259 | 3.928 |
| hospedado: terminal y `printf( "%d" )` (`printf_int.c`) | 10.889 | 6.479 |
| hospedado: terminal y `printf( "%.2f" )` (`printf_float.c`) | 10.891 | 6.479 |

(`sizes.py` regenera una estimación a partir del ensamblador; la columna de ROM de aquí sale de v32as.) Las lecciones: la eliminación de código muerto funciona, así que `malloc` solo son 1.600 palabras y los archivos de la tarjeta 5.900; la **terminal** es la partida grande, con unas 6.500 palabras de RAM para sus búferes de pantalla y la pantalla guardada del teclado en pantalla; y `printf` son unas 4.400 palabras más que `puts`, sobre todo por la conversión exacta de floats y el motor de formato, **imprimas un float o no**. Una utilidad hospedada típica ocupa de 10.000 a 12.000 palabras de ROM, unos 40 a 50 KB de un cartucho que puede contener 128 millones de palabras: el coste no es cuestión de caber, sino de ciclos y RAM, que es lo que muestra la tabla de ciclos de arriba.

## Errores comunes

| Error | Qué pasa | Solución |
|---|---|---|
| `printf` sin `v32_stdio_terminal()` | ninguna salida en absoluto | conecta antes la terminal (o un gancho) |
| Olvidar `--hosted` al enlazar objetos de `-c` | referencias sin definir a `printf` y compañía | pásalo en los dos pasos |
| Usar `itoa` o `ftoa` en un programa hospedado | `implicit declaration of 'itoa'` y un error de enlace: el `<stdlib.h>` de la biblioteca no tiene ninguna de las dos | `snprintf` |
| Mezclar el `malloc` estándar (`misc.h`) y el de la biblioteca | dos asignadores sobre las mismas palabras | uno de los dos |
| Suposiciones sobre `NULL`: código escrito para `NULL == -1` | una compilación hospedada tiene `NULL == 0` | escribe `if( p )` o compara con `NULL` |
| `qsort` con el `sizeof` de un elemento en bytes | paso incorrecto | el tamaño va en palabras: 1 para un escalar o un puntero |
| `strtok` sobre un literal de cadena | una escritura en ROM: un error de CPU | cópialo a la RAM |
| No cerrar un archivo de la tarjeta | no se escribe nada | `fclose` (o `fflush`) |
| Una pantalla de `printf` por fotograma en un juego | una gran parte del fotograma se va en texto | `print_at`, o `snprintf` una vez |
| Esperar la terminal en la biblioteca de v32nix | las variantes de v32nix no tienen terminal | la variante por defecto en la consola desnuda |

## Compílalo y ejecútalo

```sh
$ cd examples/ch15-libc
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=40 --console bin/hello.v32 </dev/null          # imprime la pantalla de texto
$ v32sim -r --fast --max-frames=30 --console -M card.memc --input='START@5-6' bin/journal.v32 </dev/null
$ v32sim -r --fast --max-frames=200 --input='RIGHT@30-34,A@90-91' --screenshot-at=140 --screenshot-file=obj/b-%d.png bin/bounce.v32 </dev/null
```

`journal.c` necesita un archivo de tarjeta: `python3 ../ch13-data/cardtool.py new card.memc` crea uno vacío. `Make.sh` se reescribe para cada programa, así que compílalos de uno en uno. Limpia con `rm -rf bin obj Make.sh Make.bat`.

---

← [14. Proyectos de varios archivos y bibliotecas](14-multi-file-projects.es.md) · [Índice](README.es.md) · [16. Sustituir el compilador estándar](16-replacing-the-stock-compiler.es.md) →

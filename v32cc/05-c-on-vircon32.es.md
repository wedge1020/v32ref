[English](05-c-on-vircon32.md) | **Español** | [Français](05-c-on-vircon32.fr.md)

# 5. C en Vircon32

Los cuatro primeros capítulos pusieron en marcha un programa y lo compilaron como es debido. Este trata del **lenguaje** en el que lo escribes: el C que acepta v32cc, qué le hace una **máquina de palabras de 32 bits**, en qué se diferencia del C que conoces de otras plataformas y en qué va más allá del dialecto del `compile` original al que v32cc sustituye. No es un curso de C: da por hecho que sabes leer C y dedica sus páginas a los puntos donde la máquina hace que C se comporte de otra manera, a lo que un juego usa todo el rato (structs, arrays de structs, tablas, `enum` y `switch`) y a las cabeceras propias de la consola, que son tu API.

Necesitas una cadena de herramientas que funcione ([capítulo 2](02-installing.es.md)) y los pasos de compilación del [capítulo 3](03-hello-world.es.md) y del [capítulo 4](04-the-build-pipeline.es.md). Los programas están en [`examples/ch05-language/`](examples/ch05-language/README.es.md). La mayoría imprimen sus resultados como líneas de texto a través de una pequeña cabecera, `show.h`, de modo que **una captura de pantalla es toda la salida**, y cada número de este capítulo es salida real de una ejecución del cartucho.

## Contenido

- [Cómo leer los ejemplos](#cómo-leer-los-ejemplos)
- [La máquina de palabras](#la-máquina-de-palabras)
- [char y los tipos estrechos](#char-y-los-tipos-estrechos)
- [Enteros](#enteros)
- [Floats y math.h](#floats-y-mathh)
  - [Qué hace el hardware y cuánto cuesta](#qué-hace-el-hardware-y-cuánto-cuesta)
  - [Las funciones de math.h](#las-funciones-de-mathh)
- [Cuando la CPU te detiene](#cuando-la-cpu-te-detiene)
- [NULL y los punteros](#null-y-los-punteros)
- [Structs y arrays](#structs-y-arrays)
- [const, la ROM y dónde viven los datos](#const-la-rom-y-dónde-viven-los-datos)
- [Enums, switch, ?:, static e inline](#enums-switch--static-e-inline)
- [El dialecto original y C](#el-dialecto-original-y-c)
  - [Qué acepta v32cc más allá del compilador original](#qué-acepta-v32cc-más-allá-del-compilador-original)
  - [Qué conserva v32cc del compilador original](#qué-conserva-v32cc-del-compilador-original)
  - [En qué se diferencian los dos](#en-qué-se-diferencian-los-dos)
- [Advertencias](#advertencias)
- [Las cabeceras originales como API de la consola](#las-cabeceras-originales-como-api-de-la-consola)
- [Resumen](#resumen)

## Cómo leer los ejemplos

Todos los ejemplos se compilan igual (consulta el [capítulo 4](04-the-build-pipeline.es.md)):

```sh
$ cd examples/ch05-language
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/sizes.v32            # o cualquier emulador de Vircon32
```

`./Make.sh` es el script que escribió `--rom-xml` (vuelve a ejecutar el compilador, ensambla y empaqueta `bin/sizes.v32`). Si le pasas opciones al compilador como `-Wall`, el script generado las recuerda. Los programas empiezan con `#title "..."` ([capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho)) e incluyen las cabeceras originales que usan. La mayoría incluyen también `show.h`, treinta líneas de "consola de texto" que puedes leer enteras:

```c
#define SHOW_LINES 20
#define SHOW_WIDTH 64

char show_buffer[ SHOW_LINES * SHOW_WIDTH ];
int  show_count = 0;

// la siguiente línea libre, vaciada
char* show_slot( void )
{
    char* line = &show_buffer[ show_count * SHOW_WIDTH ];
    line[ 0 ] = 0;
    show_count++;
    return line;
}

// "etiqueta" seguida de un número decimal
void show_int( char* label, int value )
{
    char* line = show_slot();
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
}
```

`show_int( "label = ", value )` añade una línea; `show_hex`, `show_float`, `show_word` y `show_line` hacen lo mismo para otros tipos de valor, y `show_forever()` dibuja todas las líneas en cada fotograma. Dos cosas de ese listado son el tema de este capítulo: el texto es un array de `char`, y `strcpy`/`strcat`/`itoa` son las funciones originales de `string.h`, que reciben `int*`. Encajan porque un `char` y un `int` son ambos una palabra.

> [!NOTE]
> Las capturas son de 640 x 360, la pantalla entera de la consola. El logotipo de la BIOS dura los primeros 250 fotogramas, así que los programas se capturan un poco después.

## La máquina de palabras

La CPU de Vircon32 no tiene bytes. La memoria es una secuencia de **palabras de 32 bits**, una dirección nombra una palabra, y cada registro, cada celda de memoria y cada valor que maneja la CPU es una palabra. El compilador de C no tiene forma de crear un tipo más pequeño, así que no lo intenta: **todo tipo escalar ocupa exactamente una palabra**.

[`sizes.c`](examples/ch05-language/sizes.c) pregunta a `sizeof` por cada tipo e imprime la respuesta:

```c
show_int( "sizeof( char )      = ", sizeof( char ) );
show_int( "sizeof( short )     = ", sizeof( short ) );
show_int( "sizeof( int )       = ", sizeof( int ) );
show_int( "sizeof( long )      = ", sizeof( long ) );
show_int( "sizeof( float )     = ", sizeof( float ) );
show_int( "sizeof( double )    = ", sizeof( double ) );
show_int( "sizeof( int* )      = ", sizeof( int* ) );
show_int( "sizeof( Particle )  = ", sizeof( struct Particle ) );
show_int( "sizeof( numbers )   = ", sizeof( numbers ) );
show_int( "sizeof( \"Vircon32\" ) = ", sizeof( "Vircon32" ) );
show_int( "strlen( name )      = ", strlen( name ) );
```

![La pantalla de sizes.c: todo tipo escalar tiene tamaño 1, un struct de cuatro miembros tiene tamaño 4, un array de diez ints tiene tamaño 10, la cadena "Vircon32" tiene tamaño 9 y strlen 8](images/ch05-sizes.png)

| Tipo | Tamaño en palabras | Notas |
|---|---|---|
| `char`, `signed char`, `unsigned char` | 1 | `char` nunca da la vuelta; los otros dos sí ([siguiente sección](#char-y-los-tipos-estrechos)) |
| `short`, `unsigned short` | 1 | da la vuelta a los 16 bits |
| `int`, `unsigned`, `long`, `long long` | 1 | todos de 32 bits; `long long` da una advertencia |
| `float`, `double`, `long double` | 1 | todos el mismo float de 32 bits |
| cualquier puntero | 1 | la dirección de una palabra |
| un struct | la suma de sus miembros | sin relleno: nada necesita alinearse |
| un array | el número de elementos por el tamaño del elemento | |

`sizeof` cuenta **palabras**, no bytes, y `CHAR_BIT` vale 32. De ahí salen tres consecuencias, y de ellas vienen la mayoría de las sorpresas.

**Las direcciones cuentan palabras.** `&numbers[9] - &numbers[0]` es 9, y también lo es la diferencia de las dos direcciones convertidas a enteros:

```c
int* first = &numbers[ 0 ];
int* last  = &numbers[ 9 ];
show_int( "last - first        = ", last - first );             // 9
show_int( "(int)last - (int)first = ", (int)last - (int)first );   // 9: no 9 veces nada
```

No existe "la dirección del segundo byte de este int". La aritmética de punteros, `sizeof` y la indexación coinciden porque la unidad es la misma en todas partes. El código portado desde una máquina direccionada por bytes que hace `ptr + sizeof(int)` o `malloc( n * sizeof(int) )` sigue funcionando, ya que `sizeof(int)` es 1, pero el código que pone un 4 a fuego como tamaño de un int no.

**Una cadena es un array de palabras, una por carácter.** `"Vircon32"` son ocho caracteres y un terminador, así que `sizeof` dice 9, y ocupa 9 palabras de la ROM del cartucho (la directiva `string` del ensamblador escribe una palabra por carácter). Por eso las cabeceras originales reciben `int*` para el texto: `print_at( int x, int y, int* text )`. Un `char*` es lo mismo, y v32cc convierte entre los dos sin advertencia:

```c
char name[] = "Vircon32";      // 9 palabras, en RAM, rellenadas al arrancar
print_at( 10, 10, name );      // char* pasado donde se declara int*
```

Como un `char` es una palabra entera, puede contener cualquier valor, no solo de 0 a 255: `print_at` dibuja el glifo de la fuente de la BIOS cuyo número es la palabra que lee, sea cual sea esa palabra.

**`memcpy` y `memset` cuentan palabras.** Son funciones de `misc.h` (no de la biblioteca de C), cada una una instrucción del grupo de cadenas de la CPU:

```c
void memset( void* destination, int value, int size )
{
    asm
    {
        "mov CR, {size}"
        "mov DR, {destination}"
        "mov SR, {value}"
        "sets"
    }
}
```

`memset( numbers, 7, 10 )` rellena diez palabras, `memcpy( copy, numbers, 10 )` copia diez y `memcmp` compara diez. La instrucción va a un ciclo por palabra ([`MOVS`, `SETS` y `CMPS`](../asmref.es.md#operaciones-de-cadena)), así que copiar una tabla de 1.000 palabras cuesta unos 1.000 ciclos: es rápido, pero no gratis. Pasa `sizeof( thing )` (en palabras) y siempre tendrás la cuenta correcta.

> [!WARNING]
> Las instrucciones de cadena tratan una cuenta de 0 como una cuenta de 1: siempre mueven una palabra. `memcpy( dest, src, n )` con `n == 0` escribe `dest[ 0 ]`. Si `n` puede ser cero, protege la llamada (`if( n > 0 )`), o sobrescribirás una palabra que no querías tocar.

## char y los tipos estrechos

Un `char` a secas es una **palabra entera que no da la vuelta**. `signed char`, `unsigned char`, `short` y `unsigned short` sí dan la vuelta, a los 8 o 16 bits, pero siguen ocupando una palabra entera cada uno. [`chars.c`](examples/ch05-language/chars.c) muestra las dos mitades:

```c
char          plain   = 250;
signed char   schar   = 127;
unsigned char uchar   = 250;
short         sshort  = 32767;
unsigned short ushort = 65535;

plain  += 100;     // 350: no da la vuelta
schar  += 1;       // -128
uchar  += 10;      // 4
sshort += 1;       // -32768
ushort += 1;       // 0
```

![La pantalla de chars.c: char 350, signed char -128, uchar 4, short -32768, ushort 0, short s = 70000 da 4464, sizeof de "ABC" es 4, un char que contiene 0x12345 lo conserva entero](images/ch05-chars.png)

El desbordamiento circular es real: el compilador estrecha el valor cada vez que se guarda en uno de esos tipos (`short too_big = 70000` da 4464, que es 70000 módulo 65536). El `char` a secas es la excepción a propósito, y el motivo es el compilador original: lee `char`, `short` y `long` como `int`, así que los programas originales guardan palabras enteras en arrays de `char` continuamente (texto con caracteres por encima de 255, valores empaquetados, etc.). v32cc mantiene eso y da a los tipos explícitamente estrechos su significado de C. Las reglas prácticas:

- Usa **`char`** para texto y para valores pequeños que no necesitas que den la vuelta. Usa **`int`** para todo lo demás. No hay espacio que ahorrar eligiendo un tipo más pequeño: un array de `short` ocupa la misma RAM que un array de `int`.
- Elige **`unsigned char`** o **`unsigned short`** solo cuando *quieras* el comportamiento de módulo (un contador que debe dar la vuelta en 256, un hash), y cuenta con una instrucción extra para estrechar el valor.
- `int8_t`, `uint8_t`, `int16_t` y `uint16_t` son los tipos estrechos con otros nombres y dan la vuelta de la misma forma. `int32_t`, `uint32_t` y los demás son la palabra normal.

> [!IMPORTANT]
> `limits.h` describe esta división. `CHAR_BIT` vale 32, ya que todo tipo ocupa una palabra, y `CHAR_MIN`/`CHAR_MAX` son el rango de `int`, ya que el `char` a secas nunca da la vuelta. Los tipos estrechos tienen los límites en los que realmente dan la vuelta: `SCHAR_MIN`/`SCHAR_MAX` son -128/127, `UCHAR_MAX` 255, `SHRT_MIN`/`SHRT_MAX` -32768/32767 y `USHRT_MAX` 65535, igual que `INT8_MAX`, `UINT8_MAX` y el resto en `stdint.h`. Así, `x & UCHAR_MAX` enmascara a 8 bits e `int table[UCHAR_MAX + 1]` tiene 256 entradas, como esperan los programadores de C. El precio es apartarse de ISO C, que en una máquina de bytes ata `UCHAR_MAX` a `2^CHAR_BIT - 1` ([CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md)).

El `math.h` original define `INT_MIN` e `INT_MAX` por su cuenta, con los mismos valores; incluir también `limits.h` no hace daño.

## Enteros

Un `int` es de 32 bits, en complemento a dos, y da la vuelta al desbordarse, como cabría esperar: `INT_MAX + 1` es `-2147483648`. `long` y `long long` son la misma palabra, y `unsigned` es la misma palabra leída de otra manera. [`ints.c`](examples/ch05-language/ints.c) imprime un recorrido:

![La pantalla de ints.c: INT_MAX + 1 es -2147483648; 0u - 1 es 0xFFFFFFFF; u > 1 es 1; -1 > 1 es 0; 4000000000u / 2 y >> 1 son ambos 2000000000; sizeof long long es 1; -7 / 2 es -3; -7 % 2 es -1; -8 >> 1 es -4; 1 << 31 es -2147483648; 010 es 8; '\0' es 0](images/ch05-ints.png)

**`unsigned`.** Las comparaciones, la división, el resto, los desplazamientos a la derecha y las conversiones a float de un valor `unsigned` son operaciones sin signo: `0u - 1` es `0xFFFFFFFF`, `u > 1` es verdadero para él, y `4000000000u / 2` es 2000000000, donde la aritmética con signo daría un número negativo. El compilador original no tiene `unsigned` en absoluto; consulta [la sección sobre el dialecto](#el-dialecto-original-y-c). La pega está al imprimir: `itoa( value, text, 10 )` de `string.h` trata el valor como **con signo** en base 10, así que imprime un número sin signo mayor que 2147483647 en base 16, como hace el ejemplo.

**`long long` es de 32 bits.** C99 pide al menos 64, y esta máquina no tiene registros de 64 bits, así que `long long` es la misma palabra que `int`. v32cc lo dice cada vez que usas el tipo:

```text
ints.c:24:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
```

Es una advertencia, no un error, así que el código que menciona `long long` y nunca necesita el rango extra sigue compilando. La advertencia es lo importante: un programa que de verdad cuente por encima de dos mil millones necesita dos palabras y su propia aritmética. `int64_t`, `uint64_t` e `intmax_t` de `<stdint.h>` son typedefs silenciosos de 32 bits. Para convertir la advertencia en un error en todo un proyecto: `--warn-error=long-long` ([advertencias](#advertencias)).

**La división y el resto truncan hacia cero**, como en C99: `-7 / 2` es `-3` y `-7 % 2` es `-1`. Una división entera por cero no es un comportamiento indefinido que puedas ignorar; detiene el programa ([siguiente sección](#cuando-la-cpu-te-detiene)).

**El desplazamiento a la derecha.** `-8 >> 1` es `-4` en v32cc: `>>` sobre un `int` con signo es un desplazamiento **aritmético**, se copia el bit de signo, que es lo que hacen los compiladores de C. El compilador original hace un desplazamiento **lógico** también para `int`, y da 2147483644. El mismo programa compilado de las dos formas, con `v32cc` y con `v32cc --stock-mode`, muestra la lista completa de diferencias que importan para los enteros:

| Expresión | v32cc (C) | `--stock-mode` (como el compilador original) |
|---|---|---|
| `-8 >> 1` | `-4` | `2147483644` |
| `(unsigned)-8 >> 1` | `0x7FFFFFFC` | `0x7FFFFFFC` |
| `010` | `8` (octal) | `10` (decimal, con una advertencia) |
| `'\0'` | `0` | `48`, el carácter `'0'` (advertencia `stock-escape`) |
| `1 << 31`, `0x80000000` | `-2147483648` | `-2147483648` |

Si escribes programas solo para v32cc, la columna de C es lo que obtienes y puedes olvidarte de la columna de la derecha. Si un programa hecho para el `compile` original depende de su `>>` lógico (algo de código de hash y de manipulación de bits lo hace), compílalo con `--stock-mode` o escribe `(unsigned)x >> n`, que significa lo mismo en ambos. El [capítulo 16](16-replacing-the-stock-compiler.es.md) trata la portabilidad.

> [!TIP]
> Dividir por una constante que no es potencia de dos es un `IDIV` de verdad, una instrucción como cualquier otra aquí ([la tabla de costes más abajo](#floats-y-mathh)), así que no necesitas desplazamientos por velocidad como en las CPU pequeñas. Usa `/ 2` y `% 10`, y reserva `>>` para campos de bits y datos empaquetados.

## Floats y math.h

`float`, `double` y `long double` son **el mismo float IEEE de 32 bits**. Hay un único tipo de coma flotante, así que un `double` no tiene más precisión que un `float` y no se gana nada con él: `16777216.0 + 1.0` es `16777216` en ambos, porque un float de 32 bits tiene 24 bits de mantisa. `DBL_DIG` vale 6. Usa `float` y escribe las constantes como `1.5`.

[`floats.c`](examples/ch05-language/floats.c) muestra las conversiones y las funciones de `math.h`:

![La pantalla de floats.c: sizeof(float) = sizeof(double) = 1; (int)3.99 es 3; (int)-3.99 es -3; 7 / 2 es 3; 7 / 2.0 es 3.5; sqrt(2.0) es 1.41421; sin(pi/2) es 1; pow(2,10) es 1024; floor(-2.5) es -3; ceil(-2.5) es -2; fmod(7.5,2) es 1.5; diez veces 0.1 no es igual a 1.0](images/ch05-floats.png)

- **Las conversiones son las de C.** De `float` a `int` se trunca hacia cero (`(int)-3.99` es `-3`; usa antes `round()` para redondear). Un `int` mezclado con un `float` se convierte primero a `float`. `7 / 2` es división entera aunque se guarde en un float (3), y `7 / 2.0` es `3.5`. Por encima de 2^24 un `int` ya no cabe exactamente en un `float`.
- **La trampa de la comparación es la de siempre**: diez sumas de 0.1 no dan exactamente 1.0. Compara con una tolerancia (`fabs( a - b ) < 0.001`) o guarda el estado del juego en enteros (píxeles, fotogramas) y convierte para dibujar.
- **`floor`, `ceil` y `round` devuelven un `float`**, no un `int`. Convierte el resultado: `(int)floor( x )`.
- **Los ángulos están en radianes** (`pi` es una macro de `math.h`: 3.1415926), y el eje y de la pantalla apunta hacia abajo, lo que importa cuando conviertes un ángulo en una dirección: `y = sin( angle )` va *hacia abajo* en la pantalla.

### Qué hace el hardware y cuánto cuesta

La CPU tiene instrucciones de coma flotante: `FADD`, `FSUB`, `FMUL`, `FDIV`, las conversiones `CIF` (de int a float) y `CFI` (de float a int), e incluso `SIN`, `ACOS`, `ATAN2`, `LOG` y `POW`. El `math.h` original envuelve cada una en una función cuyo cuerpo son unas pocas líneas de ensamblador. Cada instrucción tarda **un ciclo**, haga lo que haga ([cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)): `FDIV` cuesta lo mismo que `IADD`.

Eso hace que el coste del código C sea fácil de leer: es el número de instrucciones que escribe v32cc. [`cost.c`](examples/ch05-language/cost.c) cronometra operaciones con el contador de ciclos (`get_cycle_counter()`, [capítulo 6](06-game-loop-and-timing.es.md)) a lo largo de 100 repeticiones, descontando el bucle vacío:

![La pantalla de cost.c: el bucle vacío son 8 ciclos por iteración; la suma, la multiplicación y la división de int y de float son todas 4; las conversiones son 3; sqrt 14, sin 11, atan2 16, abs 11](images/ch05-cost.png)

| Sentencia | Ciclos | Por qué |
|---|---|---|
| `r = a + b`, `a * b`, `a / b` | 4 | carga, carga, una operación, almacenamiento |
| `s = f + g`, `f * g`, `f / g` | 4 | lo mismo, con la instrucción de coma flotante |
| `s = (float)a`, `r = (int)f` | 3 | carga, `CIF` o `CFI`, almacenamiento |
| `s = f + a` (mixta) | 5 | la conversión añade una instrucción |
| `s = sqrt( f )` | 14 | una llamada: argumento en la pila, `POW`, retorno |
| `s = sin( f )` | 11 | una llamada y un `SIN` |
| `s = atan2( f, g )` | 16 | una llamada y `ATAN2` |
| `r = abs( a )` | 11 | `abs` también es una función, no una macro |

Dos lecciones. Primera: una expresión mixta no es cara, pero cada conversión es una instrucción que puedes evitar manteniendo un cálculo en un solo tipo. Segunda: **el coste real es el tráfico de memoria y las llamadas**: v32cc no optimiza, así que cada variable local vive en memoria y cada sentencia carga y almacena. Las funciones de `math.h` pagan una llamada cada una (siete ciclos extra o más), así que saca `sin( angle )` fuera de un bucle cuando el ángulo no cambia. Recortar las cargas y los almacenamientos es lo que hace `v32opt` ([capítulo 18](18-advanced-features.es.md)).

### Las funciones de math.h

| Función | Nota |
|---|---|
| `min( a, b )`, `max( a, b )`, `abs( a )` | sobre `int` |
| `fmin`, `fmax`, `fabs`, `fmod( x, y )` | sobre `float` |
| `floor`, `ceil`, `round` | devuelven `float` |
| `sin`, `cos`, `tan`, `asin`, `acos`, `atan2( y, x )` | radianes; `cos` es `sin( x + pi/2 )` |
| `sqrt`, `pow( x, y )`, `exp`, `log` | `sqrt( x )` es `pow( x, 0.5 )`; `log` es el logaritmo natural |

Cada una de las funciones por hardware tiene un dominio, y **salirse de él es un error de la CPU, no un NaN**: `sqrt` de un número negativo, `pow` de una base negativa con un exponente fraccionario, `log` de cero o menos, `acos` y `asin` fuera de -1 a 1, `atan2( 0, 0 )` y `tan` donde el coseno es cero. Nada en el sistema produce un infinito ni un NaN ([códigos de error de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu)).

## Cuando la CPU te detiene

Un error que la CPU puede detectar no es un comportamiento indefinido, y no es algo que tu programa pueda capturar. La CPU guarda un código y salta al **manejador de errores de la BIOS**, que dibuja el error en pantalla y se detiene. Dos de ellos te los encontrarás al escribir C: la **división por cero** (entera y de coma flotante por igual) y un **acceso a memoria no válido**, que es lo que hace desreferenciar `NULL`. [`traps.c`](examples/ch05-language/traps.c) provoca cualquiera de los dos a demanda (el botón A divide por cero, el botón B lee a través de `NULL`):

```c
int divisor = 0;           // un cero en tiempo de ejecución (el compilador no lo ve)
int* nothing = NULL;

if( gamepad_button_a() > 0 )
{
    int boom = 100 / divisor;
    show_int( "not reached: ", boom );
}

if( gamepad_button_b() > 0 )
{
    int boom = *nothing;
    show_int( "not reached: ", boom );
}
```

| Botón A | Botón B |
|---|---|
| ![La pantalla de error de la BIOS: ERROR: DIVISION BY ZERO, con el puntero de instrucción 0x20000310](images/ch05-trap-divzero.png) | ![La pantalla de error de la BIOS: ERROR: INVALID MEMORY READ, con el puntero de instrucción 0x20000324](images/ch05-trap-null.png) |

La pantalla muestra el **puntero de instrucción** de la instrucción que falla (una dirección del cartucho, `0x2...`), la instrucción y su inmediato. Con `-g` y v32sim ([capítulo 17](17-debugging.es.md)) la dirección te lleva a la línea de C. La lista completa de códigos, y los registros que recibe el manejador, está en la [referencia de ensamblador](../asmref.es.md#códigos-de-error-de-la-cpu). Protege los divisores (`if( count > 0 )`) en vez de confiar en la suerte.

## NULL y los punteros

En Vircon32 `NULL` vale **-1**, no 0. Es la elección del compilador original y v32cc la mantiene, junto con la regla que la acompaña: **un puntero es verdadero cuando no es `NULL`**.

¿Por qué -1? Porque **la dirección 0 es RAM perfectamente válida**. La RAM es la primera página del espacio de direcciones, y su primera palabra tiene la dirección 0 ([mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)). En una máquina donde 0 es una dirección real y utilizable, un puntero nulo tiene que ser una dirección que nunca sea válida. La página de una dirección la eligen los bits 28 y 29, así que `0xFFFFFFFF` cae en la página 3, la tarjeta de memoria, en un desplazamiento (`0x0FFFFFFF`) muy por encima de sus 256 k palabras. Leerla o escribirla es un **acceso a memoria no válido**, así que una desreferencia perdida de `NULL` detiene el programa al instante, como muestra la captura de arriba, en vez de corromper una variable en silencio.

```mermaid
flowchart LR
    subgraph space ["Dirección de 32 bits: los bits 28-29 eligen la página"]
        direction TB
        p0["página 0: RAM, 0x00000000 - 0x003FFFFF<br/>(4M palabras, la dirección 0 es utilizable)"]
        p1["página 1: BIOS, 0x10000000 -"]
        p2["página 2: ROM del cartucho, 0x20000000 -"]
        p3["página 3: tarjeta de memoria, 0x30000000 - 0x3003FFFF"]
    end
    null["NULL = -1 = 0xFFFFFFFF<br/>página 3, desplazamiento 0x0FFFFFFF:<br/>más allá del final de la tarjeta"] -.-> p3
```

[`nulls.c`](examples/ch05-language/nulls.c) prueba los casos que importan. La primera salida es la predeterminada de v32cc; la segunda se compila con `--null 0`:

![La pantalla de nulls.c: (int)NULL es -1, un puntero asignado desde la constante 0 es -1, un puntero asignado desde una variable que vale 0 es 0, un puntero global nunca asignado es 0; un puntero desde la constante es falso, from_null == NULL es 1, from_variable y never_set son verdaderos; la palabra 0 de la RAM es 0](images/ch05-nulls.png)

| | predeterminado | `--null 0` |
|---|---|---|
| `(int)NULL` | -1 | 0 |
| `int* p = 0;` (la constante 0) | -1: **es** `NULL` | 0 |
| `int* p = (int*)zero;` (una variable que contiene 0) | 0: la dirección 0, **no** `NULL` | 0 |
| un `int* p;` global nunca asignado | 0: **no** es `NULL`, así que `if( p )` es **verdadero** | 0, que es `NULL`: falso |
| `if( p )` para `p = NULL` | falso | falso |

Las trampas de esa tabla:

- **Un 0 constante convertido a puntero es `NULL`; un 0 en tiempo de ejecución no lo es.** El compilador reconoce la *constante* y la sustituye por -1. Un puntero cuyo valor llega como el entero 0 es la dirección 0.
- **La memoria a cero no es nula.** La RAM se borra al arrancar, así que un puntero global o estático empieza valiendo 0, y 0 es una dirección válida, así que `if( p )` es **verdadero** para él. Inicializa cada puntero que vayas a comprobar: `int* p = NULL;`. Una estructura reservada con calloc que contiene punteros tiene el mismo problema.
- **`memset( ..., 0, ... )` no produce punteros `NULL`.**

`--null 0` cambia la convención para código escrito con la otra, como los programas de v32c++ o V32DOS ([`--target-compat=v32cxx`](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) es la misma opción, con nombre pensado para ellos), y con ella un puntero es verdadero cuando es distinto de 0. Úsala solo para código escrito para ella, y da a todos los archivos de un programa el mismo valor: las propias cabeceras originales, entre ellas el `malloc` de `misc.h`, están escritas para -1.

**Qué cambia `--hosted`.** `--hosted` selecciona la biblioteca de C ([capítulo 15](15-the-c-library.es.md)). Además de enlazar `libc.v32a`, pone las cabeceras de la biblioteca **antes** que las originales en la ruta de inclusión, y define `NULL` como 0, ya que la biblioteca de C está escrita para ello. `-E` muestra el efecto de cada caso:

```sh
$ printf '#include <stddef.h>\nint x = (int)NULL;\n' > n.c
$ v32cc -E n.c | tail -1
int x = (int)((void *)(-1));
$ v32cc --hosted -E n.c | tail -1
int x = (int)((void *)(0));
```

Las cabeceras que existen en ambos sitios pasan a ser las de la biblioteca. `<string.h>` es el caso más claro: la de la biblioteca no tiene `itoa` ni `ftoa`, así que un programa que incluye `show.h` deja de compilar con `--hosted`:

```text
show.h:40:5: warning: implicit declaration of function 'itoa' [-Wimplicit-function]
show.h:40:5: error: undefined reference to 'itoa'
```

Es lo esperado: un programa *hosted* imprime con `printf` y no usa las funciones de cadena originales. Un programa para la consola desnuda no usa `--hosted` en absoluto.

## Structs y arrays

Los structs son simples secuencias de palabras, y **son valores**: se pueden asignar con `=`, pasar a una función por valor, devolver por valor y meter en arrays. El dialecto del propio compilador original permite parte de esto también (acepta valores struct, escritos solo con la etiqueta: `P f( P p )`). v32cc lo acepta todo, con la sintaxis del C estándar.

[`structs.c`](examples/ch05-language/structs.c) es una miniatura de cómo los usan los juegos: un vector de dos palabras, un enemigo hecho de vectores y **un array de enemigos como toda la población**:

```c
typedef struct
{
    int x, y;
} Vec2;

typedef struct
{
    Vec2 pos;
    Vec2 speed;
    int  hp;
    int  active;
} Enemy;

#define MAX_ENEMIES 8

// toda la población es un único array en RAM, a cero al arrancar (así que nada está activo)
Enemy enemies[ MAX_ENEMIES ];
```

Este patrón es la columna vertebral de los tres juegos de la serie: un array fijo de structs, una marca `active` en lugar de reservar memoria, y bucles sobre el array para actualizar y dibujar. No hay `malloc` que pueda fallar, ni memoria que liberar, ni fragmentación, y la RAM está a cero al arrancar, así que cada hueco empieza inactivo. Los tamaños se deducen de "una palabra por escalar": `sizeof( Vec2 )` es 2, `sizeof( Enemy )` es 6 y el array ocupa 48 palabras.

**Por valor.** Pasar un struct copia todas sus palabras en la pila, y devolver uno las copia de vuelta a través de un puntero oculto al búfer del llamador (la [convención de llamada](../asmref.es.md#convención-de-llamada)):

```c
Vec2 vec_add( Vec2 a, Vec2 b )
{
    Vec2 sum = { a.x + b.x, a.y + b.y };
    return sum;
}

enemies[ i ].pos = vec_add( enemies[ i ].pos, enemies[ i ].speed );
```

Eso es limpio para un struct pequeño como `Vec2`; para uno grande, pasa un puntero (`Enemy*`) y el coste es una palabra. La **asignación** también copia las palabras, y la copia es independiente:

```c
Enemy copy = enemies[ 0 ];
copy.hp = 99;                           // enemies[ 0 ].hp sigue valiendo 3
```

Los **inicializadores designados y los literales compuestos**, ambos de C99, son la forma legible de construir un struct o una tabla. Un inicializador designado nombra los miembros, y los miembros que omites quedan a cero. Un literal compuesto, `(Vec2){ 1, 2 }`, es un struct temporal sin nombre escrito donde se usa:

```c
Enemy e = { .pos = pos, .speed = speed, .hp = hp, .active = 1 };

int a = spawn( spawn_points[ 0 ], (Vec2){ 1, 2 }, 3 );

const Vec2 spawn_points[ 4 ] =
{
    [ 0 ] = { 10, 20 },
    [ 3 ] = { .y = 99, .x = 630 },
};
```

![La pantalla de structs.c: sizeof Vec2 es 2, Enemy 6, el array 48; dos enemigos creados en los huecos 0 y 1; tras diez pasos el enemigo 0 está en x 20, y 40 y el enemigo 1 en x 610; el hp de una copia es independiente; spawn_points[1].x es 0 y spawn_points[3].x es 630](images/ch05-structs.png)

**Comparar.** Con su propio nombre, v32cc sigue a C: `==` sobre dos structs es un error (`invalid operands to comparison`). Compara los miembros, o compara las palabras: `memcmp( &a, &b, sizeof( Enemy ) )`, que cuenta palabras, como antes. El compilador original permite `==` sobre structs, y también `--stock-mode` ([la sección sobre el dialecto](#en-qué-se-diferencian-los-dos)).

**La etiqueta del struct es un nombre de tipo.** Después de `struct P { int x; };`, se aceptan tanto `struct P a;` como `P a;`, como en las cabeceras originales (`time.h` declara `date_info`, y sus funciones reciben `date_info*`). Puedes escribir cualquiera de las dos; la serie usa nombres `typedef` en su propio código, que es la forma de C.

Los arrays funcionan como en C, con dos detalles. **Los parámetros array son punteros**: `sizeof` de uno dentro de la función es 1, así que pasa el número de elementos. Y **una tabla constante de varias palabras va en ROM** (siguiente sección), que es el motivo de que `spawn_points` sea `const`.

## const, la ROM y dónde viven los datos

El cartucho es ROM: el programa y sus datos viven en la **página del cartucho**, a partir de `0x20000000`, de solo lectura. La RAM es la **página de RAM**, que empieza en 0 y es de lectura/escritura; la pila empieza en su parte más alta y crece hacia abajo. La pregunta de dónde va cada tipo de dato es la pregunta de cuánto cuesta.

```mermaid
flowchart TB
    subgraph rom ["Página del cartucho 0x20000000 (solo lectura)"]
        code["programa: tus funciones, las funciones de cabecera que usas"]
        consts["tablas const y literales de cadena"]
    end
    subgraph ram ["Página de RAM 0x00000000 (lectura/escritura, 4M palabras)"]
        globals["globales, desde la dirección 1 hacia arriba (a cero, o fijadas por el código de arranque)"]
        free["libre: el montón de malloc (misc.h original: desde 1M palabras), si lo usas"]
        stack["pila, desde 0x003FFFFF hacia abajo"]
    end
    code --> globals
    rom -.->|"no se copia nada: los datos const se leen donde están"| ram
```

[`rom.c`](examples/ch05-language/rom.c) declara algo de cada tipo e imprime sus direcciones:

```c
const int primes[ 5 ]  = { 2, 3, 5, 7, 11 };    // ROM: solo lectura, no gasta RAM
int       scores[ 5 ]  = { 10, 20, 30 };        // RAM: inicializado, el resto a cero
int       lives        = 3;                     // RAM, inicializada
int       never_touched;                        // RAM, a cero
const char title[]     = "ROM string";          // ROM
```

![La pantalla de rom.c: los arrays const están en 0x200003AF y 0x200003B4, en la página del cartucho; las demás globales están en 0x502, 0x507 y 0x508, en RAM](images/ch05-rom.png)

- **Las globales `const` van a ROM en v32cc**: sus direcciones empiezan por `0x2`, y no gastan RAM ni tiempo de arranque. Ese es el lugar adecuado para mapas de tiles, datos de niveles, tablas de animación, texto: todo lo que no cambia. Escribir en ROM a través de un puntero con conversión es una escritura de memoria no válida y detiene el programa. En el compilador original (y en `--stock-mode`) una global `const` es una variable normal en RAM; el mismo programa compilado así muestra los arrays const en `0x501` y `0x50D`, en RAM.
- **Las globales están en RAM, y la RAM está a cero al arrancar**: la consola borra toda la RAM al encenderse y al reiniciarse ([cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)). La BIOS se ejecuta antes que tu programa y puede dejar valores ahí, así que el código de arranque de v32cc vuelve a poner a cero las palabras de las globales, un ciclo por palabra (requiere v32cc `20261218-dev` o posterior). Una global sin inicializador vale por tanto 0 (cuidado con los punteros, [arriba](#null-y-los-punteros)). La primera global vive en la dirección **1** en v32cc, lo que deja libre la dirección 0; la disposición original empieza en 0 (`--data-base 0`, que usa `--stock-mode`).
- **Una global inicializada que no es `const` cuesta código.** La RAM se borra, no se carga, así que un valor inicial distinto de cero hay que *almacenarlo*: v32cc escribe una función `__global_scope_initialization` que se ejecuta antes de `main` y contiene un `mov` y un almacenamiento por cada palabra distinta de cero:

  ```asm
  __global_scope_initialization:
    push BP
    mov BP, SP
    mov R0, 10
    mov [global_scores], R0
    mov R0, 20
    mov [%eval(global_scores+1)], R0
    mov R0, 30
    mov [%eval(global_scores+2)], R0
    mov R0, 3
    mov [global_lives], R0
    ...
  ```

  Las palabras a cero de `scores` se omiten. Cada palabra distinta de cero cuesta dos instrucciones, `mov R0, value` y un almacenamiento, que son cuatro palabras de código (detrás de cada instrucción va un inmediato) y dos ciclos al arrancar. Una tabla inicializada de 1.000 entradas cuesta unas 4.000 palabras de código, 2.000 ciclos antes de `main` y 1.000 palabras de RAM; como `const` cuesta 1.000 palabras de ROM y nada más. **Si nunca se escribe en una tabla, hazla `const`.**
- **Las locales estáticas** viven en RAM como las globales (reciben un nombre único, `calls_0_s0`, en el ensamblador generado) y conservan su valor entre llamadas: `static int calls = 0;` en `counter()` hace que la tercera llamada devuelva 3. Son la forma ordenada de tener un contador privado de una función.
- **Las locales** viven en la pila y **no** se ponen a cero: una local `int total;` contiene lo que hubiera en la pila, así que inicialízala (el `-Wall` de v32cc avisa al leer una sin inicializar, consulta [advertencias](#advertencias)). Un array local con un inicializador parcial, `int local[ 4 ] = { 1 };`, se rellena con ceros más allá del inicializador.
- **Los inicializadores en el ámbito de archivo deben ser constantes** en modo C. `int doubled = base * 2;` o `int x = f( 1 );` en el ámbito de archivo es un error (`not a compile-time constant`), porque C no tiene código que ejecutar ahí. El compilador original lo permitía y ejecutaba esos inicializadores al arrancar; `--stock-mode` también. En tu propio código, asigna en `main` (o en una función `init()`). Una macro que se expande a una expresión constante, como `ROW( 0 )` en `rom.c`, no da problemas: el array `table` se inicializa a partir de tres de ellas.
- **Los literales de cadena** viven en ROM, una palabra por carácter. Dos formas de guardar una cadena se diferencian en coste y en lo que puedes hacer con ella:

  | Declaración | Dónde | ¿Puedes escribir en ella? |
  |---|---|---|
  | `const char title[] = "ROM string";` | ROM | no |
  | `char name[] = "Vircon32";` | RAM, rellenada por el código de arranque | sí |
  | `char* p = "text";` | `p` en RAM, los caracteres en ROM | no (una escritura provoca un error de la CPU) |

  Usa un array de `char` en RAM cuando construyas una cadena poco a poco (una línea de puntuación), y `const` para texto fijo.

> [!NOTE]
> v32cc enlaza el programa entero y **elimina lo que nada usa**: funciones, datos en ROM y globales sin referencias. Una cabecera con cuarenta funciones solo cuesta las que llamas. `--keep-data` conserva todas las globales, y `--print-kept` lista lo que ha sobrevivido ([capítulo 14](14-multi-file-projects.es.md)).

## Enums, switch, ?:, static e inline

Esto es C del día a día; lo específico de la máquina es en qué se compilan. [`flow.c`](examples/ch05-language/flow.c) los tiene todos:

```c
// un conjunto de constantes con nombre: cada una es una palabra, contando desde 0
enum Direction { DIR_UP, DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_COUNT };

// interna a este archivo: no es visible para otras unidades, y se elimina si nada la llama
static int clamp( int value, int low, int high )
{
    return value < low ? low : ( value > high ? high : value );
}

static inline int sign( int value )
{
    return ( value > 0 ) - ( value < 0 );
}
```

- **`enum`** te da constantes enteras con nombre, cada una de una palabra. Un tipo enum es un `int`, y las constantes son expresiones constantes normales: sirven como tamaños de array (`const int dy_table[ DIR_COUNT ]`), como etiquetas `case`, y en código sin `#if` que de otro modo sería un muro de `#define`. Una última entrada `..._COUNT` es el modismo para el número de valores.
- **`?:`** es el operador condicional, que el compilador original no tiene, y solo se ejecuta la rama elegida: `x > 5 ? x * 2 : x / 0` es seguro.
- **`static` en una función** la hace privada del archivo y permite que el enlazado la descarte si no se llama. `static` en una global hace lo mismo con la variable. En un programa de un solo archivo `static` no cuesta nada y documenta la intención; en un proyecto de varios archivos ([capítulo 14](14-multi-file-projects.es.md)) evita choques de nombres.
- **`inline`** se acepta. v32cc por sí mismo nunca expande en línea ni optimiza: `inline` y `__attribute__(( always_inline ))` solo registran una indicación para el optimizador aparte, v32opt ([capítulo 18](18-advanced-features.es.md)). Así que escribir `inline` es correcto, y gratis.

**`switch`** se compila de dos maneras, según los casos. Con pocos casos, o con casos muy separados, es una cadena de comparar y saltar (en eso se convierten los cuatro casos de `dx_of`). Con **cinco casos o más que están próximos entre sí** (el rango abarca como mucho tres veces el número de casos) v32cc escribe una **tabla de saltos** y la indexa, lo que lleva las mismas pocas instrucciones sea cual sea el número de casos:

```c
enum Item { ITEM_NONE, ITEM_COIN, ITEM_KEY, ITEM_GEM, ITEM_BOMB, ITEM_HEART };

int points_of( enum Item item )
{
    switch( item )
    {
        case ITEM_NONE:  return 0;
        case ITEM_COIN:  return 10;
        case ITEM_KEY:   return 50;
        case ITEM_GEM:   return 100;
        case ITEM_BOMB:  return -50;
        case ITEM_HEART: return 25;
        default:         return 0;
    }
}
```

```asm
__function_points_of:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0
  jt R1, .case_63            ; por debajo del primer caso: default
  mov R1, R0
  igt R1, 5
  jt R1, .case_63            ; por encima del último caso: default
  mov R1, .jtab_5
  iadd R1, R0
  mov R1, [R1]               ; carga la dirección del caso
  jmp R1                     ; y salta a ella
.jtab_5:
  pointer .case_57
  pointer .case_58
  ...
```

Diez instrucciones para despachar, dos comprobaciones de rango y el salto por tabla, y luego el código propio del caso. Esta es la forma de la máquina de estados de un juego ([capítulo 6](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida)). Cuando todos los casos hacen el mismo tipo de cosa, una **tabla const** es aún más sencilla que un switch: `dy_table[ DIR_DOWN ]` es una carga, ya que `dy_table` es `{ -1, 0, 1, 0 }`. Y v32cc también acepta la caída de un caso al siguiente y el rango de GNU `case 1 ... 3:`, como hace `describe()` en el ejemplo.

![La pantalla de flow.c: DIR_COUNT 4, DIR_LEFT 3, BLUE 0xFFFF0000, clamp 100, sign -1, dx_of -1, dy_table 1, points_of 100, describe(2) few, describe(5) some, describe(9) many, y el ternario 14](images/ch05-flow.png)

## El dialecto original y C

El compilador original, `compile`, lee un **dialecto**: un lenguaje pequeño, parecido a C, diseñado para la consola, y v32cc lo lee sin cambios. Después va mucho más allá. Las tres subsecciones siguientes cuentan qué hay más allá, qué se conserva de él y dónde el dialecto y C tiran en direcciones distintas; el [capítulo 16](16-replacing-the-stock-compiler.es.md) lleva la tercera parte hasta el final con una adaptación.

### Qué acepta v32cc más allá del compilador original

La tabla es una prueba: cada fila es una construcción, dada al `compile` original y a v32cc. El error original es su propio mensaje, recortado.

| Construcción | El compilador original | v32cc |
|---|---|---|
| `static` (funciones, globales, locales) | `identifier "static" has not been declared` | sí |
| `unsigned` | `identifier "unsigned" has not been declared` | sí, con aritmética sin signo |
| el operador condicional `a ? b : c` | `character '?' is not a valid identifier start` | sí |
| `inline`, `volatile` | rechazados | sí |
| `long long`, `1e3`, `1.5f`, `0b101` | rechazados (`bad floating point literal` para los tres últimos) | sí (`long long` da una advertencia) |
| el operador coma, `int a = ( 1, 2 );` | rechazado (`error: at this open parenthesis`) | sí |
| `int main( void )` devolviendo un valor | `function "main" cannot return any value` | sí |
| `#if` con una expresión | `unsupported preprocessor directive "if"` | sí, y `#pragma`, `#embed`, `__has_include` |
| inicializadores designados `{ .y = 2 }`, `[ 2 ] = 5` | `expected '{'`, `arrays need to be declared as 'type[n] name'` | sí |
| literales compuestos `(Vec2){ 1, 2 }` | `expected an argument type` | sí |
| declaradores de array estándar `int t[ 4 ]`, `int m[ 2 ][ 3 ]`, `int a[]` | `in this compiler, arrays need to be declared as 'type[n] name'` | sí |
| `struct P x;` y `union U u;` escritos con la palabra clave, structs anónimos, campos de bits | `expected '{'`, `expected ';'` | sí (no se respetan los anchos de los campos de bits: `-Wbitfield`) |
| declaradores de puntero a función `void ( *f )( void )`, `typedef void ( *F )( void )` | `expected a type` | sí, así que funciona una tabla de funciones |
| funciones variádicas `f( int n, ... )` | `expected an argument type` | sí |
| `_Static_assert`, `_Generic`, expresiones sentencia `({ ... })` | rechazados | sí |
| `restrict`, `typeof`, `nullptr`, `constexpr`, atributos `[[...]]` | rechazados | sí |

Lo que el compilador original ya tenía, y que v32cc lee, por supuesto: comentarios `//`, `typedef`, `enum`, `switch`, `goto`, `do`/`while`, una declaración en cualquier punto de un bloque, `for( int i = 0; ... )`, `bool` y `true`/`false`, un struct pasado, devuelto y asignado por valor (escrito solo con su etiqueta, `P f( P p )`), un array de structs `P[ 4 ] g;`, inicializadores como `P a = { 1, 2 };`, y punteros a punteros. La lista de lo que cubre C, edición por edición, con cada prueba, está en [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md): C89 está completo, a C99 le faltan los arrays de longitud variable y `_Complex`, y C11 y C23 están en gran parte.

### Qué conserva v32cc del compilador original

Todo esto es deliberado, y es la razón de que un programa escrito para las herramientas originales compile sin cambios:

- **Las cabeceras originales**, sin modificar, en la ruta de inclusión predeterminada ([el recorrido de más abajo](#las-cabeceras-originales-como-api-de-la-consola)).
- **La sintaxis de declarador original**, `int[ 40 ] table;`, donde el tamaño pertenece al tipo, junto con la forma de C. El ejemplo [`stockstyle.c`](examples/ch05-language/stockstyle.c) la usa:

  ```c
  int[ 5 ] table = { 5, 4, 3, 2, 1 };       // el declarador original: el tamaño va con el tipo

  void main()                               // y un void main, como exige el compilador original
  ```

  `sizeof( table )` es 5 de cualquier forma. El declarador es también el que usan las cabeceras originales (`int[ 12 ] month_days` en `time.h`), así que siguen compilando.
- **Los bloques `asm { "..." }`**, donde `{x}` nombra una variable (y `{&x}` la etiqueta de una global o de una función). El resultado de una función cuyo cuerpo es un bloque asm es lo que haya en `R0` al terminar, que es como cada función de las cabeceras devuelve su valor:

  ```c
  int add_in_asm( int a, int b )
  {
      asm
      {
          "mov R0, {a}"
          "mov R1, {b}"
          "iadd R0, R1"
      }
  }
  ```

  El [capítulo 18](18-advanced-features.es.md) trata el ensamblador en línea en profundidad, con la convención de llamada y las reglas sobre lo que puedes machacar.
- **`embedded`**: una declaración que incluye un archivo de datos en el cartucho en tiempo de enlazado. Corresponde a los datos y la tarjeta de memoria, en el [capítulo 13](13-data-tilemaps-and-saves.es.md).
- **La convención de llamada y el código de arranque** (`call main`, luego `hlt`), de modo que los objetos y el ensamblador escrito a mano se mezclan libremente con los de las herramientas originales ([referencia de ensamblador](../asmref.es.md#convención-de-llamada)).
- **`NULL` es -1 y un puntero es verdadero cuando no es `NULL`**, como se vio antes.
- **`void main()`** se acepta, igual que `int main( void )`.

### En qué se diferencian los dos

Donde el dialecto original y C no coinciden, v32cc con su propio nombre sigue a C, y `--stock-mode` (o ejecutar v32cc con el nombre `compile`) sigue al compilador original. La tabla completa de diferencias está en el [capítulo 16](16-replacing-the-stock-compiler.es.md); las que notarás primero:

| | el compilador original, y `--stock-mode` | v32cc con su propio nombre |
|---|---|---|
| `Texture* a, b;` | dos punteros | `a` un puntero, `b` un `Texture` (como en C) |
| `a == b` sobre structs | compara palabra a palabra | un error |
| `int c = f( 1 );` en el ámbito de archivo | se ejecuta al arrancar, antes de `main` | un error: no es una constante |
| `-8 >> 1` | lógico | aritmético |
| `010`, `'\0'` | diez, `'0'` | ocho, 0 |
| constantes de coma flotante | redondeadas a seis decimales | exactas |
| globales `const` | en RAM, se conservan | en ROM, se eliminan si no se usan |
| `(int*)0` | la dirección 0 | `NULL` |
| la dirección de la primera global | 0 | 1 |

[`dialect.c`](examples/ch05-language/dialect.c) es un archivo que provoca tres de ellas. Empieza con `// v32ref: expect-fail`, la marca que usa esta serie para un programa que **se supone** que no compila:

```c
int base = 5;
int doubled = base * 2;       // 1. un inicializador en el ámbito de archivo que no es constante

int main( void )
{
    int value = 1;
    int* a, b;                // 2. en C `b` es un int; el compilador original hace punteros a los dos
    a = &value;
    b = &value;
    int check = *b;

    Point p = { 1, 2 }, q = { 1, 2 };
    int same = ( p == q );    // 3. comparar structs con ==
    ...
```

```sh
$ v32cc dialect.c -o obj/dialect.asm
dialect.c:10:15: error: not a compile-time constant
dialect.c:18:17: error: invalid dereference of non-pointer (int)
dialect.c:21:20: error: invalid operands to comparison (struct <anonymous> and struct <anonymous>)
v32cc: error: parser finished with errors
$ v32cc --stock-mode dialect.c -o obj/dialect.asm
$ echo $?
0
```

La segunda declaración es la trampa clásica: en C, `int* a, b;` hace de `a` un puntero y de `b` un `int`; en el dialecto original el prefijo de tipo pertenece a todos los nombres, así que ambos son punteros. Si escribes para v32cc, escribe `int *a, *b;` o una declaración por línea, y la respuesta es la misma en los dos.

> [!TIP]
> Si no estás adaptando código existente, **ignora el dialecto original**. Escribe C. Donde esta serie necesita el dialecto (las cabeceras, un declarador), lo dice.

## Advertencias

v32cc informa de los errores probables como **advertencias**, cada una con un **tipo**, que es el nombre entre corchetes al final de la línea. Una advertencia no detiene la compilación; tú eliges qué activar, desactivar o convertir en error:

| Opción | Efecto |
|---|---|
| `-Wall` (o `-Wextra`) | activa cinco tipos de análisis que están desactivados por defecto: `unused-variable`, `unused-function`, `uninitialized`, `missing-return`, `tag-as-type` |
| `-Wkind` / `-Wno-kind` | activa o desactiva un tipo, por ejemplo `-Wint-conversion`, `-Wno-long-long` |
| `-w` | silencia todas las advertencias |
| `--warn-error` | convierte toda advertencia en error (también `-Werror`) |
| `--warn-error=kind,kind` | convierte en error solo esos tipos; `-kind` en la lista quita uno, como en `--warn-error=all,-long-long` |
| `--list-warnings` | imprime los tipos y cuáles están desactivados por defecto |

<details>
<summary><code>v32cc --list-warnings</code></summary>

```text
Warning kinds (-Wkind, -Wno-kind, --warn-error=kind):
  long-long            'long long' is a 32-bit word on Vircon32
  bitfield             bit-fields are stored as whole words, their widths are not enforced
  conflicting-types    a declaration disagrees with an earlier one
  constant-range       an integer constant does not fit in a 32-bit word or in 'int'
  implicit-function    a function is called before it is declared
  excess-initializer   more initializers than the object has elements
  return-type          return with or without a value that does not match the function's type
  extra-token          extra tokens at the end of a preprocessor directive
  warning-directive    a #warning directive
  unknown-attribute    an __attribute__ the compiler does not know (it has no effect)
  implicit-int         (off) a function definition without a return type is taken as 'int'
  unused-variable      (off) a local variable that is never used (on with -Wall)
  unused-function      (off) a static function that is never used (on with -Wall)
  uninitialized        (off) a local variable that is read before it is assigned (on with -Wall)
  missing-return       (off) a non-void function that can end without returning a value (on with -Wall)
  build-script         a build script that could not be written, or that exists and was not generated by v32cc
  stock-escape         an escape the stock compiler does not know, read as the character itself (stock dialect)
  ram-size             the globals leave little RAM for the stack, or overlap the C library's heap
  rom-hint             two units give a different #title or #version (the last one is used)
  int-conversion       (off) an implicit conversion between a pointer and an integer (the stock compiler refuses it)
  unused-argument      (off) a function argument that is never used (off by default, as the stock compiler's note is)
```

</details>

[`warnings.c`](examples/ch05-language/warnings.c) es un programa que **compila** y se gana una advertencia de la mayoría de los tipos. No lleva la marca `expect-fail`, porque las advertencias no lo detienen:

```sh
$ v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm
warnings.c:6:29: warning: excess elements in array initializer [-Wexcess-initializer]
warnings.c:8:5: warning: argument "unused" is not used [-Wunused-argument]
warnings.c:11:12: warning: 'result' is used uninitialized [-Wuninitialized]
warnings.c:14:5: warning: control reaches the end of non-void function 'sign_of' [-Wmissing-return]
warnings.c:26:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
warnings.c:27:16: warning: integer constant '5000000000' is too large for a 32-bit word; truncated [-Wconstant-range]
warnings.c:28:20: warning: initialization makes a pointer (int*) from an integer (int) without a cast [-Wint-conversion]
warnings.c:29:18: warning: initialization makes an integer (int) from a pointer (int*) without a cast [-Wint-conversion]
warnings.c:30:24: warning: implicit declaration of function 'later' [-Wimplicit-function]
warnings.c:25:9: warning: variable 'spare' is set but never used [-Wunused-variable]
```

Cada línea es `file:line:column: warning: text [-Wkind]`, y el tipo es lo que pasas a `-Wno-...` o a `--warn-error=`. Convertir un tipo en error y dejar el resto como advertencias:

```sh
$ v32cc --warn-error=long-long -Wall warnings.c -o obj/w2.asm
...
warnings.c:26:10: error: 'long long' is a 32-bit word on Vircon32 [-Werror=long-long]
...
v32cc: error: parser finished with errors
$ echo $?
1
```

Cuáles usar:

- **`-Wall` siempre.** No cuesta nada y encuentra la local sin inicializar, la función que se olvida de devolver un valor y la variable que te dejaste por ahí. Un programa para una máquina de palabras no tiene ningún motivo de ahorro de espacio para conservar una variable sin usar.
- **`-Wint-conversion` en código nuevo.** v32cc acepta un puntero guardado en un `int` y al revés (el compilador original rechaza ambas cosas), y en una máquina donde los dos son una palabra es fácil hacerlo sin querer. La advertencia está desactivada por defecto porque los programas originales lo hacen.
- **`--warn-error=long-long`** si tu código no debe depender nunca de 64 bits, y **`--warn-error=implicit-function`** porque una llamada a una función no declarada casi siempre es un `#include` que falta; sin la declaración, v32cc no puede comprobar los argumentos.
- Trata `constant-range` y `excess-initializer` como los fallos que son.

El script de compilación recuerda las opciones que le diste la primera vez, así que `./Make.sh` avisa de la misma forma. El [capítulo 17](17-debugging.es.md) analiza los diagnósticos con más profundidad.

## Las cabeceras originales como API de la consola

No hay sistema operativo entre tu programa y el hardware, ni biblioteca que enlazar. Las **cabeceras originales**, incluidas con v32cc exactamente como las tienen las herramientas oficiales, *son* la API de la consola. Cada una es un archivo `.h` normal con los **cuerpos de las funciones dentro**; cada función son unas pocas líneas de ensamblador en línea que leen o escriben los puertos de E/S de la consola ([referencia de ensamblador, puertos de E/S](../asmref.es.md#distribución-de-los-ioports-de-vircon32)). Incluir una cabecera añade solo las funciones que llamas, ya que el enlazado descarta el resto.

Conviene saber dos cosas antes del recorrido. Las funciones **no** son funciones de la biblioteca de C: `rand()` y `abs()` son lo que son aquí y no se garantiza nada estándar. Y **una cabecera no incluye a otra**: `time.h` no trae `video.h`, así que incluye lo que uses. El comienzo habitual de un programa es:

```c
#include "video.h"      // pantalla, texturas, dibujo
#include "time.h"       // end_frame(), contadores de fotogramas
#include "input.h"      // mando
```

| Cabecera | Para qué sirve | Las funciones que usarás primero | Capítulo |
|---|---|---|---|
| `video.h` | la GPU: tamaño de pantalla, colores, texturas, regiones, dibujo, la fuente de la BIOS | `clear_screen`, `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix`, `set_region_hotspot`, `draw_region_at`, `draw_region_zoomed_at`, `draw_region_rotated_at`, `draw_region_rotozoomed_at`, `set_multiply_color`, `set_blending_mode`, `set_drawing_point`, `set_drawing_scale`, `set_drawing_angle`, `make_color_rgb`, `make_color_rgba`, `make_gray`, `get_color_red`..`get_color_alpha`, `print_at`, `print`; macros `screen_width`, `screen_height`, `color_*`, `blending_*`, `bios_character_width`, `bios_character_height` | [7](07-graphics.es.md) |
| `input.h` | los mandos | `select_gamepad`, `gamepad_is_connected`, `gamepad_left`, `gamepad_right`, `gamepad_up`, `gamepad_down`, `gamepad_direction`, `gamepad_direction_normalized`, `gamepad_button_a`, `_b`, `_x`, `_y`, `_l`, `_r`, `_start` | [8](08-input.es.md) |
| `audio.h` | la SPU: 16 canales, sonidos | `select_sound`, `select_channel`, `play_sound`, `play_sound_in_channel`, `assign_channel_sound`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `resume_all_channels`, `stop_all_channels`, `set_channel_volume`, `set_channel_speed`, `set_channel_loop`, `set_channel_position`, `get_channel_state`, `set_global_volume`; macros `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing` | [9](09-sound.es.md) |
| `time.h` | el temporizador: el fotograma, el reloj | `end_frame`, `sleep`, `get_frame_counter`, `get_cycle_counter`, `get_date`, `get_time`, `translate_date`, `translate_time`; macros `frames_per_second`, `frame_time`; structs `date_info`, `time_info` | [6](06-game-loop-and-timing.es.md) |
| `memcard.h` | la tarjeta de memoria | `card_is_connected`, `card_is_empty`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_read_data`, `card_write_data`; el tipo `game_signature` | [13](13-data-tilemaps-and-saves.es.md) |
| `misc.h` | las funciones de memoria y de números aleatorios de la CPU, y un montón | `memcpy`, `memset`, `memcmp`, `rand`, `srand`, `malloc`, `free`, `calloc`, `realloc`, `exit` | [6](06-game-loop-and-timing.es.md) (números aleatorios), [13](13-data-tilemaps-and-saves.es.md) |
| `math.h` | matemáticas de coma flotante y enteras | `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `fmod`, `floor`, `ceil`, `round`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log`; macro `pi`, `INT_MIN`, `INT_MAX` | este capítulo |
| `string.h` | texto sobre arrays de palabras | `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`, `itoa`, `ftoa`; pruebas de caracteres `isdigit`, `isalpha`, `isupper`, `islower`, `isspace`, `isalphanum`, `isxdigit`, `isascii`; `tolower`, `toupper` | este capítulo |

Algunas cosas de esa tabla merecen un comentario.

- **`itoa` y `ftoa` son la forma de imprimir números**, como hace `show.h`: `itoa( value, buffer, 10 )` escribe los dígitos en un búfer de palabras (hasta base 16; no comprueba la longitud del búfer), y `ftoa( value, buffer )` escribe hasta cinco decimales y quita los ceros finales (`1.41421` para la raíz cuadrada de 2). `print_at( x, y, text )` dibuja texto con la fuente de la BIOS, de diez píxeles de ancho y veinte de alto, y un `'\n'` empieza una línea nueva. No hay `printf` sin la biblioteca de C ([capítulo 15](15-the-c-library.es.md)).
- **`malloc` está ahí**, en `misc.h`, como un asignador *first-fit* sobre una región de RAM que empieza en una megapalabra, pero los juegos de esta serie no lo usan: los arrays fijos de structs son más sencillos, no pueden fallar y no se fragmentan. Además da por hecho que `NULL` es -1.
- **`sleep( frames )` recibe fotogramas**, no segundos como en C estándar, y bloquea. **`rand()`** devuelve el valor actual del generador, un número positivo de 31 bits ([capítulo 6](06-game-loop-and-timing.es.md#números-aleatorios)).
- Las funciones que **seleccionan** (`select_texture`, `select_region`, `select_gamepad`, `select_sound`, `select_channel`) fijan el estado de un dispositivo sobre el que actúan las llamadas posteriores: la GPU, el puerto del mando y la SPU funcionan todos como "elige y luego usa". Ese es el modelo del hardware y la costumbre de los próximos capítulos.
- **Las cabeceras son la referencia**: son cortas, están comentadas y se leen bien. Cuando tengas dudas sobre el comportamiento de una función, lee `video.h` o `input.h`, en `inc/vircon32/` del árbol de v32cc, antes que nada.

> [!NOTE]
> `v32cc --freestanding` hace que v32cc deje de buscar en estas cabeceras, y `--hosted` pone las cabeceras de la biblioteca de C delante de ellas (consulta [más arriba](#null-y-los-punteros)). Lo predeterminado, sin ninguna de las dos, es lo que usa toda esta serie.

## Resumen

- **Todo es una palabra de 32 bits**: `char`, `short`, `int`, `long`, `long long`, `float`, `double` y los punteros. `sizeof` y las direcciones cuentan palabras; las cadenas ocupan una palabra por carácter; `memcpy` y `memset` reciben cuentas de palabras (y tratan 0 como 1).
- **`char` nunca da la vuelta**; `signed char`, `unsigned char` y `short` dan la vuelta pero siguen ocupando una palabra. `long long` es de 32 bits y da una advertencia. `>>` sobre `int` es aritmético (lógico en `--stock-mode`).
- **Un solo tipo de coma flotante.** Las conversiones son instrucciones únicas; cada instrucción tarda un ciclo; el coste de C es su número de instrucciones, sobre todo cargas, almacenamientos y llamadas. **La división por cero y un error de dominio en `math.h` detienen el programa** en la pantalla de error de la BIOS.
- **`NULL` es -1** porque la dirección 0 es RAM real; un puntero es verdadero cuando no es `NULL`; las globales a cero *no* son `NULL`. `--null 0` y `--hosted` usan 0.
- **Los structs son valores**; un array de structs más una marca `active` es la columna vertebral de un juego; los inicializadores designados y los literales compuestos hacen legibles las tablas.
- **Los datos `const` van a ROM**; las demás globales inicializadas cuestan código de arranque; la RAM está a cero al empezar; los inicializadores en el ámbito de archivo deben ser constantes.
- **`switch` es una tabla de saltos** cuando es denso; una tabla const es aún más sencilla.
- **El dialecto original es un subconjunto** de lo que lee v32cc; las rarezas originales se conservan por compatibilidad, y `--stock-mode` es la opción para ellas.
- **`-Wall` siempre**, `--warn-error=kind` para lo que no debe ocurrir; lee `--list-warnings`.
- **Las cabeceras originales son la API**: `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h`, `string.h`.

Lo siguiente es el fotograma: qué hace la consola 60 veces por segundo, qué aspecto tiene un bucle de juego a su alrededor y cómo medir y llevar el tiempo.

---

← [4. El proceso de compilación](04-the-build-pipeline.es.md) · [Índice](README.es.md) · [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) →

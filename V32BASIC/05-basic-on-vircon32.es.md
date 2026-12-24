[English](05-basic-on-vircon32.md) | **Español** | [Français](05-basic-on-vircon32.fr.md)

# 5. BASIC en Vircon32

Este capítulo es el BASIC que necesitas para el resto de la serie, y los puntos en los que V32BASIC difiere de QBasic 1.1 porque se ejecuta en una consola de 32 bits y se compila a través de C. Si conoces QBasic, lee las secciones marcadas como diferencias y echa un vistazo al resto. Todo lo de aquí está en un único programa, [examples/ch05-language/tour.bas](examples/ch05-language/tour.bas), que imprime lo que va encontrando; su salida está al [final](#el-programa-de-recorrido).

La referencia completa, sentencia por sentencia, es `docs/USAGE.md` en el paquete de V32BASIC.

## Contenido

- [Las partes de un programa](#las-partes-de-un-programa)
- [Tipos](#tipos)
  - [Enteros de 32 bits](#enteros-de-32-bits)
  - [Flotantes](#flotantes)
  - [Elegir tipos: DEFINT y sufijos](#elegir-tipos-defint-y-sufijos)
  - [Constantes](#constantes)
- [Aritmética y redondeo](#aritmética-y-redondeo)
- [Verdadero, falso y los operadores lógicos](#verdadero-falso-y-los-operadores-lógicos)
- [Cadenas](#cadenas)
  - [Cadenas sin recolector de basura](#cadenas-sin-recolector-de-basura)
- [Arrays](#arrays)
- [Registros](#registros)
- [Procedimientos](#procedimientos)
  - [Argumentos por referencia](#argumentos-por-referencia)
  - [Ver las variables a nivel de módulo](#ver-las-variables-a-nivel-de-módulo)
- [Control de flujo](#control-de-flujo)
- [La pantalla de texto](#la-pantalla-de-texto)
- [Errores en tiempo de ejecución](#errores-en-tiempo-de-ejecución)
- [Diferencias con QBasic](#diferencias-con-qbasic)
- [El programa de recorrido](#el-programa-de-recorrido)

## Las partes de un programa

- **El código a nivel de módulo** es todo lo que está fuera de un `SUB` o una `FUNCTION`. Se ejecuta primero, desde arriba, y el programa termina cuando llega a su final, a `END`, `STOP` o `SYSTEM`.
- **`SUB` y `FUNCTION`** se pueden escribir en cualquier sitio (el editor de QBasic los movía al final; a V32BASIC le da igual) y llamarse antes o después de su definición. Las líneas `DECLARE` se aceptan y se ignoran.
- **Las etiquetas** son números de línea (`10 PRINT`) o nombres seguidos de dos puntos al principio de una línea (`Three:`). Ambas funcionan con `GOTO`, `GOSUB` y `RESTORE`. Las etiquetas de un procedimiento le pertenecen a él.
- **Las mayúsculas y minúsculas** no importan en las palabras clave ni en los nombres. `'` y `REM` inician comentarios, `:` separa sentencias en una misma línea, y `_` al final de una línea la continúa en la siguiente.
- **Las palabras clave de las sentencias no pueden ser nombres.** La mayoría son las de QBasic, pero la consola añade algunas: una variable o un parámetro no puede llamarse `sprite`, ya que `SPRITE` es una sentencia. El traductor dice `expected a parameter name` o algo parecido en esa línea.

## Tipos

| Sufijo | `AS` | En V32BASIC | En QBasic |
|---|---|---|---|
| `%` | `INTEGER` | entero de 32 bits | 16 bits |
| `&` | `LONG` | entero de 32 bits | 32 bits |
| `!` | `SINGLE` | flotante de 32 bits | 32 bits |
| `#` | `DOUBLE` | flotante de 32 bits | 64 bits |
| `$` | `STRING` | cualquier longitud | hasta 32767 |

### Enteros de 32 bits

Los enteros de la consola son de 32 bits, así que INTEGER y LONG son el mismo tipo: de -2147483648 a 2147483647. `32767 + 1` es `32768`, no el `Overflow` de QBasic. Nada informa nunca de un desbordamiento: un resultado que no cabe da la vuelta, como en C. `300000 * 10000` imprime `-1294967296`.

Los programas escritos para QBasic que dependen de que INTEGER sea de 16 bits (enmascarar con `&HFFFF`, o contar con el desbordamiento) requieren atención; todo lo demás simplemente tiene más margen.

### Flotantes

SINGLE y DOUBLE son ambos el flotante de 32 bits de la consola, con unas 7 cifras significativas. Un programa que declara `AS DOUBLE` se compila y se ejecuta, con precisión simple. Los números se imprimen con 7 cifras significativas.

### Elegir tipos: DEFINT y sufijos

Un nombre sin sufijo es SINGLE salvo que una línea `DEFtype` diga otra cosa, como en QBasic:

```basic
DEFINT A-Z                  ' todo nombre sin sufijo es un INTEGER
DEFINT I-N                  ' solo los nombres que empiezan por I a N
DIM speed AS SINGLE         ' un nombre declarado conserva su tipo declarado
x! = 1.5                    ' un sufijo siempre gana
```

Para juegos, los enteros son el tipo por defecto adecuado. Las posiciones en una pantalla de 640 x 360 son números enteros, la aritmética entera es más barata que la de coma flotante en esta CPU, y un entero nunca acumula errores de redondeo. El Snake del [capítulo 11](11-tutorial-snake.es.md) es `DEFINT A-Z` y no tiene ni una fracción. Pong y el scroller guardan sus posiciones y velocidades en SINGLE, porque una pelota que se mueve 5 píxeles por fotograma en diagonal necesita fracciones; sus contadores de bucle e indicadores siguen siendo enteros.

### Constantes

```basic
CONST SPEED = 4, MAXX = 520
CONST HALFPI! = 1.5707963           ' una constante flotante: ponle el sufijo !
CONST SAVEFILE$ = "SCORES1"
CONST MAXLEN = GRIDW * GRIDH        ' expresiones con otras constantes
CONST SHEET = TEXTURE("assets/pong.png")   ' las funciones de la consola fijadas al traducir también son constantes
```

Un `CONST` se ve en todas partes, también dentro de los procedimientos, y no cuesta nada en tiempo de ejecución: se escribe en el C como su valor.

## Aritmética y redondeo

| Operador o función | Resultado |
|---|---|
| `/` | siempre un flotante: `7 / 2` es `3.5` |
| `\` | división entera: `7 \ 2` es `3`. Sus operandos se **redondean** primero a enteros, como en QBasic: `7.5 \ 2` es `8 \ 2`, `4` |
| `MOD` | el resto, con el signo del lado izquierdo: `-7 MOD 2` es `-1` |
| `^` | un flotante |
| `CINT(x)` | el entero más cercano, **mitades al par**: `CINT(2.5)` es `2`, `CINT(3.5)` es `4` |
| `FIX(x)` | corta la parte fraccionaria: `FIX(-2.7)` es `-2` |
| `INT(x)` | el entero igual o inferior: `INT(-2.7)` es `-3` |

Guardar un flotante en una variable entera lo redondea igual que `CINT`, como hacía QBasic. Dos consecuencias pillan a los programadores de C:

- `n = 2.5` guarda `2`, y `n = 3.5` guarda `4`.
- `x! \ TILE`, con un flotante `x!`, redondea primero `x!`: `39.6 \ 40` es `1`, no `0`. Cuando quieras el truncamiento de C, que es lo que quieres al convertir una posición en una celda de un mapa, escribe `FIX(x!) \ TILE`. El scroller lo hace en todos los sitios donde busca un tile ([capítulo 12](12-tutorial-scroller.es.md#el-mapa-de-tiles)).

## Verdadero, falso y los operadores lógicos

Una comparación vale **-1** cuando es verdadera y **0** cuando es falsa. `IF` trata como verdadero cualquier valor distinto de cero.

`AND`, `OR`, `XOR`, `NOT`, `EQV` e `IMP` trabajan sobre los bits de los enteros, así que solo son operadores lógicos con -1 y 0: `NOT 0` es `-1`, pero `NOT 1` es `-2`, que también es "verdadero". Guarda los indicadores como -1 y 0, nunca 1, y `NOT flag` siempre funcionará:

```basic
dead = -1                       ' no 1
IF NOT dead THEN ...
bot = menu = 1                  ' una comparación guardada como indicador: -1 o 0
```

## Cadenas

Las cadenas tienen cualquier longitud (la que permita la memoria). Están las funciones de QBasic: `LEN`, `LEFT$`, `RIGHT$`, `MID$`, `INSTR`, `UCASE$`, `LCASE$`, `LTRIM$`, `RTRIM$`, `SPACE$`, `STRING$`, `STR$`, `VAL`, `CHR$`, `ASC`, `HEX$`, `OCT$`; y la sentencia `MID$(s$, start, n) = t$`, que sobrescribe caracteres en su sitio.

Una función está ampliada: **`ASC(s$, n)`** es el código del enésimo carácter, sin crear antes una cadena de un carácter. `ASC(s$, n)` hace lo mismo que `ASC(MID$(s$, n, 1))`, por una fracción del coste, lo que importa cuando un bucle lee un mapa entero carácter a carácter ([capítulo 12](12-tutorial-scroller.es.md#cargar-un-nivel)).

```basic
s$ = "Vircon32"
PRINT LEFT$(s$, 3); "|"; MID$(s$, 4, 3); "|"; RIGHT$(s$, 2); "|"; LEN(s$); ASC(s$, 2); INSTR(s$, "32")
' Vir|con|32| 8  105  7
```

### Cadenas sin recolector de basura

QBasic mueve las cadenas de sitio y recoge la basura. La consola no tiene tiempo para eso, y V32BASIC prescinde de ello:

- **Cada variable de cadena posee un búfer**, obtenido con el `malloc` de la biblioteca de C. Un valor nuevo que cabe va al mismo búfer; uno más largo recibe un búfer nuevo y el antiguo se libera en el acto.
- **Las cadenas temporales**, los trozos que construye una expresión como `"SCORE" + STR$(score)`, van a una zona temporal que se vacía al principio de cada sentencia que la usa. Un bucle que construye cadenas en cada fotograma no pierde memoria.

La zona temporal tiene 16384 palabras por defecto. Una sola sentencia cuyos trozos no caben detiene el programa con `Out of string space`; `--tmp-words=N` agranda la zona.

El modelo de coste es sencillo: una expresión de cadena cuesta aproximadamente una palabra copiada por carácter, más una llamada por trozo. Dibujar `"SCORE" + STR$(score)` una vez por fotograma no es nada. Construir una cadena de 900 caracteres a base de llamadas a `MID$` en un bucle son varios miles de llamadas, que es una buena parte de un fotograma; lee los caracteres con `ASC(s$, n)` en su lugar.

## Arrays

```basic
DIM names$(2)                       ' 0 TO 2: tres elementos
DIM grid(1 TO 3, 1 TO 3)            ' cualquier límite, hasta 8 dimensiones
DIM SHARED cellX(MAXLEN - 1)        ' visible en todos los procedimientos
REDIM grid(1 TO 4, 1 TO 4)          ' nuevo tamaño; el contenido se borra
ERASE names$                        ' lo libera
PRINT LBOUND(grid, 2); UBOUND(grid, 2)
```

Un array que se usa sin `DIM` va de 0 (o 1, tras `OPTION BASE 1`) a 10 en cada dimensión, como en QBasic. Un nombre y un array con el mismo nombre son cosas distintas: `a` y `a()` pueden existir a la vez.

Los índices se comprueban por defecto: `a(11)` en un array de 0 a 10 detiene el programa con `Subscript out of range`. `--no-bounds-check` quita las comprobaciones para ganar velocidad ([capítulo 4](04-the-build-pipeline.es.md#las-opciones-de-v32basic)).

## Registros

Un `TYPE` contiene números y otros registros (no cadenas):

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
    hits AS INTEGER
END TYPE

DIM SHARED ball AS BallT
DIM SHARED drones(11) AS DroneT     ' un array de registros
ball.x = MIDX
drones(i).alive = -1
```

Cada campo necesita su tipo `AS`. Los registros son la forma en que los juegos guardan sus objetos: una pelota, dos palas, una reserva de doce drones ([capítulo 12](12-tutorial-scroller.es.md#reservas-de-registros)).

## Procedimientos

```basic
SUB MovePaddle (i)                          ' se llama como MovePaddle 0 o CALL MovePaddle(0)
FUNCTION Clamp! (value!, low!, high!)       ' el resultado se asigna al nombre de la función
    IF value! < low! THEN Clamp! = low! ELSE Clamp! = value!
END FUNCTION
SUB Explode (x AS SINGLE, y AS SINGLE)      ' AS en una lista de parámetros
SUB Bump (arr(), BYVAL n)                   ' un array entero; un parámetro pasado por valor
DEF FNsq (x) = x * x                        ' la antigua función de una sola línea
```

`EXIT SUB` y `EXIT FUNCTION` salen antes de tiempo. Las variables creadas dentro de un procedimiento son locales y empiezan valiendo 0 (o "") en cada llamada, así que la recursión funciona:

```basic
FUNCTION Factorial& (n)             ' recursión: cada llamada tiene su propio n
    IF n <= 1 THEN Factorial& = 1 ELSE Factorial& = n * Factorial&(n - 1)
END FUNCTION
```

### Argumentos por referencia

Como en QBasic, una variable que se pasa a un procedimiento se pasa **por referencia**: si el procedimiento cambia su parámetro, cambia la variable de quien llama. Así es como un procedimiento devuelve más de un valor:

```basic
' la celda a un paso de (x, y) en la dirección d, puesta en (nx, ny)
SUB CellAhead (x, y, d, nx, ny)
    nx = x + dirDX(d)
    ny = y + dirDY(d)
END SUB

CellAhead cellX(head), cellY(head), heading, nx, ny
```

El argumento es una copia, y el valor de quien llama queda como estaba, cuando:

- el parámetro es `BYVAL`;
- el argumento es una expresión, o una variable entre paréntesis: `Inc (c)`;
- **(una diferencia)** el tipo del argumento es distinto del del parámetro, como una variable INTEGER pasada a un parámetro SINGLE. QBasic se detiene con `Parameter type mismatch`; V32BASIC pasa una copia convertida.

### Ver las variables a nivel de módulo

Un procedimiento solo ve una variable a nivel de módulo si se declaró con `DIM SHARED` a nivel de módulo, o si el procedimiento la nombra en una sentencia `SHARED`. Los `CONST` se ven en todas partes. Los juegos declaran su estado con `DIM SHARED` cerca del principio, lo que se lee como la lista de todo lo que guarda el juego.

## Control de flujo

Todo el de QBasic: `IF ... THEN ... ELSE` en una línea, y el bloque `IF / ELSEIF / ELSE / END IF`; `SELECT CASE` con `CASE 1, 3 TO 5, IS > 9` y `CASE ELSE`; `FOR ... NEXT` con `STEP`; `WHILE ... WEND`; `DO ... LOOP` con `WHILE` o `UNTIL` en cualquiera de los dos extremos; `EXIT FOR` y `EXIT DO`; `GOTO`, `GOSUB ... RETURN`, `ON n GOTO` y `ON n GOSUB`.

En un `IF` de una sola línea, todas las sentencias que siguen a `THEN` le pertenecen:

```basic
IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1      ' las dos, solo cuando la pelota ha salido
```

## La pantalla de texto

`PRINT`, `PRINT USING`, `LOCATE`, `COLOR`, `CLS`, `INPUT` y `LINE INPUT` funcionan como en QBasic sobre una pantalla de texto de **80 columnas por 24 filas** (una fila menos que QBasic: `LOCATE 25` es la fila 24), de 8 x 15 píxeles por carácter. El terminal de la consola tiene un único color de fondo para toda la pantalla, así que `COLOR , bg` cambia el fondo en todas partes. La pantalla de texto se dibuja encima de los gráficos, así que también es una forma rápida de mostrar un valor de depuración en un juego: `LOCATE 1, 1: PRINT x`.

`INPUT` lee un teclado v32kbd en cualquier puerto de mando salvo el primero y, si no lo hay, abre un teclado en pantalla ([capítulo 8](08-input.es.md#el-teclado)). `VIEW PRINT top TO bottom` limita las filas que `PRINT` desplaza (hace falta V32BASIC `20261218-dev` o posterior).

## Errores en tiempo de ejecución

Un error que el traductor no puede ver detiene el programa con el mensaje de QBasic: `Subscript out of range`, `Division by zero`, `Illegal function call`, `Out of DATA`, `RETURN without GOSUB`, `Out of string space`, `Out of memory` y los errores de la tarjeta de memoria ([capítulo 13](13-data-includes-and-saves.es.md#errores)). No hay `ON ERROR`. Compila con `-g` y v32sim podrá decirte la línea ([capítulo 14](14-memory-and-assembly.es.md#depuración)).

## Diferencias con QBasic

| | QBasic 1.1 | V32BASIC |
|---|---|---|
| INTEGER | 16 bits, el desbordamiento es un error | 32 bits, da la vuelta en silencio |
| DOUBLE | 64 bits | 32 bits |
| Imprimir números | las reglas propias de QBasic para pasar a la forma `1E+10` | las reglas de `%g` de C, con 7 cifras |
| `RANDOMIZE n` | inicializa el generador | lo inicializa de otra forma, así que las secuencias tras `RANDOMIZE n` difieren (la secuencia por defecto es la de QBasic) |
| `TIMER` | segundos desde medianoche | el reloj de la consola al arrancar más los fotogramas transcurridos |
| La pantalla de texto | 25 filas; un color de fondo por carácter | 24 filas; un único color de fondo |
| Un argumento por referencia de otro tipo | `Parameter type mismatch` | se pasa una copia convertida |
| Cadenas | las gestiona un recolector de basura | búferes propios y una zona temporal por sentencia |
| `INKEY$` sin ninguna tecla esperando | devuelve el control enseguida | espera al siguiente fotograma (un bucle de sondeo va a 60 Hz) |
| `PEEK`, `POKE` | bytes en un segmento (`DEF SEG`) | palabras de 32 bits en una dirección ([capítulo 14](14-memory-and-assembly.es.md)) |

Aún no están: archivos de acceso aleatorio y binarios (`FIELD`, `GET #`, `PUT #`, `LOF`, `SEEK`), `ON ERROR` y `RESUME`, `STATIC`, cadenas de longitud fija (`STRING * n` se acepta, con un aviso, como una cadena normal), campos de cadena en `TYPE`, `DEF SEG`, `INP` y `OUT` (usa `ASM`), la forma gráfica de `VIEW`, `WINDOW`, `DRAW`, `COMMON`, `CHAIN`, `SHELL`, `TIME$`, `DATE$`, `ENVIRON$`, `COMMAND$`.

Los archivos de texto secuenciales en la tarjeta de memoria (`OPEN`, `PRINT #`, `INPUT #`), `PLAY`, `SOUND`, `POINT`, `PAINT`, `GET`, `PUT`, `PALETTE` y los arcos de `CIRCLE` requieren V32BASIC `20261221-dev` o posterior. Sus palabras son reservadas, como en QBasic, así que un programa antiguo con un `SUB` llamado `Put` tiene que cambiarle el nombre.

## El programa de recorrido

[examples/ch05-language/tour.bas](examples/ch05-language/tour.bas) recorre este capítulo e imprime lo que encuentra:

```sh
$ V32BASIC tour.bas -o obj/tour.vbin --rom-xml=obj/tour.xml && ./Make.sh
$ v32sim -r -q --max-frames=30 --console bin/tour.v32
integer 32768   long 2147483647   7 / 2 = 3.5   7 \ 2 = 3   7 MOD 2 = 1
rounding: CINT(2.5) = 2  CINT(3.5) = 4  FIX(-2.7) =-2  INT(-2.7) =-3
true is-1  false is 0  NOT 0 =-1
Vir|con|32|BASIC| 8  105  7
vircon32  42  7  FF *****
one two grid(2,3) = 6  bounds 1  3
corner 1 at (190.9, 215.1), perimeter  587.79
factorial(10) = 3628800   reversed: desserts
 1 , 2 ,fizz, 4 , 5 ,fizz, 7 , 8 ,fizz, 10 , 11 ,fizz,big,big,big
GOSUB at 3
count 5
Press any key to continue
```

Los números se imprimen como en QBasic: un espacio o un signo menos delante, y un espacio detrás.

---

← [4. El proceso de compilación](04-the-build-pipeline.es.md) · [Índice](README.es.md) · [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) →

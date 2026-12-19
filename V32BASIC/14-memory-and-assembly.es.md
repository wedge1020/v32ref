[English](14-memory-and-assembly.md) | **Español** | [Français](14-memory-and-assembly.fr.md)

# 14. Memoria y ensamblador

Bajo el BASIC hay una máquina de palabras de 32 bits, y V32BASIC deja que un programa llegue hasta ella. `VARPTR` y `SADD` dicen dónde están las cosas, `PEEK` y `POKE` leen y escriben palabras, y `ASM` pone instrucciones de Vircon32 en medio del programa. Este capítulo muestra cómo es un programa en memoria, cómo usar estas herramientas con cuidado y, después, cómo averiguar qué está haciendo un programa cuando hace algo mal: el depurador y el perfilador, al nivel de las líneas de BASIC.

El ejemplo es [ch14-memory/memory.bas](examples/ch14-memory/memory.bas), que imprime lo que encuentra:

```
n lives at &H19 and holds 1234
after POKE, n = 99
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
the characters of s$: 66  65  83 ... C
after POKE: bASIC
1.0 as bits: &H3F800000
37 + 5 in assembly = 42
37 squared = 1369
frame counter port: 3  FRAMES: 3
Twice(21) = 42
```

## Contenido

- [Una máquina de palabras](#una-máquina-de-palabras)
  - [El mapa de memoria](#el-mapa-de-memoria)
- [VARPTR, PEEK y POKE](#varptr-peek-y-poke)
  - [Registros y arrays en memoria](#registros-y-arrays-en-memoria)
  - [Cadenas: SADD](#cadenas-sadd)
  - [Los bits de un SINGLE](#los-bits-de-un-single)
  - [Qué no tocar con POKE](#qué-no-tocar-con-poke)
- [ASM](#asm)
  - [Nombrar variables](#nombrar-variables)
  - [Puertos de E/S](#puertos-de-es)
  - [Una FUNCTION en ensamblador](#una-function-en-ensamblador)
  - [Cuándo merece la pena el ensamblador](#cuándo-merece-la-pena-el-ensamblador)
- [Depuración](#depuración)
  - [Compilar con -g](#compilar-con--g)
  - [Dónde ocurrió un error en tiempo de ejecución](#dónde-ocurrió-un-error-en-tiempo-de-ejecución)
  - [Los nombres de las variables](#los-nombres-de-las-variables)
  - [Vigilar una variable](#vigilar-una-variable)
  - [En qué se va el tiempo](#en-qué-se-va-el-tiempo)
- [Referencia rápida](#referencia-rápida)

## Una máquina de palabras

Vircon32 no tiene bytes. Su memoria es una fila de palabras de 32 bits, y una dirección cuenta palabras: la dirección 100 y la dirección 101 son dos palabras completas, una al lado de la otra. Cada INTEGER y cada SINGLE es una palabra, igual que cada carácter de una cadena y cada campo de un registro.

Por eso `PEEK` y `POKE` mueven aquí una palabra entera, donde los de QBasic mueven un byte, y por eso no hay `DEF SEG`: una sola dirección llega a toda la memoria.

### El mapa de memoria

| Direcciones | Qué hay ahí |
|---|---|
| `&H0` a `&H3FFFFF` | RAM, 4M palabras: las variables del programa, el montón (heap) donde viven los arrays y las cadenas, la pila |
| `&H10000000` | la BIOS |
| `&H20000000` | el programa del cartucho, que es de solo lectura |
| `&H30000000` | la tarjeta de memoria |

La [referencia de ensamblador](../asmref.es.md#mapa-de-memoria-de-vircon32) tiene los detalles.

## VARPTR, PEEK y POKE

`VARPTR(v)` es la dirección de una variable, un elemento de array o un campo de registro. `PEEK(dirección)` es la palabra que hay en una dirección, y `POKE dirección, valor` escribe una:

```basic
n = 1234
PRINT "n lives at &H"; HEX$(VARPTR(n)); " and holds"; PEEK(VARPTR(n))
POKE VARPTR(n), 99                  ' escribir la palabra es escribir la variable
PRINT "after POKE, n ="; n
```

```
n lives at &H19 and holds 1234
after POKE, n = 99
```

La dirección es la que la compilación haya dado a la variable; cambia cuando cambia el programa, así que nunca la anotes como un número. Tómala de `VARPTR` cada vez.

### Registros y arrays en memoria

Los campos de un registro son palabras en el orden de su `TYPE`, y los elementos de un array están uno junto a otro:

```basic
TYPE PointT
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM p AS PointT, table(3)

p.x = 7: p.y = 8
PRINT "p.y is one word after p.x:"; VARPTR(p.y) - VARPTR(p.x); " PEEK gives"; PEEK(VARPTR(p.x) + 1)
FOR i = 0 TO 3: POKE VARPTR(table(0)) + i, i * i: NEXT
PRINT "table:"; table(0); table(1); table(2); table(3)
```

```
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
```

En un array bidimensional, el último subíndice es el que avanza más deprisa: a `b(2, 3)` le sigue `b(2, 4)`, como en C. Un array vive en el montón, y `ERASE` y `REDIM` le dan memoria nueva, así que vuelve a tomar la dirección después de cualquiera de los dos.

### Cadenas: SADD

`SADD(s$)` es la dirección del primer carácter de una cadena. Cada carácter es una palabra que contiene su código:

```basic
s$ = "BASIC"
a = SADD(s$)
PRINT "the characters of s$:"; PEEK(a); PEEK(a + 1); PEEK(a + 2); "... "; CHR$(PEEK(a + 4))
POKE a, ASC("b")
PRINT "after POKE: "; s$
```

```
the characters of s$: 66  65  83 ... C
after POKE: bASIC
```

Una cadena conserva su búfer mientras los valores nuevos quepan en él, y recibe uno más grande cuando llega un valor más largo, así que `SADD` puede cambiar cuando la cadena crece. Vuelve a tomarla después de cualquier asignación. Nunca hagas `POKE` más allá de la longitud de la cadena: las palabras que siguen al último carácter pertenecen a otra cosa.

### Los bits de un SINGLE

`PEEK` de un SINGLE da sus 32 bits como un INTEGER, que es la forma de ver los bits de un número de coma flotante:

```basic
f! = 1
PRINT "1.0 as bits: &H"; HEX$(PEEK(VARPTR(f!)))
```

```
1.0 as bits: &H3F800000
```

`POKE` en un SINGLE escribe bits de la misma forma, así que `POKE VARPTR(f!), &H3F800000` hace que `f!` valga 1.0.

### Qué no tocar con POKE

`VARPTR` y `SADD` dan direcciones en las que es seguro escribir, mientras la variable o la cadena sigan ahí. Cualquier otra cosa no lo es:

- El montón y la pila contienen la contabilidad de los arrays, las cadenas y las llamadas a procedimientos. Un `POKE` ahí rompe el programa en otro sitio, más tarde, de una forma difícil de rastrear hasta su origen.
- La BIOS y el cartucho no se pueden escribir: la CPU se detiene con `InvalidMemoryWrite` ([la referencia de ensamblador](../asmref.es.md#códigos-de-error-de-la-cpu)).
- Leer siempre es seguro dentro de la RAM; escribir solo es seguro a través de una dirección que el programa acaba de tomar.

La mayoría de los programas nunca necesitan ninguno de los dos. `PEEK` y `POKE` sirven para ver cómo funciona la máquina, para pasar una dirección a un bloque `ASM` y para algún truco ocasional que no se puede escribir de otra forma.

## ASM

`ASM` pone instrucciones de Vircon32 en el lugar donde está, una instrucción por cada cadena entre comillas:

```basic
x = 37
ASM "mov R0, {x}", "iadd R0, 5", "mov {y}, R0"
PRINT "37 + 5 in assembly ="; y
ASM "mov R0, {x}", "imul R0, R0", "mov {sq}, R0"
PRINT "37 squared ="; sq
```

```
37 + 5 in assembly = 42
37 squared = 1369
```

Las instrucciones son las de v32as, con los nombres y las formas de operando de la [referencia de ensamblador](../asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-detallada). V32BASIC escribe el bloque en el C como un único `asm { }` de v32cc, y v32as lo ensambla con el resto del programa, así que un error en una instrucción lo informa v32as.

Los registros R0 a R10 se pueden usar libremente dentro de una sentencia `ASM`. No conservan sus valores de un `ASM` al siguiente, porque el BASIC compilado que hay entre ellos usa los mismos registros. Deja la pila como la encontraste: cada `push` necesita su `pop` en la misma sentencia.

### Nombrar variables

Dentro de una instrucción:

| Escrito | Significa |
|---|---|
| `{n}` | la variable numérica `n` (INTEGER o SINGLE, con su sufijo si lo tiene: `{n%}`, `{f!}`) |
| `{&n}` | la dirección de la variable `n`, o la etiqueta de un `SUB` o una `FUNCTION` |
| `{Name}` dentro de `FUNCTION Name` | el resultado de la función |

Solo se pueden nombrar variables numéricas simples. Las cadenas, los arrays, los registros, las constantes y los parámetros pasados por referencia no: copia antes lo que necesites en una variable local, o pasa su `VARPTR` en una variable. Un parámetro `BYVAL` es una variable simple y se puede nombrar.

### Puertos de E/S

Todo lo que está fuera de la CPU, la GPU, el chip de sonido, los mandos, el temporizador y la tarjeta de memoria, se alcanza a través de puertos de E/S con las instrucciones `in` y `out`. El puerto forma parte de la instrucción, y por eso no se ofrecen `INP` y `OUT` de QBasic: lee un puerto en `ASM`, por su nombre:

```basic
ASM "in R0, TIM_FrameCounter", "mov {fc}, R0"          ' un puerto de E/S, leído por su nombre
PRINT "frame counter port:"; fc; " FRAMES:"; FRAMES
```

```
frame counter port: 3  FRAMES: 3
```

Los nombres están en la [referencia de ensamblador](../asmref.es.md#distribución-de-los-ioports-de-vircon32). Leer un puerto es inofensivo; escribir en uno cambia el estado del que dependen las propias sentencias de V32BASIC: la textura seleccionada, el punto de dibujo, el color del canal de sonido. Haz `out` a un puerto de la GPU y el siguiente `SPRITE` puede dibujar con tu ajuste, no con el suyo. Escribe en puertos solo para lo que V32BASIC no tenga sentencia, y restaura lo que hayas cambiado.

### Una FUNCTION en ensamblador

Dentro de una `FUNCTION`, `{Name}` es su resultado, así que una función entera puede estar en ensamblador:

```basic
PRINT "Twice(21) ="; Twice(21)

' una FUNCTION en ensamblador: {Twice} es su resultado
FUNCTION Twice (BYVAL v)
    ASM "mov R0, {v}", "shl R0, 1", "mov {Twice}, R0"
END FUNCTION
```

```
Twice(21) = 42
```

`BYVAL` hace que `v` sea una copia, una variable simple que `ASM` puede nombrar. Sin él, `v` sería una referencia a la variable del llamante, que `ASM` no puede nombrar.

### Cuándo merece la pena el ensamblador

Pocas veces, y solo después de medir. v32cc compila la aritmética del BASIC en las mismas instrucciones que escribirías tú, así que `x + 5` en ensamblador no ahorra nada. Lo que el ensamblador puede ahorrar es el trabajo que el BASIC hace alrededor de la aritmética: un bucle sobre un array sin comprobación de límites en cada elemento, una copia de bloque con las instrucciones de cadena de la CPU, un cálculo que se mantiene en registros de principio a fin.

Averigua primero en qué se va el tiempo ([más abajo](#en-qué-se-va-el-tiempo)). En el scroller, lo más caro por sí solo es la comprobación de límites en cada acceso a un array, y `--no-bounds-check` la elimina en todo el programa sin una línea de ensamblador ([capítulo 12](12-tutorial-scroller.es.md#lo-que-cuesta)).

## Depuración

Un error en tiempo de ejecución imprime el mensaje de QBasic, `Subscript out of range` o `Division by zero`, y se detiene. No imprime la línea, porque el cartucho no la conoce: solo conoce la dirección de una instrucción. La herramienta que sí la conoce es v32sim, cuando el cartucho se compila con `-g`.

El [tutorial de v32sim](../v32sim/README.es.md) cubre el depurador para todos los lenguajes; [su capítulo 7](../v32sim/07-source-level-debugging.es.md) trata de la depuración a nivel de código fuente. Esta sección cuenta lo que es particular de V32BASIC.

### Compilar con -g

```sh
$ V32BASIC -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh
```

`-g` hace que V32BASIC escriba marcadores `#line` que unen cada línea del C a una línea del `.bas`, y que pase `-g` a v32cc y v32as. Junto a `bug.vbin` aparecen `bug.vbin.debug` (direcciones a líneas), `bug.vbin.sym` (etiquetas) y `bug.vbin.vars` (variables, sus tipos y dónde están). v32sim los encuentra junto al `.vbin` del cartucho en `obj/`, o junto al `.v32`.

### Dónde ocurrió un error en tiempo de ejecución

[ch14-memory/bug.bas](examples/ch14-memory/bug.bas) suma un elemento de más:

```basic
' bug.bas -- un elemento de más (capítulo 14, Depuración: compila con -g, luego break bas_error, bt)
DEFINT A-Z
DIM SHARED heights(9)
FOR i = 0 TO 9: heights(i) = i * 3: NEXT
total = SumTo(10)
PRINT "total"; total

FUNCTION SumTo (n)
    s = 0
    FOR i = 0 TO n
        s = s + heights(i)
    NEXT
    SumTo = s
END FUNCTION
```

Se detiene con `Subscript out of range`. Todos los errores en tiempo de ejecución pasan por una función del entorno de ejecución, `bas_error`, así que un punto de ruptura ahí se detiene en cualquier error, y `bt` muestra la pila de llamadas en líneas de BASIC. Un archivo de órdenes, `s.cmd`:

```
break bas_error
run 10
bt
frame 2
locals
quit
```

```sh
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32
```

```
[breakpoint] triggered on 0x200000DD (basrt.c:13 in bas_error)
#0  bas_error (basrt.c:13)
#1  bas_ix1 (basrt.c:610)  [0x200001CD]
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
#3  main (bug.bas:5)  [0x2000056E]
...
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
11	        s = s + heights(i)
...
pN_i = 0x003FFFEB    (ptr, BP+2)
lS_i = 135    (int, BP-3)
lI_i = 10    (int, BP-4)
```

(Se han omitido las variables globales del entorno de ejecución, que `locals` también lista.) Léelo de abajo arriba: la línea 5 llamó a `SumTo`, la línea 11 de `SumTo` indexó un array, y el índice estaba fuera de rango. `frame 2` selecciona el marco de `SumTo`, y sus variables locales dicen por qué: `i` vale 10, y `heights` va de 0 a 9. La corrección es `FOR i = 0 TO n - 1`, o `DIM SHARED heights(10)`.

`bas_ix1` es la comprobación de límites de un array unidimensional; `bas_ix2` y `bas_ixn` comprueban los de dos y más dimensiones. A `bas_error` se llega desde ellas para los subíndices, desde la división para `Division by zero`, y así sucesivamente, de modo que el marco que hay debajo de `bas_error` dice qué tipo de error fue, y el primer marco con una línea de `.bas` dice dónde.

### Los nombres de las variables

El C que escribe V32BASIC nombra cada variable a partir de su nombre en BASIC, así que el depurador las conoce por estos nombres:

| BASIC | Nombre en C |
|---|---|
| `score` a nivel de módulo (o `SHARED`) | `gSCORE_i`: `g` de global, el nombre en mayúsculas, `_i` de INTEGER |
| `camera` declarada `AS SINGLE` | `gCAMERA_s`: `_s` de SINGLE |
| `name$` | `gNAME_S`: `_S` de cadena (*string*) |
| `s` local a un procedimiento | `lS_i`: `l` de local |
| parámetro `n` | `pN_i`: `p` de parámetro. Un parámetro pasado por referencia es un puntero a la variable del llamante: `x 0x003FFFEB` lo lee |
| array `heights` | `gHEIGHTS_iA`: `A` de array, una estructura cuyo `data` apunta a los elementos |
| registro `ship AS ShipT` | `gSHIP_rSHIPT`; su campo `x` es `f_X`, nombrado con un punto: `gSHIP_rSHIPT.f_X` |
| `SUB DroneHit` | `proc_DRONEHIT` (`proc_DRONEHIT_s0` en la pila) |

`print NOMBRE` muestra la palabra de una variable en hexadecimal, así que un SINGLE se imprime como sus bits; `locals` la muestra con su tipo, como un número.

### Vigilar una variable

Un punto de vigilancia (watchpoint) detiene el programa cuando una condición sobre una variable se hace verdadera. «¿Cuándo pasa la puntuación de 1.000, y qué dio los puntos?» en el scroller:

```
watch gSCORE_i >= 1000 thousand
run 3000
bt
quit
```

```sh
$ v32sim -q -L C --source --fast --input='START@100-102,A@110-6000' -C w.cmd scroller.v32
```

```
Watchpoint set: [gSCORE_i] >= 0x000003E8 (thousand)
[wpoint] triggered: thousand [gSCORE_i] >= 0x000003E8 (current: 0x000003E8 vs 0x000003E8)
#0  proc_DRONEHIT_s0 (scroller.bas:458)
#1  proc_SHOTCOLLIDE_s0 (scroller.bas:610)  [0x20002600]
#2  proc_WORLDCOLLIDE_s0 (scroller.bas:666)  [0x200028EA]
#3  proc_WORLDUPDATE_s0 (scroller.bas:681)  [0x20002932]
#4  proc_UPDATEPLAY_s0 (scroller.bas:819)  [0x20003331]
#5  proc_GAMEUPDATE_s0 (scroller.bas:844)  [0x200033D0]
#6  main (scroller.bas:196)  [0x20003A76]
```

Un dron, alcanzado por un disparo, dio los puntos que llegaron a 1.000. `--input` pulsa los mismos botones en los mismos fotogramas en cada ejecución, así que la parada ocurre siempre en el mismo fotograma.

### En qué se va el tiempo

El perfilador de v32sim cuenta las instrucciones gastadas en cada función del programa, procedimientos incluidos. Aquí está el scroller, compilado con `-g`, durante sus primeros 2.300 fotogramas, título y nivel 1:

```sh
$ v32sim -r --fast --max-frames=2300 --input='START@100-102,A@110-6000' \
      --profile-by=function --profile-top=8 bin/scroller.v32
```

```
# 136499347 instructions executed; hottest functions:
    26877020  19.7%     19 addresses  bas_ix1  (from 0x2000023F)
    14245702  10.4%    209 addresses  proc_SHOTCOLLIDE_s0  (from 0x20002539)
    13909424  10.2%    968 addresses  bas_wait_end_s0  (from 0x2000420C)
    13471344   9.9%     36 addresses  bas_ix2  (from 0x20000263)
    12371923   9.1%    107 addresses  bas_sprite  (from 0x20000B0B)
    11216526   8.2%    126 addresses  proc_DRAWGROUND_s0  (from 0x20002A26)
     5467944   4.0%    543 addresses  proc_DRAWACTORS_s0  (from 0x20002BAB)
     4154918   3.0%     43 addresses  proc_OVERLAP_s0  (from 0x2000114A)
```

Las funciones cuyo nombre empieza por `bas_` son el entorno de ejecución de V32BASIC; las que empiezan por `proc_`, los procedimientos del programa. Léelo como una lista de sospechosos: las comprobaciones de límites, `bas_ix1` y `bas_ix2`, se llevan casi el 30% del trabajo, más que cualquier procedimiento, y son el tercio del coste de juego que elimina `--no-bounds-check` ([capítulo 12](12-tutorial-scroller.es.md#lo-que-cuesta)). `ShotCollide` es el procedimiento más ocupado: 24 disparos contra 12 drones y 6 tanques, en cada fotograma. `bas_wait_end` es el final de cada fotograma en `VSYNC`.

El perfil dice dónde mirar, y las estadísticas por fotograma del [capítulo 6](06-game-loop-and-timing.es.md#medir) dicen si un cambio ha ayudado.

## Referencia rápida

| | |
|---|---|
| `VARPTR(v)` | la dirección de una variable, un elemento o un campo |
| `SADD(s$)` | la dirección del primer carácter de una cadena; un carácter por palabra |
| `PEEK(a)`, `POKE a, v` | leer y escribir la palabra de 32 bits de la dirección `a` |
| `ASM "instr", "instr", ...` | instrucciones para v32as; `{n}` una variable numérica, `{&n}` una dirección o la etiqueta de un procedimiento, `{Name}` el resultado de una función |
| `-g` | archivos de depuración para v32sim: líneas del `.bas`, variables |
| `break bas_error` | detenerse en cualquier error en tiempo de ejecución; `bt` dice dónde |
| `--profile-by=function` | las instrucciones gastadas en cada procedimiento y función del entorno de ejecución |

---

← [13. Datos, inclusiones y guardado](13-data-includes-and-saves.es.md) · [Índice](README.es.md)

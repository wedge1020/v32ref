[English](06-preprocessor-and-macros.md) | **Español** | [Français](06-preprocessor-and-macros.fr.md)

# 6. El preprocesador y las macros

El ensamblador de Vircon32 no tiene expresiones: `mov R0, 640 - 16` es un error de
sintaxis, un `%define` no puede sumar dos constantes, y cada etiqueta que necesitas
para saltar por encima de un bloque hay que inventarla a mano. Escribir un juego
entero en ensamblador puro sería un largo ejercicio de copiar números. v32as lo
resuelve **antes** de que se ejecute el ensamblador propiamente dicho: un
preprocesador de texto a texto con constantes que saben hacer aritmética,
condicionales, bucles en tiempo de ensamblado, macros de sentencia con comprobación
de operandos y etiquetas privadas. Este capítulo lo enseña a través de las
funciones que un juego usa de verdad, muestra la salida real de `-E -P` de cada una
y termina recorriendo la pequeña "biblioteca de juego" (`examples/lib/hw.inc`,
`text.asm`, `draw.asm`) sobre la que se construye el resto de la serie.

Necesitas los capítulos [4](04-assembly-essentials.es.md) y [5](05-build-pipeline.es.md). Los
programas están en [`examples/ch06-macros/`](examples/ch06-macros/): un programa con
aspecto de juego (`macros.asm`) y una carpeta `demos/` de archivos diminutos que solo
sirven para mirar la salida del preprocesador. La referencia es la
[sección Preprocessor del README de v32as](https://github.com/wedge1020/v32as/blob/main/README.md#preprocessor)
(también `man v32as-language`, `man v32as-inc`, `man v32as-control`).

## Contenido

- [Por qué un preprocesador](#por-qué-un-preprocesador)
- [Ver lo que hace el preprocesador: -E -P y -D](#ver-lo-que-hace-el-preprocesador--e--p-y--d)
- [Definiciones y expresiones](#definiciones-y-expresiones)
- [Macros de sentencia](#macros-de-sentencia)
- [Etiquetas locales](#etiquetas-locales)
- [Repetición](#repetición)
- [Las bibliotecas incluidas](#las-bibliotecas-incluidas)
- [Una biblioteca de juego](#una-biblioteca-de-juego)
- [Juntándolo todo](#juntándolo-todo)

## Por qué un preprocesador

Un juego está lleno de números derivados de otros números: el límite derecho del
jugador es `SCREEN_W - PLAYER_W`, el centro de la pantalla es `SCREEN_W / 2`, una tabla
tiene `N` entradas, así que un bucle se detiene en `N`. El ensamblador lee operandos,
no expresiones:

```sh
$ tail -n +2 demos/nomath.asm
%define A 4
%define B 5
_main:
    mov   R0, A+B
$ v32as demos/nomath.asm -o obj/x.vbin
demos/nomath.asm:5: error: syntax error, unexpected "'+'", expecting end of line
```

y no hay ningún truco con `%define` que lo haga funcionar, porque un `%define` solo
sustituye *texto* (`A+B` se queda en `4+5`). El preprocesador añade la pieza que falta,
`%eval(...)`, que calcula un número y escribe el resultado en el código fuente.
También te da lo que normalmente le falta a un ensamblador para escribir programas
legibles:

| Quieres | Función | Sección |
|---|---|---|
| nombres para los números, también para los calculados | `%define`, `%eval(...)`, `%assign` | [Definiciones y expresiones](#definiciones-y-expresiones) |
| una variante del programa (depuración, una velocidad) | `%if`, `%ifdef`, `-D NAME=value` | la misma |
| una secuencia recurrente de 3 a 20 líneas con un nombre | `%macro` | [Macros de sentencia](#macros-de-sentencia) |
| bucles que se ejecutan una vez, antes de que empiece el programa | `%rep` | [Repetición](#repetición) |
| bloques `if` / `while` sin inventar etiquetas | `IF` ... `ENDIF` de `control.inc` | [Las bibliotecas incluidas](#las-bibliotecas-incluidas) |

> [!NOTE]
> Todo esto es una **extensión de v32as**. El `assemble` oficial tiene `%define`,
> `%ifdef`, `%include`, `%error` y `%warning`, y nada más. Un programa que usa las
> extensiones no se puede compilar con `--standard` (consulta el
> [capítulo 16](16-advanced-features.es.md#compatibilidad-estricta---standard)). El
> preprocesador extendido se ejecuta en todos los archivos; no hay nada que activar.

El preprocesador trabaja por líneas. Una *directiva* es una línea cuyo primer
carácter que no es un espacio es `%`; todo lo demás es código y se le aplica la
expansión de macros, salvo dentro de cadenas, literales de carácter, comentarios y
números. Los nombres de las directivas no distinguen mayúsculas de minúsculas; los
nombres que defines tú sí (`FAST` y `fast` son distintos).

## Ver lo que hace el preprocesador: -E -P y -D

Dos opciones convierten el preprocesador en algo que puedes mirar. `-E` imprime el
código fuente preprocesado en lugar de ensamblarlo; `-P` (con `-E`) omite los
marcadores `# LINE "FILE"`. `-D NAME[=VALUE]` define un nombre desde la línea de
comandos (el valor por defecto es 1), `-U NAME` anula una definición. Cada bloque de
salida de este capítulo es la salida real de `v32as -E -P` (recortada con `...`, y sin
las líneas de comentario de las bibliotecas incluidas). Cuando una macro no hace lo
que querías, `-E -P` es lo primero que hay que ejecutar: muestra las instrucciones que
el ensamblador verá de verdad. (Es también lo que ejecuta el `Make.sh` generado antes
del optimizador; consulta el [capítulo 5](05-build-pipeline.es.md#scripts-de-compilación-generados)
y el [capítulo 15](15-debugging.es.md#leer-los-diagnósticos)).

## Definiciones y expresiones

`%define NAME tokens` da un nombre a un fragmento de texto, que se usa allí donde el
nombre aparezca después en el código. La expansión ocurre donde se **usa** el nombre,
no donde se define ("enlace tardío"), y `%undef NAME` lo olvida. Para números que
dependen de otros números, envuelve la aritmética en `%eval(...)`:

```asm
%define SCREEN_W   640
%define PLAYER_W   16
%define MARGIN     8
%define MAX_X      %eval(SCREEN_W - PLAYER_W - MARGIN)
%define CENTER_X   %eval((SCREEN_W - PLAYER_W) / 2)
%define SQUARE(n)  %eval((n) * (n))          ; una definición con forma de función

%assign next_id 10                           ; un contador que solo existe al ensamblar
%assign next_id next_id + 1
%assign next_id next_id + 1

%ifdef DEBUG
%define SPEED 1
%else
%define SPEED 4
%endif

%if SPEED > 2 && defined(MAX_X)
%define FAST 1
%endif

_main:
    mov   R0, MAX_X
    mov   R1, CENTER_X
    mov   R2, SQUARE(12)
    mov   R3, next_id
    mov   R4, SPEED
    mov   R6, %eval(1.0 / 4)                 ; también funcionan los flotantes
    mov   R7, %eval(7 / 2)                   ; división entera
    mov   R8, %eval(7 / 2.0)                 ; un operando flotante da una operación flotante
%ifdef FAST
    iadd  R0, SPEED
%endif
```

(Es `examples/ch06-macros/demos/define.asm`, ligeramente acortado). El ensamblador
ve:

```sh
$ v32as -E -P demos/define.asm
...
_main:
    mov   R0, 616
    mov   R1, 312
    mov   R2, 144
    mov   R3, 12
    mov   R4, 4
    mov   R6, 0.25
    mov   R7, 3
    mov   R8, 3.5
    iadd  R0, 4
```

y con la línea de comandos eligiendo la otra rama:

```sh
$ v32as -E -P -DDEBUG demos/define.asm
...
    mov   R4, 1
...
```

(`R0` ya no va seguido de `iadd R0, 4`: `SPEED` vale 1 y `FAST` nunca se define).

Lo que conviene saber:

* **`%eval(...)` se sustituye por su valor** allí donde aparezca en una línea: en un
  operando, dentro de `[...]` o en el cuerpo de otro `%define`. Las expresiones son
  enteros de 32 bits y flotantes de 32 bits, con los operadores y la precedencia de C
  (`+ - * / % << >> & | ^ ~ ! && || ?:`, comparaciones), `defined(NAME)` y las
  funciones `int() float() abs() min() max() floor() ceil() round()`. Dividir dos
  enteros es una división entera, así que escribe `7/2.0` para obtener un resultado
  flotante. `floor()`, `ceil()` y `round()` devuelven **enteros** (`round` redondea las
  mitades alejándose de cero, y un argumento entero se devuelve sin cambios), así que
  `integer %eval(round(2.5 * 10))` no necesita `int()`; `float(round(x))` da la forma
  flotante.
* **`%assign NAME expr` calcula en ese momento**; `%define NAME expr` guardaría el texto
  y lo calcularía en cada uso. `%assign` es la herramienta adecuada para contadores que
  cambian mientras se lee el archivo (`%assign i i + 1` dentro de un `%rep`, ver más
  abajo).
* **El enlace tardío en acción**: en `demos/late.asm`

  ```asm
  %define COUNT   3
  %define LIMIT   COUNT          ; se guarda como el texto "COUNT"
  %xdefine FROZEN COUNT          ; se expande ahora: se guarda como "3"
  %undef  COUNT
  %define COUNT   5
  _main:
      mov   R0, LIMIT            ; LIMIT -> COUNT -> 5
      mov   R1, FROZEN           ; sigue siendo 3
  ```

  da `mov R0, 5` y `mov R1, 3`. `%xdefine` expande en la definición.
* **Un operando de memoria admite un número o `label + integer`, nunca una
  expresión**: `mov R0, [BASE + 3]` con `BASE` un número definido con `%define` es un
  error de sintaxis, pero `mov R0, [%eval(BASE + 3)]` está bien. Lo mismo vale para
  `iadd R0, 5 * 4`: usa `%eval`. Escribirás `%eval` muchas veces; es el precio de que
  el ensamblador no tenga expresiones.
* `%if` necesita un nombre definido: `%if FAST` cuando `FAST` nunca se ha definido da
  el error `unknown name 'FAST' in expression`. Usa `%ifdef FAST` o `%if defined(FAST)`.
* Un nombre dado con `-D` también avisa si el archivo lo vuelve a definir con
  `%define` (gana el archivo); `-D!NAME=VALUE` hace que gane la línea de comandos. Así
  es como `macros.asm` te deja elegir la velocidad: `%ifndef START_SPEED` /
  `%define START_SPEED 2` / `%endif`, y luego `v32as -DSTART_SPEED=4 ...` la sustituye
  sin ningún aviso.

> [!TIP]
> Pon cada número ajustable en un `%define` al principio del archivo, en MAYÚSCULAS, y
> deriva el resto con `%eval`. Así, cambiar el tamaño del jugador cambia a la vez los
> límites, las pruebas de colisión y las posiciones de aparición.

## Macros de sentencia

Un `%define` representa un fragmento de un operando. Una **macro de sentencia**
representa instrucciones enteras: se invoca como una instrucción y se expande en las
líneas de su cuerpo, con sus parámetros sustituidos por el texto de los argumentos.
`demos/macro.asm`:

```asm
%include <v32as.inc>

; Un valor por defecto, y una macro que escribe las mismas instrucciones cada vez:
%macro BOUND reg, lo=0, hi=255
    imax  reg, lo
    imin  reg, hi
%endmacro

; Pruebas de operandos: una macro, dos formas, y un mensaje de verdad para una llamada errónea.
%macro SETX x
  %ifreg x
    out   GPU_DrawingPointX, x
  %elifnum x
    mov   R0, x
    out   GPU_DrawingPointX, R0
  %else
    %error "SETX wants a register or a number"
  %endif
%endmacro

_main:
    BOUND R3
    BOUND R3, 8, 600
    BOUND R3, , 100
    SETX  R1
    SETX  320
```

```sh
$ v32as -E -P demos/macro.asm
...
_main:
    imax  R3, 0
    imin  R3, 255
    imax  R3, 8
    imin  R3, 600
    imax  R3, 0
    imin  R3, 100
    out   GPU_DrawingPointX, R1
    mov   R0, 320
    out   GPU_DrawingPointX, R0
...
```

Lo que hay que sacar de esto:

* **Los parámetros** tienen nombre (`reg`, `lo=0`); también funcionan `%1`, `%2` ... y
  `%0` (el número de argumentos). Un valor por defecto hace opcional un parámetro, y un
  argumento vacío toma el valor por defecto (`BOUND R3, , 100`). `%macro NAME 1-3` solo
  fija cuántos argumentos hay; un último parámetro `rest...` recoge todos los
  argumentos restantes.
* **Las pruebas de operandos** deciden qué se emite: `%ifreg`, `%ifnum`, `%ifstr`,
  `%iflabel`, `%ifport`, `%ifidn a, b`, `%ifempty`, cada una con una negación `n`
  (`%ifnreg`) y una forma `%elif...`. Este es el valor real de una macro frente a una
  rutina: **un nombre que se adapta a lo que le pasas**. `DRAW R1, R2` y `DRAW 320, 180`
  funcionan los dos porque la macro de `hw.inc` pregunta con `%ifreg` por cada
  argumento. Una rutina no podría hacer eso.
* **Los errores se señalan donde los cometiste.** Las macros de las bibliotecas
  incluidas comprueban sus operandos y usan `%error`:

  ```sh
  $ v32as -DBAD=1 demos/errors.asm          # la línea es   INC 5
  errors.asm:21: error: INC: the first operand must be a register
  errors.asm:21: note: in expansion of macro 'INC' (defined at .../lib/v32as.inc:21)
  $ v32as -DBAD=2 demos/errors.asm          # SETX GPU_Command: un puerto no es ninguna de las dos cosas
  errors.asm:23: error: SETX wants a register or a number
  errors.asm:23: note: in expansion of macro 'SETX' (defined at errors.asm:5)
  ```

  Sin la comprobación, `INC 5` se expandiría a `iadd 5, 1` y el mensaje de error
  hablaría de un error de sintaxis en algún punto en medio de una expansión.
* **Las listas de argumentos variables** usan `%rotate`: `%rep %0` / `push %1` /
  `%rotate 1` / `%endrep` recorre los argumentos. Eso es `PUSHALL` en `v32as.inc`:

  ```asm
  ; PUSHALL R1, R2, R3  y  POPALL R1, R2, R3  se expanden a (de demos/macro.asm):
      push  R1
      push  R2
      push  R3
      pop   R3
      pop   R2
      pop   R1
  ```

  (`POPALL` recibe la misma lista y desapila en orden inverso, así que la pareja
  siempre cuadra).
* **El nombre de una macro gana sobre una instrucción del mismo nombre.** v32as avisa
  cuando haces eso (`%pragma shadow NAME` lo silencia), así que nombra las macros en
  MAYÚSCULAS, como hace esta serie, y las instrucciones en minúsculas no darán lugar a
  ambigüedades. Los nombres de macro distinguen mayúsculas de minúsculas; `%imacro`
  crea una que no las distingue.
* **Una macro oculta los registros que usa.** `BOUND`, arriba, trabaja sobre cualquier
  registro que le des, pero `SETX 320` modifica R0 sin decir nada. Indícalo en un
  comentario, como hacen las macros de `hw.inc` ("Uses R0"): nada más se lo dirá al
  lector. Consulta la [convención de registros](04-assembly-essentials.es.md#una-convención-de-registros).

### Etiquetas dentro de una macro: %%name

Una macro que contiene un bucle o un salto necesita etiquetas, y una etiqueta solo se
puede definir una vez. `%%name` es una etiqueta privada de **una expansión**:

```asm
; Una etiqueta que pertenece a una sola expansión:
%macro WAIT_N reg, count
    mov   reg, count
%%again:
    wait
    isub  reg, 1
    jt    reg, %%again
%endmacro

    WAIT_N R2, 10
    WAIT_N R2, 20
```

```sh
$ v32as -E -P demos/macro.asm
...
    mov   R2, 10
__M6_again:
    wait
    isub  R2, 1
    jt    R2, __M6_again
    mov   R2, 20
__M7_again:
    wait
    isub  R2, 1
    jt    R2, __M7_again
...
```

Cada expansión recibe un número de serie (`__M6_`, `__M7_`), así que la misma macro se
puede usar cien veces. (`WAIT_N` es un juguete; la biblioteca tiene `WAIT_FRAMES n`).

## Etiquetas locales

Las rutinas de un juego repiten los mismos nombres de bucle: cada rutina tiene un
"loop", un "done". Nombrarlas a mano `_clear_row_loop`, `_clear_col_loop` es tedioso y
propenso a errores. Un nombre que empieza por punto, escrito después de una etiqueta
global, pertenece a esa etiqueta:

```asm
_clear_row:                     ; R0 = primera dirección, R1 = cantidad, R2 = valor
.loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, .loop
    ret

_clear_col:                     ; lo mismo, bajando por una columna de 640 palabras
.loop:                          ; otra vez el mismo nombre: pertenece a _clear_col
    mov   [R0], R2
    iadd  R0, 640
    isub  R1, 1
    jt    R1, .loop
    ret
```

```sh
$ v32as -E -P demos/local.asm
; local.asm: .local labels (a demo for -E -P)
_clear_row:                     ; R0 = first address, R1 = count, R2 = value
_clear_row__loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, _clear_row__loop
    ret
...
```

`.loop` no es más que `<última etiqueta global>__loop`. (`v32as -E --keep-locals` deja
`.loop` tal como está escrito; eso sirve para pasar la salida a `v32opt`,
[capítulo 5](05-build-pipeline.es.md#scripts-de-compilación-generados)). A una etiqueta local
solo se puede hacer referencia por su nombre corto desde dentro de su rutina; desde
otro sitio usa el nombre largo (`jmp _clear_row__loop`). Los flotantes no chocan: un
flotante necesita dígitos a ambos lados del punto (`0.5`). Los capítulos siguientes
usan `.labels` dentro de las rutinas y `_prefixed_names` para las etiquetas a las que
salta otro código.

## Repetición

`%rep count` ... `%endrep` repite su cuerpo en tiempo de ensamblado (hasta un millón de
veces); `%@` es el número de iteración, **contando desde 1**, y `%exitrep` sale antes.
El cuerpo puede contener instrucciones, líneas de datos, `%assign`, `%if` y llamadas a
macros. `demos/rep.asm`:

```asm
; 1. repetir instrucciones: poner a cero cuatro variables consecutivas sin bucle
_main:
    mov   R0, 0
%rep 4
    mov   [%@], R0              ; %@ es el número de iteración: 1, 2, 3, 4
%endrep

; 2. repetir datos: una tabla de cuadrados, calculada al ensamblar
_squares:
%assign i 0
%rep 8
    integer %eval(i * i)
%assign i i + 1
%endrep

; 3. salir antes
%assign n 1
%rep 100
%if n * n > 50
    %exitrep
%endif
%assign n n + 1
%endrep
    mov   R0, n                 ; el primer n cuyo cuadrado supera 50

; 4. una etiqueta privada (%%name) es nueva en cada iteración de un %rep
%rep 2
    mov   R1, 3
%%spin:
    isub  R1, 1
    jt    R1, %%spin
%endrep
```

```sh
$ v32as -E -P demos/rep.asm
...
_main:
    mov   R0, 0
    mov   [1], R0              ; %@ is the iteration number: 1, 2, 3, 4
    mov   [2], R0              ; ...
    mov   [3], R0
    mov   [4], R0
_squares:
    integer 0
    integer 1
    integer 4
    integer 9
    integer 16
    integer 25
    integer 36
    integer 49
    mov   R0, 8                 ; the first n whose square is above 50
    mov   R1, 3
__M21_spin:
    isub  R1, 1
    jt    R1, __M21_spin
    mov   R1, 3
__M22_spin:
    isub  R1, 1
    jt    R1, __M22_spin
```

(El comentario de las líneas `mov` desenrolladas se repite en la salida real; aquí está
acortado).

¿Cuándo es `%rep` la herramienta adecuada?

* **Tablas de consulta** (senos, cuadrados, una paleta): el programa contiene los
  números, y la tabla no cuesta tiempo de ejecución. El
  [capítulo 14](14-data-tilemaps-and-saves.es.md#tablas-generadas) construye así una
  tabla de senos.
* **Código desenrollado** donde un bucle necesitaría un registro contador y un
  puntero: `macros.asm` dibuja ocho muestras de color con ocho sentencias `FILL`
  generadas por un solo `%rep SWATCH_N`, cada una con su propia x calculada. El
  [capítulo 8](08-graphics.es.md#definir-muchas-regiones) define una cuadrícula de regiones
  de textura de la misma forma.
* No para grandes cantidades de código: `%rep 1000` de un cuerpo de 10 líneas son
  10.000 instrucciones de ROM *y* 10.000 ciclos cada vez que se ejecuta. Un bucle de
  verdad es pequeño e igual de rápido por elemento.

Una `%%label` en un `%rep` que está *fuera* de cualquier macro es nueva en cada
iteración, como en el caso 4. Dentro de una macro pertenece a la expansión de la
macro, así que un bucle en una macro que necesita una etiqueta por iteración escribe
`%%name_%@`.

## Las bibliotecas incluidas

v32as incluye dos bibliotecas de macros, que se encuentran con `%include <name>` sin
ninguna opción `-I` en un v32as instalado o descomprimido (consulta el
[capítulo 2](02-installing.es.md); desde una copia del código fuente añade `-I lib`).
Las dos empiezan con `%includeonce`, así que incluir una dos veces es inofensivo.

**`v32as.inc`** (`man v32as-inc`): `INC reg[, n]`, `DEC reg[, n]`, `ZERO reg, ...`,
`NEG reg`, `CLAMP reg, lo, hi`, `SWAP a, b` (usa la pila), `PUSHALL r, ...`,
`POPALL r, ...` y `WAIT_FRAMES [n]`. Todas comprueban que sus operandos son registros.
Ahorran escritura y hacen visible la intención: `CLAMP R0, 0, 616` es más claro que la
pareja `imax`/`imin` en la que se expande.

**`control.inc`** (`man v32as-control`): `IF reg` / `ELSE` / `ENDIF` y `WHILE reg` / `ENDWHILE`.
La condición es un registro que se compara con cero; una comparación se calcula antes en un
registro (`igt R0, 0` y luego `IF R0`). Se pueden anidar. `demos/control.asm`:

```asm
%include <control.inc>

_main:
    mov   R1, 3
    WHILE R1
        in    R0, INP_GamepadLeft
        igt   R0, 0
        IF    R0
            isub  R2, 1
        ELSE
            IF    R3
                iadd  R2, 1
            ENDIF
        ENDIF
        isub  R1, 1
    ENDWHILE
    ret
```

```sh
$ v32as -E -P demos/control.asm
...
_main:
    mov   R1, 3
__C1_top:
    jf    R1, __C1_end
        in    R0, INP_GamepadLeft
        igt   R0, 0
    jf    R0, __C2_else
            isub  R2, 1
    jmp   __C2_end
__C2_else:
    jf    R3, __C3_else
                iadd  R2, 1
__C3_else:
__C2_end:
        isub  R1, 1
    jmp   __C1_top
__C1_end:
    ret
```

Nada mágico: `jf`, `jmp` y etiquetas distintas para cada bloque. Cada `IF` / `WHILE`
abre un **contexto** (`%push if`), `ELSE` lo renombra (`%repl else`) y `ENDIF` /
`ENDWHILE` lo cierra (`%pop`). Un nombre escrito `%$else` es privado del contexto más
interno, que es como `IF` y `ENDIF`, dos macros distintas, se ponen de acuerdo en una
etiqueta. Ese es todo el mecanismo; puedes escribir tus propias macros estructuradas
(`REPEAT` / `UNTIL`, `SWITCH`) de la misma forma leyendo `control.inc`, que tiene 67
líneas. Un `ENDIF` desemparejado o que falta se señala:

```sh
$ v32as -DBAD=3 demos/errors.asm          # ENDIF sin ningún IF abierto
demos/errors.asm:26: error: ENDIF without a matching IF
demos/errors.asm:26: note: in expansion of macro 'ENDIF' (defined at .../lib/control.inc:38)
$ v32as -DBAD=4 demos/errors.asm          # IF que nunca se cierra
demos/errors.asm:31: error: unterminated %push context 'if' (no matching %pop before end of file)
```

> [!NOTE]
> `IF` genera `jf` + etiquetas, exactamente lo que escribirías tú. Cuesta los mismos ciclos
> que el código escrito a mano y nada de legibilidad. Lo que **no** hace es la comparación:
> `IF R0` compara un registro con cero. Para el bucle de la siguiente sección sigues
> escribiendo antes `ilt R0, N`. Es honesto, y mantiene visible el coste de cada línea.

## Una biblioteca de juego

Todos los programas de los capítulos 6 a 14 empiezan con las mismas tres líneas y
terminan con dos más:

```asm
%include "../lib/hw.inc"          ; primero: nombres y macros, sin código
...
%include "../lib/text.asm"        ; al final: rutinas
%include "../lib/draw.asm"
```

Los tres archivos están en [`examples/lib/`](examples/lib/README.es.md). Son una respuesta
desarrollada a una pregunta de diseño a la que se enfrenta todo programador de
ensamblador: **¿qué va en una macro y qué en una rutina?** Léelos junto a esta tabla.

| | Macro (`hw.inc`) | Rutina (`text.asm`, `draw.asm`) |
|---|---|---|
| Tamaño del código | se copia en cada uso | una vez |
| Coste por uso | exactamente el cuerpo | el cuerpo **más** `call`, `ret` y los `push` / `pop` que protegen los registros |
| Argumentos | texto: números, registros, nombres, cualquier mezcla; comprobados al ensamblar | registros, en un orden fijo |
| Cómo se llega | en cualquier sitio, sin necesitar registros | `call _name`, en un lugar fijo de la ROM |
| Ideal para | de 2 a 15 instrucciones: escrituras en puertos, una comparación | bucles, cualquier cosa de más de ~20 instrucciones, cualquier cosa que se llame desde muchos sitios |

### hw.inc: nombres y macros pequeñas

`hw.inc` no contiene **ningún código**. Empieza con `%includeonce` y luego define con
`%define` los tamaños de la pantalla y de la fuente (`SCREEN_W`, `CHAR_W`, `REGION_PIXEL`),
los colores (`COLOR_RED` = `0xFF0000FF`, `0xAABBGGRR`) y unas cuantas macros que son,
cada una, una secuencia corta de escrituras en puertos:

```asm
%macro DRAW 2
  %ifreg %1
    out   GPU_DrawingPointX, %1
  %else
    mov   R0, %1
    out   GPU_DrawingPointX, R0
  %endif
  ...                                      ; lo mismo para y
    out   GPU_Command, GPUCommand_DrawRegion
%endmacro
```

Para un registro, la macro escribe el puerto directamente; para un número, pasa por R0 (por
eso su cabecera dice "Uses R0 only when one is a number"). `out port, number` también se
ensamblaría, así que es una decisión de estilo de esta biblioteca; la técnica en la que hay
que fijarse es `%ifreg`: una macro, dos formas de operando, elegidas al ensamblar. Lo que ve
el ensamblador para `demos/lib.asm`:

```asm
%include "../../lib/hw.inc"

_main:
    SELECT_TEXTURE BIOS_TEXTURE
    SELECT_REGION  'A'
    DRAW  R1, R2
    DRAW  320, 180
    HELD  R3, INP_GamepadLeft
    DEFINE_REGION 1, 0, 0, 31, 31, 16, 16
```

```sh
$ v32as -E -P demos/lib.asm
...
_main:
    mov   R0, -1
    out   GPU_SelectedTexture, R0
    mov   R0, 'A'
    out   GPU_SelectedRegion, R0
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R2
    out   GPU_Command, GPUCommand_DrawRegion
    mov   R0, 320
    out   GPU_DrawingPointX, R0
    mov   R0, 180
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegion
    in    R3, INP_GamepadLeft
    igt   R3, 0
    mov   R0, 1
    out   GPU_SelectedRegion, R0
    ...
```

Medido con el propio listado del ensamblador (`-T`) y contando palabras: `DRAW R1, R2`
ocupa 4 palabras (3 instrucciones), `DRAW 320, 180` ocupa 8, `SELECT_TEXTURE 0` y `HELD`
3 cada una, `CLEAR COLOR_BLUE` 5, y `DEFINE_REGION` con sus siete valores 21 palabras y 14
ciclos. Una rutina que hiciera lo mismo con siete argumentos gastaría un `mov` por argumento
para ponerlos en registros *y* el `call`: más, no menos. Ese es el argumento a favor de las
macros: **para un puñado de escrituras en puertos, el coste de la llamada supera al
cuerpo**. Y la ROM es abundante: el programa de un cartucho puede ocupar 128 millones de
palabras.

Otras dos macros de ahí, `HELD` y `PRESSED` (capítulo [9](09-input.es.md)), son un `in` y una
comparación que dejan 0 o 1 en un registro:

```asm
%macro HELD 2
    in    %1, %2
    igt   %1, 0
%endmacro
```

### text.asm y draw.asm: rutinas

`text.asm` imprime cadenas y enteros con la fuente de la BIOS; `draw.asm` rellena
rectángulos. Las dos son rutinas porque contienen bucles y son grandes: `text.asm` se
ensambla en 106 palabras (medido), `draw.asm` en 32. A 100 palabras por uso como macro, diez
usos serían un kilobyte de ROM y, lo que es más importante, diez sitios donde corregir un
fallo. Cada rutina sigue la convención del capítulo 4: argumentos en R0, R1, R2 ..., el
resultado en R0, **todos los demás registros conservados** (cada rutina hace `push` de lo
que usa y `pop` antes de `ret`), y un comentario de cabecera que lo dice:

```asm
; _print_string: dibuja la cadena terminada en 0 de [R2], con la esquina superior izquierda en (R0, R1)
; devuelve R0 = la x justo después del último carácter
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; la textura de la BIOS contiene la fuente
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; el siguiente carácter
    jf    R3, _print_string_done        ; 0 termina la cadena
    out   GPU_SelectedRegion, R3        ; fuente de la BIOS: número de región = código del carácter
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; cada carácter mide 10 píxeles de ancho
    iadd  R2, 1                         ; siguiente palabra = siguiente carácter
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

(`_print_int`, que aparece completa en el archivo, separa un número en dígitos con
`idiv` / `imod` repetidos por 10, los apila y los desapila en orden de lectura: la pila los
invierte gratis). Merece la pena copiar la regla de la propia biblioteca: una rutina dice
qué **deja cambiado**. `text.asm` deja seleccionada la textura de la BIOS, `draw.asm` deja
la textura de la BIOS, la escala 1.0 y un color de multiplicación blanco. Si el llamador
dependía de un estado distinto, debe volver a establecerlo, que es justo por lo que
`macros.asm` termina su macro `FILL` sin preocuparse y los programas del capítulo 8 vuelven
a seleccionar su textura después de cada llamada de texto.

`draw.asm` es también un buen caso de estudio del patrón de macro delante de una rutina. La
rutina recibe cinco registros; la macro `FILL x, y, w, h, color` de `macros.asm` no es más
que cinco `mov` y un `call`, así que en el punto de llamada se pueden pasar números:

```asm
%macro FILL 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
%endmacro
```

Los argumentos que son registros no pueden ser de R0 a R4 (se cargan en orden, así que un
argumento en R0 se sobrescribe antes de usarse): otra cosa que hay que poner en el
comentario.

### Incluir al principio, incluir al final

La CPU empieza en la **primera palabra del programa**. `hw.inc` no emite ninguna palabra,
así que puede ir primero. `text.asm` está lleno de código; si se incluye antes de `_main`,
va primero en la ROM, y la CPU empieza a ejecutar `_print_string` con basura en los
registros. `demos/top.asm` hace exactamente eso (la inclusión está al revés);
`demos/end.asm` es el mismo programa con la inclusión al final:

```sh
$ v32as --symbols top.sym demos/top.asm -o top.vbin && grep _main top.sym
0x20000065,_main,F
$ v32as --symbols end.sym demos/end.asm -o end.vbin && grep _main end.sym
0x20000000,_main,F
```

`_main` debe estar en `0x20000000`, la primera palabra del cartucho. En `top.asm` está en
la palabra 0x65, detrás de la biblioteca; el programa ejecuta primero el código de la
biblioteca, nunca llega a `_main`, y el ejecutor oficial (`v32orun`) informa de
`STATUS HALT` en el fotograma 250: el cartucho se detuvo y no se dibujó nada. La cura no es
acordarse; es una convención:

* **Al principio**: nombres, `%define` y macros (no emiten nada): `hw.inc`, `v32as.inc`,
  `control.inc`.
* **Al final**: archivos con etiquetas e instrucciones: `text.asm`, `draw.asm`.
* Si hay que incluir una biblioteca en medio, empieza el programa con `jmp _main` (una
  instrucción) para que la primera palabra sea un salto por encima de ella.

`%include "file"` busca primero en el directorio del archivo que incluye, así que
`"../lib/hw.inc"` funciona desde `examples/ch06-macros/` sin ninguna opción;
`%include <name>` busca en los directorios `-I` y en el directorio de bibliotecas
instalado. `%includeonce` al principio de un archivo hace que un segundo `%include` de ese
archivo no haga nada, lo que importa cuando dos de tus propios archivos incluyen `hw.inc`.

## Juntándolo todo

[`examples/ch06-macros/macros.asm`](examples/ch06-macros/macros.asm) es un pequeño
programa interactivo construido con lo visto en este capítulo. Mueve el cuadrado con la
cruceta; mantén pulsado **A** para ir tres veces más rápido; **Start** sale del bucle.

```sh
$ cd examples/ch06-macros
$ v32as --build-scripts -o obj/macros.vbin macros.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=150 \
         --screenshot-file=shot-%d.png --input='Right@10-60,Down@20-50,A@70-100,Right@70-100' \
         bin/macros.v32
```

![el cuadrado, las ocho muestras de color y el contador de fotogramas](images/ch06-macros.png)

Lo que demuestra, en el orden del capítulo:

* **Constantes con aritmética**: `LIMIT_X` es `%eval(SCREEN_W - PLAYER_SIZE)`,
  `FAST_SPEED` es `%eval(START_SPEED * 3)`, y `START_SPEED` se puede fijar con
  `-DSTART_SPEED=4`.
* **Una macro de sentencia, usada dos veces**: `AXIS var, minus_port, plus_port, limit`
  mueve una variable según la velocidad de R2 hacia el botón pulsado y la limita. Su
  expansión para el eje x (la salida real de `-E -P`):

  ```asm
      mov   R0, [0x00]
      in    R1, INP_GamepadLeft
      igt   R1, 0
      jf    R1, __C3_else
          isub  R0, R2
  __C3_else:
      in    R1, INP_GamepadRight
      igt   R1, 0
      jf    R1, __C4_else
          iadd  R0, R2
  __C4_else:
      imax  R0, 0
      imin  R0, 616
      mov   [0x00], R0
  ```

  El cuerpo de la macro usaba `HELD`, `IF` / `ENDIF` y `CLAMP`; el preprocesador las
  expandió todas. `616` es `LIMIT_X` calculado; `[0x00]` es `PLAYER_X`.
* **`%rep` para desenrollar**: las ocho muestras son `%rep SWATCH_N` alrededor de un solo
  `FILL` con `%eval((%@ - 1) * SWATCH_W + 4)` para la x y `[_swatch_colors + %eval(%@ - 1)]`
  para el color, que se convierte en ocho bloques como `mov R4, [_swatch_colors + 3]`.
* **Un bucle estructurado**: el bucle de fotogramas es `WHILE R10` ... `ENDWHILE`, y
  **Start** pone R10 a cero con `ZERO R10`, lo que termina el bucle y cae en la pantalla de
  "detenido".
* **La organización de la biblioteca**: `hw.inc`, `v32as.inc` y `control.inc` al
  principio; `text.asm` y `draw.asm` al final.

Ejecútalo con la entrada de arriba: el cuadrado se desplaza hasta la zona del borde
derecho, el contador de fotogramas marca 151 en el fotograma 150 (el primer fotograma que
ejecuta el cartucho es el fotograma 0), y Start en el fotograma 170 muestra la pantalla de
detenido.

Algunas cosas que probar:

* Ejecuta `v32as -E -P macros.asm` y busca las etiquetas `__C1_top` ... `__C7_else`: el
  preprocesador está generando por ti cada rama de los bloques `IF` / `WHILE`.
* Añade una macro `BOUNCE` al estilo de `AXIS` que invierta una velocidad al chocar con una
  pared, usando `%ifnreg` para comprobar que su primer argumento es un registro.
* Escribe `REPEAT` / `UNTIL` al estilo de `control.inc` (un `%push repeat` que defina
  `%$top`).

---

← [5. El proceso de compilación](05-build-pipeline.es.md) · [Índice](README.es.md) · [7. Bucle de juego y temporización](07-game-loop-and-timing.es.md) →

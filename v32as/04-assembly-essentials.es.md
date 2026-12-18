[English](04-assembly-essentials.md) | **Español** | [Français](04-assembly-essentials.fr.md)

# 4. Lo esencial del ensamblador

Este capítulo es "el ensamblador justo y necesario para Vircon32": el puñado de ideas que usa el resto de la serie, cada una mostrada con un pequeño programa que puedes ejecutar y examinar. No es un curso completo de ensamblador ni enumera todas las instrucciones. Para cada instrucción hay una página en la [referencia del ensamblador](../asmref.es.md) (`#mov`, `#iadd`, `#jt`, ...), y los capítulos posteriores enseñan el resto a medida que lo necesitan.

Necesitas las herramientas del [capítulo 2](02-installing.es.md) e, idealmente, haber construido algo en el [capítulo 3](03-hello-world.es.md). Los programas de este capítulo están en [examples/ch04-essentials/](examples/ch04-essentials/); cada uno dibuja sus resultados en la pantalla, porque en esta máquina la pantalla es la única salida que tienes. Se probaron en `v32sim`.

## Contenido

- [Cómo es una línea](#cómo-es-una-línea)
- [Registros](#registros)
- [Enteros y flotantes](#enteros-y-flotantes)
- [Memoria: RAM, ROM y variables](#memoria-ram-rom-y-variables)
- [Directivas de datos](#directivas-de-datos)
- [Puertos: in y out](#puertos-in-y-out)
- [Decisiones y bucles](#decisiones-y-bucles)
- [Subrutinas y la pila](#subrutinas-y-la-pila)
- [Una convención de registros](#una-convención-de-registros)
- [Lo que este capítulo ha dejado fuera](#lo-que-este-capítulo-dejó-fuera)

Compila cualquier programa de este capítulo así (la misma receta que en el capítulo 3) y luego ejecuta `bin/NAME.v32`:

```sh
v32as --build-scripts -o obj/numbers.vbin numbers.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/numbers.v32 </dev/null
```

## Cómo es una línea

```asm
_label:                         ; una etiqueta, en la columna 0
    mov   R0, 0x10              ; MNEMÓNICO  operando, operando   ; un comentario
    out   GPU_Command, GPUCommand_ClearScreen
```

- Una línea contiene una **etiqueta** opcional, una **instrucción** o directiva de datos opcional y un **comentario** opcional (desde `;` hasta el final de la línea).
- **Las etiquetas** empiezan por un guion bajo (`_main`, `_draw_loop`) y terminan con dos puntos donde se definen. Una etiqueta representa una *dirección de palabra*: la dirección de lo que venga a continuación. Puedes usar una etiqueta antes de definirla (un salto hacia delante). El ensamblador rechaza una etiqueta sin guion bajo: `label 'main' must start with an underscore`.
- **Los mnemónicos** (`mov`, `iadd`) y los nombres de los registros no distinguen mayúsculas de minúsculas. Esta serie escribe los mnemónicos en minúsculas y los registros en mayúsculas, alineados en columnas.
- **Números**: decimales (`42`, `-7`), hexadecimales (`0x2A`), de coma flotante (`3.14`) y literales de carácter (`'A'`, que es el entero 65). **No escribas nunca un cero a la izquierda**: `0100` es el decimal 100 para el ensamblador oficial y el *octal* 64 para `v32as`, que avisa de cada número de ese tipo.
- **Los nombres** que defines con `%define` los sustituye el ensamblador antes de leer la línea: `%define SPEED 4`, y entonces `isub R5, SPEED` es `isub R5, 4`. Por convención, las constantes van en mayúsculas. No tienen tipo ni ocupan memoria.
- Una instrucción ocupa **una palabra, o dos** cuando tiene una constante (un *inmediato*): `mov R0, 5` son dos palabras, `mov R0, R1` es una. Una etiqueta usada como operando también es una constante: la dirección.

## Registros

La CPU tiene 16 registros generales, de `R0` a `R15`, cada uno de 32 bits. Son el único lugar donde se hace aritmética: no hay ninguna instrucción que sume un número a una variable en memoria. El patrón de casi todo el código ensamblador es *cargar en registros, calcular, volver a guardar*.

| Registro | Notas |
|---|---|
| `R0` a `R10` | de uso libre |
| `R11`, `R12`, `R13` (también `CR`, `SR`, `DR`) | los registros *contador*, de *origen* y de *destino* de las instrucciones de cadena `movs`, `sets` y `cmps`. Fuera de eso pueden contener cualquier cosa, pero esas tres instrucciones los usan y los modifican |
| `R14` (`BP`) | el puntero base: una convención para los marcos de pila; ninguna instrucción lo toca |
| `R15` (`SP`) | el **puntero de pila**, que usan `push`, `pop`, `call` y `ret`. No guardes nunca un valor propio en él |

Tras un reinicio, todos los registros valen 0, salvo `SP` y `BP`, que apuntan a la parte alta de la RAM. Un registro **no tiene tipo**: de eso trata la sección siguiente. La tabla completa está en [Registros de Vircon32](../asmref.es.md#registros-de-vircon32). Además de estos hay tres registros internos (el puntero de instrucción y otros dos) que no puedes nombrar, salvo en los trucos de código que se modifica a sí mismo del capítulo [16](16-advanced-features.es.md#código-que-se-parchea-a-sí-mismo).

Como hay pocos, *qué registro contiene qué* es una preocupación constante. Anótalo en comentarios, como hacen los programas de ejemplo (`R5 = x, R6 = y for the rest of the frame`).

## Enteros y flotantes

Un registro tiene 32 bits y no tiene ni idea de lo que significan. Lo decide la **instrucción**:

| | Enteros | Flotantes |
|---|---|---|
| sumar, restar | `iadd`, `isub` | `fadd`, `fsub` |
| multiplicar, dividir | `imul`, `idiv` | `fmul`, `fdiv` |
| resto | `imod` | `fmod` |
| comparar | `ieq ine igt ige ilt ile` | `feq fne fgt fge flt fle` |
| mínimo, máximo | `imin`, `imax` | `fmin`, `fmax` |
| cambiar de signo, valor absoluto | `isgn`, `iabs` | `fsgn`, `fabs` |
| convertir | `cif` (entero a flotante) | `cfi` (flotante a entero, **truncando**) |

Los enteros son de 32 bits con signo. Los flotantes son IEEE 754 de precisión simple. La mayoría de las instrucciones reciben un registro y otro registro o una constante: `iadd R0, R1`, `iadd R0, 5`. El primer registro es a la vez una entrada y el **resultado**: `iadd R0, R1` significa `R0 = R0 + R1`.

Ejecuta `numbers.asm` ([código fuente](examples/ch04-essentials/numbers.asm)) para ver la diferencia:

![resultados enteros y flotantes](images/ch04-numbers.png)

Línea a línea, lo que hace el programa y por qué la pantalla muestra lo que muestra:

```asm
    mov   R3, 7
    idiv  R3, 2                     ; división entera: 3, el resto se descarta
    mov   R3, -7
    idiv  R3, 2                     ; redondea hacia cero, no hacia abajo: -3
    mov   R3, 7
    imod  R3, 3                     ; el resto: 1

    mov   R3, 7.0                   ; el ensamblador escribe el patrón de bits de un flotante
    fdiv  R3, 2.0                   ; 3.5
    fmul  R3, 100.0                 ; 350.0
    cfi   R3                        ; convierte flotante a entero: 350 (para poder imprimirlo)

    mov   R3, 1.5                   ; R3 contiene los bits 0x3FC00000 ...
    ...                             ; ... y _print_int los muestra como entero: 1069547520
    mov   R3, 3
    fadd  R3, 1.0                   ; suma flotante aplicada al entero 3: 1065353216
```

Las reglas con las que debes quedarte:

- **Un flotante escrito en el código fuente lo convierte el ensamblador**: `mov R3, 7.0` pone el *patrón de bits* de 7.0 en `R3`. Un *inmediato* flotante en una instrucción flotante (`fdiv R3, 2.0`) también se convierte; un entero ahí se convierte en flotante (`fadd R0, 1` suma 1.0). Un número *hexadecimal* es siempre un patrón de bits en bruto, nunca se convierte.
- **Mezclarlos es silencioso.** El caso de 1.5 imprimió 1069547520, el entero que tiene los mismos 32 bits que 1.5. El `fadd` sobre el entero 3 imprimió 1065353216, que son los bits de 1.0: 3, visto como flotante, es tan pequeño que al sumarle 1.0 queda exactamente 1.0. Nadie se quejó. El ensamblador no puede saber qué querías decir; cuando un número parezca absurdo, sospecha de una mezcla de flotante y entero (capítulo [15](15-debugging.es.md#errores-habituales)).
- **Convierte a propósito**: `cif R0` convierte el entero de `R0` en el flotante con ese valor, `cfi R0` hace lo contrario y corta la parte fraccionaria (10 como flotante por 0.25 es 2.5, que pasa a ser 2).
- **Los puertos quieren el tipo correcto.** Los colores, las posiciones y los números de región son enteros; los puertos de escala y ángulo de la GPU y el volumen de la SPU son flotantes (`out GPU_DrawingScaleX, 2.0`).
- **La división por cero es un error, también con flotantes**: en esta máquina no existe el infinito. Protege los divisores (la CPU provoca `DivisionError`; consulta [Códigos de error de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu)).

La posición y la velocidad en un juego suelen ser de *coma fija* (un entero escalado por algún factor) o flotantes, según el juego; el capítulo [7](07-game-loop-and-timing.es.md) y el tutorial de Pong muestran ambas opciones.

## Memoria: RAM, ROM y variables

La memoria es una larga lista de palabras, cada una con una dirección. Las direcciones se dividen en cuatro rangos (el [mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)):

| Rango | Qué | Lectura | Escritura |
|---|---|---|---|
| `0x00000000`-`0x003FFFFF` | **RAM**, 4M palabras | sí | sí |
| `0x10000000`... | la BIOS | sí | **no** |
| `0x20000000`... | **tu cartucho**: el programa, las cadenas, las tablas | sí | **no** |
| `0x30000000`-`0x3003FFFF` | la tarjeta de memoria | sí | sí |

El `mov` de la CPU copia un valor entre un registro y la memoria. El operando de memoria se escribe entre **corchetes**, y hay cuatro formas:

```asm
    mov   R0, [0x10]            ; R0 = la palabra en la dirección 0x10          ([Imm])
    mov   R0, [R4]              ; R0 = la palabra en la dirección contenida en R4 ([Reg])
    mov   R0, [R4 + 2]          ; R0 = la palabra en R4 + 2                     ([Reg+Imm])
    mov   [0x10], R0            ; guarda R0 en la dirección 0x10
    mov   [R4], R0              ; guarda R0 en la dirección contenida en R4
    mov   [R4 + 2], R0          ; guarda R0 en R4 + 2
    mov   R0, 5                 ; sin corchetes: R0 = 5 (el VALOR, un inmediato)
    mov   R0, R1                ; R0 = R1
```

Sin corchetes, el operando *es* el valor; con corchetes es *la memoria en* esa dirección. Confundirlos (`mov R0, _table` da la dirección de la tabla, `mov R0, [_table]` su primera palabra) es el clásico primer error. Algunas restricciones, todas ellas consecuencia de que la instrucción solo tiene sitio para un operando de memoria y una constante:

- `mov` no puede copiar de memoria a memoria; pasa por un registro, o usa `movs` (más abajo).
- No puede guardar una constante directamente en memoria: `mov [VAR_X], 5` no está permitido. Carga antes la constante en un registro.
- El `+ offset` es un entero sin más, no una etiqueta, y **un operando constante no puede ser `NAME + 2`**: los nombres definidos con `%define` y los números no se suman dentro de los corchetes. Pon la base en un registro (`mov R4, VAR_COPY`) y usa `[R4 + 2]`.
- Un `[...]` a secas nunca accede a un puerto de E/S: los puertos tienen sus propias instrucciones.

### Las variables residen en la RAM

Una *variable* es una palabra de RAM que has decidido usar para algo. El ensamblador no tiene forma de declarar una: das tú mismo las direcciones, en un bloque de `%define` al principio del archivo, desde la dirección 0 hacia arriba:

```asm
%define VAR_COUNTER     0x00        ; cuenta fotogramas, se escribe en cada fotograma
%define VAR_SUM         0x01        ; la suma de la tabla, calculada una vez
%define VAR_COPY        0x10        ; una copia en RAM de la tabla (TABLE_SIZE palabras)
```

y luego las usas con corchetes: `mov R0, [VAR_COUNTER]`, `iadd R0, 1`, `mov [VAR_COUNTER], R0`. Esto es lo que hace `memory.asm`. Las razones de este esquema: la RAM se pone a cero al encender, así que una variable empieza en 0; la **pila reside en la parte alta de la RAM** (`SP` empieza en `0x003FFFFF`) y crece *hacia abajo*, así que las variables en direcciones bajas nunca le estorban; y un `%define` no cuesta nada en tiempo de ejecución. Pon un comentario por variable, y da a los arrays una base y un tamaño, como hacen `VAR_COPY` y `TABLE_SIZE`.

### La ROM es de solo lectura

El programa, y todas sus etiquetas, residen en el cartucho. **En el cartucho no se puede escribir.** Un `string`, una tabla `integer` o una tabla `float` son, por tanto, *datos constantes*. Intentar cambiarlos es un error en tiempo de ejecución:

```asm
_main:
    mov   R0, 99
    mov   [_value], R0          ; una etiqueta del programa es ROM: esta escritura es un error
    hlt
_value:
    integer 5
```

Ensamblado y ejecutado en v32sim (con `--console`, `-x`):

```text
[v32sim] system error 1 at IP=0x20000002
```

(código de salida 3). El error 1 es `InvalidMemoryWrite`; la CPU se detiene, y en una consola real la BIOS muestra una pantalla de error. El ensamblador no dijo nada: para él era una instrucción perfectamente válida. El capítulo [15](15-debugging.es.md#errores-de-cpu) muestra cómo interpretar estos errores.

Por tanto, los datos modificables necesitan la RAM, y los *valores iniciales* de las variables en RAM proceden o bien del código (hacer `mov` de una constante y guardarla al arrancar, como hacen los ejemplos) o bien de una tabla en ROM que **copias a la RAM** con `movs` (capítulo [14](14-data-tilemaps-and-saves.es.md#copiar-a-la-ram)):

```asm
    mov   SR, _table                ; origen: desde dónde copiar
    mov   DR, VAR_COPY              ; destino
    mov   CR, TABLE_SIZE            ; cuántas palabras
    movs                            ; las copia todas
```

`movs` es una única instrucción que copia `CR` palabras desde la dirección contenida en `SR` a la dirección contenida en `DR` (y deja los tres registros avanzados y descontados, así que vuelve a cargarlos antes de reutilizarlos). `sets`, en cambio, rellena la memoria con un valor; `cmps` compara. Un contador de 0 sigue moviendo una palabra, así que protege las copias de longitud cero.

La pantalla de `memory.asm`:

![variables en RAM y datos en ROM](images/ch04-memory.png)

`VAR_COUNTER` es el número de fotogramas en la RAM; `VAR_SUM` es 10+20+30+40+50, calculado una vez con un bucle sobre la tabla en ROM; las dos líneas *table[2]* muestran el elemento 2 de la tabla en ROM (30) y el de su copia en RAM, que el programa cambió a 1000. La última línea imprime la *dirección* de `_table`: 536871011 es `0x20000063`, una palabra situada 99 palabras dentro del cartucho, ya que primero va el código y después los datos. Que una etiqueta sea un número cualquiera que puedes imprimir y con el que puedes calcular, y que las direcciones cuenten palabras, merece la pena verlo una vez.

## Directivas de datos

Directivas que ponen datos en el programa (siempre de solo lectura, y siempre una palabra por elemento salvo que se indique otra cosa):

| Directiva | Ejemplo | Emite |
|---|---|---|
| `integer` | `integer 10, 20, -1, 0x1F` | una palabra por valor |
| `float` | `float 1.5, -0.25, 3` | una palabra por valor (`3` pasa a ser 3.0) |
| `string` | `string "Hi\n"` | **una palabra por carácter** y luego una palabra 0 |
| `pointer` | `pointer _a, _b` | una palabra por etiqueta: su dirección |
| `datafile` | `datafile "map.bin"` | las palabras de un archivo binario (capítulo [14](14-data-tilemaps-and-saves.es.md#archivos-binarios-con-datafile)) |

Las cadenas no son cadenas de C: cada carácter ocupa una palabra entera, y el 0 del final es como `_print_string` sabe que debe detenerse. Funcionan los escapes `\n`, `\t`, `\\`, `\"` y `\xHH`. No hay directivas `org`, de alineación ni de "reservar espacio". **El código y los datos comparten un mismo flujo**, y la CPU ejecuta lo que venga a continuación, así que pon los datos *después* del código y asegúrate de que la ejecución nunca caiga en ellos (termina los bucles con `jmp`, o con `hlt`). La tabla completa está en [Directivas de datos del ensamblador](../asmref.es.md#directivas-de-datos-del-ensamblador); el capítulo [14](14-data-tilemaps-and-saves.es.md#tablas-en-rom) construye tablas y mapas de tiles.

## Puertos: in y out

La CPU no dibuja, ni reproduce sonido, ni lee botones. Lo hacen otros chips, y la CPU se comunica con ellos a través de **puertos**: conectores numerados, cada uno perteneciente a un chip.

| Chip | Los puertos empiezan en | Ejemplos |
|---|---|---|
| tiempo | `0x000` | `TIM_FrameCounter`, `TIM_CycleCounter` |
| números aleatorios | `0x100` | `RNG_CurrentValue` |
| GPU | `0x200` | `GPU_Command`, `GPU_ClearColor`, `GPU_DrawingPointX` |
| SPU | `0x300` | `SPU_Command`, `SPU_ChannelVolume` |
| entrada | `0x400` | `INP_SelectedGamepad`, `INP_GamepadLeft` |
| cartucho, tarjeta de memoria | `0x500`, `0x600` | `CAR_Connected`, `MEM_Connected` |

Dos instrucciones los usan:

```asm
    out   GPU_DrawingPointX, R2     ; escribe R2 en el puerto
    out   GPU_ClearColor, 0xFF400000   ; ... o una constante
    in    R0, INP_GamepadButtonA    ; lee el puerto en R0
```

El puerto es *el nombre de un número* fijado en el programa: no puede venir de un registro. Algunos puertos son de solo escritura (`GPU_Command`: leerlo provoca `InvalidPortRead`), otros de solo lectura (`GPU_RemainingPixels`, `INP_Gamepad*`: escribirlos provoca `InvalidPortWrite`), y otros de ambos tipos. La mayoría funcionan como **estado más comando**: haces `out` de valores en varios puertos de estado y luego `out` del comando que los usa. Un dibujo consiste en: seleccionar una textura y una región, fijar la posición, ordenar `GPUCommand_DrawRegion`. Escribir en un puerto puede tener efectos secundarios. Leer también: `RNG_CurrentValue` produce un número aleatorio nuevo cada vez que lo lees.

`ports.asm` lee algunos puertos y los muestra; además cambia el color de borrado mientras A está pulsado (de nuevo, escribir y luego dar el comando):

![valores de los puertos con A pulsado](images/ch04-ports.png)

Esta captura se tomó con A pulsado durante 21 fotogramas (`--input='A@10-30,Left@40-49'`, captura en el fotograma 30): `INP_GamepadButtonA` lee **21**, no 1, un *número* de fotogramas pulsado, mientras que `INP_GamepadLeft`, que nunca se tocó, lee **-3600**. Al soltar el botón, el número pasa a ser negativo: en el fotograma 50, A lee -20 y Left (soltado en el fotograma 50) -1. Así que un botón pulsado es un número mayor que 0; `igt R0, 0` lo convierte en un 0 o un 1. `INP_GamepadConnected` es un simple 0 o 1. `TIM_FrameCounter` cuenta los fotogramas desde el encendido (incluido el logotipo de la BIOS, de ahí el 281). El capítulo [9](09-input.es.md#qué-devuelve-una-lectura) trata la entrada, y las [tablas de IOPorts](../asmref.es.md#distribución-de-los-ioports-de-vircon32) enumeran todos los puertos.

## Decisiones y bucles

No hay registro de indicadores (flags) ni `if`. Una decisión son dos instrucciones: una **comparación**, que deja 1 (verdadero) o 0 (falso) en un registro, y después un **salto condicional** según ese registro.

```asm
    mov   R0, R9
    igt   R0, R7                    ; R0 = 1 si R9 > R7, si no 0
    jf    R0, _not_taller           ; salta cuando la respuesta es "no"
    mov   R7, R9                    ; (la parte "entonces")
_not_taller:
```

- Las comparaciones (`ieq ine igt ige ilt ile`, y `feq ...` para flotantes) escriben 1 o 0 en su **primer registro**, destruyendo lo que contenía. Si todavía necesitas el valor, cópialo antes, como hace `mov R0, R9` arriba.
- `jt reg, label` salta si el registro no es cero ("verdadero"); `jf reg, label` salta si es cero. `jmp label` salta siempre. Los saltos usan una *dirección absoluta*, no un desplazamiento.
- Un `if` sin `else` es "comprobar, `jf` por encima del cuerpo". Un `if/else` es "comprobar, `jf` a la parte else; parte then; `jmp` al final; parte else; etiqueta final". Los compiladores (y las macros `IF`/`ELSE` del capítulo [6](06-preprocessor-and-macros.es.md)) generan exactamente esto.
- Nombra tus etiquetas según lo que hacen (`_not_taller`, `_colour_chosen`) para que el programa se lea como prosa. Todas las etiquetas son globales, así que reutilizar `_loop` en dos rutinas es un error ("duplicate label"); el capítulo [6](06-preprocessor-and-macros.es.md#etiquetas-locales) muestra las etiquetas `.local`, y los ejemplos anteponen a las etiquetas el nombre de su rutina.

Un **bucle** es una etiqueta, un cuerpo, una condición y un salto hacia atrás:

```asm
    mov   R6, 0                     ; R6 = número de barra
_bar_loop:
    ...                             ; el cuerpo
    iadd  R6, 1                     ; siguiente
    mov   R0, R6
    ilt   R0, BAR_COUNT             ; ¿queda más por hacer?
    jt    R0, _bar_loop             ; sí: otra vuelta
```

Dos formas habituales: contar hacia arriba y comparar (arriba), o **contar hacia abajo hasta cero** y comprobar el contador directamente, lo que ahorra la comparación (`isub R1, 1` y luego `jt R1, _loop`, como hace el bucle que suma la tabla en `memory.asm`). La misma forma sirve para recorrer un array: guarda un puntero en un registro, `mov R3, [R0]` para leer a través de él, `iadd R0, 1` para avanzarlo una palabra.

`decisions.asm` dibuja un gráfico de barras a partir de una tabla de diez alturas, usando tanto un `if` (`igt`/`jf`) para encontrar la más alta y colorear de rojo las barras que superan un límite, como un bucle sobre la tabla:

![un gráfico de barras dibujado por un bucle](images/ch04-decisions.png)

Su salida también dice "tallest bar: 200" y "bars taller than 100: 4", que puedes comprobar con la tabla del código fuente. (`imax R7, R9` hace el trabajo de "la más alta" en una sola instrucción; la forma larga está ahí para mostrar el `if`).

## Subrutinas y la pila

`call _label` salta a una rutina y recuerda de dónde venía; `ret` vuelve. ¿Cómo lo recuerda? En la **pila**: una región de la RAM, que crece hacia abajo desde el final, a la que apunta `SP`.

- `push R3` decrementa `SP` y luego guarda `R3` en `[SP]`. `pop R3` carga `R3` desde `[SP]` y luego incrementa `SP`.
- `call _label` es "apilar la dirección de la siguiente instrucción, saltar". `ret` es "desapilar una dirección en el puntero de instrucción".
- Así que la pila debe estar **equilibrada**: todo lo que una rutina apila, lo desapila, en **orden inverso**, antes de ejecutar `ret`. Si no, `ret` desapila algo que no es una dirección y el programa salta a ninguna parte. Es el fallo más común en el ensamblador escrito a mano.
- `push` solo admite un registro; para apilar una constante, primero muévela con `mov` a un registro.

`routines.asm` lo muestra todo en pantalla ([código fuente](examples/ch04-essentials/routines.asm)):

![call, ret y el puntero de pila](images/ch04-routines.png)

`_square` (R0 de entrada, R0 de salida) es una instrucción y un `ret`. `_sum_of_squares` llama a `_square` dos veces, así que necesita registros auxiliares, y toma prestados `R1` y `R2`:

```asm
_sum_of_squares:
    push  R1                        ; queremos R1 y R2 como auxiliares: guarda los del llamador
    push  R2
    mov   R1, R0                    ; R1 = n
    call  _square                   ; R0 = n*n
    mov   R2, R0                    ; R2 = n*n
    mov   R0, R1
    iadd  R0, 1                     ; R0 = n + 1
    call  _square                   ; R0 = (n+1)*(n+1)
    iadd  R0, R2
    pop   R2                        ; desapila en orden inverso a los push
    pop   R1
    ret
```

La tercera línea de la captura muestra `R5`, asignado una vez al arrancar, todavía en 77 después de ambas llamadas: ninguna rutina lo alteró. Las dos últimas líneas imprimen el propio `SP`: **4194288**, y luego 4194285 tras tres push. El puntero de pila bajó 3, uno por cada push. (`4194288` es `0x3FFFF0`. La consola reinicia `SP` a `0x003FFFFF`, la última palabra de la RAM, pero StandardBios ha usado un poco de la pila antes de ceder el control al cartucho, así que el número que ve tu programa al arrancar es unas palabras más bajo; no dependas de él).

Ese anidamiento funciona porque cada `call` apila su propia dirección de retorno encima de la anterior: `_sum_of_squares` vuelve al bucle principal *después* de que `_square` haya vuelto a ella, ya que la pila recuerda ambas en el orden correcto.

## Una convención de registros

Los registros los comparte todo el programa, así que cada rutina necesita una regla sobre cuáles puede cambiar. La regla es una *convención* que inventas y respetas: a la CPU le da igual. Esta serie usa una, en todas partes:

> **Argumentos en `R0`, `R1`, `R2`, ... en orden. El resultado en `R0`. Una rutina conserva todos los registros que no devuelve, mediante `push`/`pop`, salvo que su comentario de cabecera diga lo contrario.**

y cada rutina tiene un comentario de cabecera que dice qué recibe y qué devuelve:

```asm
; ---------------------------------------------------------------------------
; _sum_of_squares: n*n + (n+1)*(n+1)
;   entrada: R0 = n
;   salida:  R0 = la suma
;   modifica: nada más (R1 y R2 se guardan y se restauran)
; ---------------------------------------------------------------------------
```

¿Por qué esta convención? Porque la alternativa es peor. Si las rutinas pueden cambiar los registros libremente, cada llamador tiene que adivinar o guardar todo lo que le importa antes de cada llamada; si las rutinas conservan sus registros, un llamador puede mantener un valor en `R5` durante todo el fotograma y llamar a lo que quiera. El coste, un `push` y un `pop` por cada registro prestado, lo paga la rutina que lo toma prestado, y solo una vez por llamada. (Cuando una rutina es pequeña y crítica en velocidad, dilo en la cabecera y deja que modifique lo que quiera: "salvo que su comentario de cabecera diga lo contrario").

Notas sobre la convención:

- Una rutina que devuelve un valor en `R0` obviamente no conserva `R0`; una que recibe `R0` como argumento es libre de cambiarlo, como hace `_square`.
- Los argumentos más allá de `R0`-`R2` funcionan igual (`R3`, ...): `_fill_rect` recibe cinco, de `R0` a `R4`.
- No apiles ni desapiles `SP`, ni dejes nada apilado al llegar al `ret`.
- **Los compiladores de C usan una convención distinta**: argumentos en la pila y *ningún registro sobrevive a una llamada* (consulta [Convención de llamada](../asmref.es.md#convención-de-llamada)). Encaja mejor con el código compilado y peor con el código escrito a mano, por eso esta serie tiene la suya. El capítulo [16](16-advanced-features.es.md#mezclar-con-la-salida-de-un-compilador) muestra cómo llamar entre ambas.

Los archivos compartidos de `examples/lib/` siguen la convención: por ejemplo, `_print_string` está documentada como "R0 = x, R1 = y, R2 = dirección; la dibuja; R0 = x después de ella" y conserva todo lo demás.

## Lo que este capítulo dejó fuera

Lo suficiente para leer y escribir los programas de los próximos capítulos. Para el resto:

- todas las instrucciones, con sus formas de operandos, en el [juego de instrucciones](../asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-por-categorías) y las páginas de cada instrucción (`#mov`, `#lea`, `#shl`, `#sin`, ...);
- operaciones de bits (`and`, `or`, `xor`, `not`, `shl`, `bnot`), trigonometría (`sin`, `acos`, `atan2`), `lea` (calcula una dirección sin leer la memoria) y los conversores booleanos `cib`/`cfb`;
- el resto del lenguaje: etiquetas `.local`, `%macro`, `%if`, `%rep` y expresiones constantes ([capítulo 6](06-preprocessor-and-macros.es.md)); objetos y enlazado ([capítulo 16](16-advanced-features.es.md#archivos-objeto-y-el-enlazador));
- la propia máquina: el [mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32), el [modelo de fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma) y los [errores de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu).

Siguiente: cómo las piezas se convierten en un cartucho, en detalle: [el proceso de compilación](05-build-pipeline.es.md).

---

← [3. Hola, mundo](03-hello-world.es.md) · [Índice](README.es.md) · [5. El proceso de compilación](05-build-pipeline.es.md) →

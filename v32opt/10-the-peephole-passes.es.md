[English](10-the-peephole-passes.md) | **Español** | [Français](10-the-peephole-passes.fr.md)

# 10. Las pasadas de mirilla

> **Itinerario:** lector que conoce el ensamblador (y los lectores estudiante y con experiencia que siguen). Lee primero el [capítulo 9](09-reading-the-output.es.md): este capítulo usa sus herramientas (`-t`, `-d` y el modelo de costes) en cada página. Necesitas v32opt y v32as; las mediciones del final también usan v32c++, las herramientas oficiales de Vircon32 y v32sim.

`-O1` son diecisiete pasadas, y todas funcionan igual. Miran unas pocas instrucciones cada vez, a través de una pequeña «mirilla» (*peephole*), y reescriben una forma que reconocen como otra más corta que hace lo mismo. Ninguna necesita entender la función entera. Este capítulo las agrupa en cinco familias y muestra cada una en acción: sola, sobre un pequeño archivo hecho para ella; juntas, sobre el mismo archivo; y sobre programas reales. Termina con aquello más allá de lo cual una mirilla no puede ver, que es donde empiezan los capítulos 11 y 12.

## Contenido

- [Cómo se ejecuta `-O1`](#cómo-se-ejecuta--o1)
- [El archivo de laboratorio](#el-archivo-de-laboratorio)
- [Parejas y movimientos](#parejas-y-movimientos)
- [Reenvío y recargas](#reenvío-y-recargas)
- [Álgebra y reducción de fuerza](#álgebra-y-reducción-de-fuerza)
- [Saltos](#saltos)
- [Registros muertos y copias](#registros-muertos-y-copias)
- [Las pasadas juntas](#las-pasadas-juntas)
- [Lo que una mirilla no puede ver](#lo-que-una-mirilla-no-puede-ver-más-allá)
- [En programas reales](#en-programas-reales)
- [Resumen](#resumen)

## Cómo se ejecuta `-O1`

Una pasada de mirilla recorre el programa de arriba abajo y compara cada posición con sus formas. Una forma son unas pocas instrucciones vecinas (`ieq` y después `cib` sobre el mismo registro), y normalmente también una condición que la pasada tiene que comprobar: que nada en medio cambie el valor, o que un registro no se vuelva a leer nunca. La pasada reescribe las formas cuya condición se cumple y deja el resto como estaba.

`-O1` ejecuta sus diecisiete pasadas como una **ronda**, siempre en este orden:

| # | pasada | # | pasada |
|---|---|---|---|
| 1 | `peephole-compiler-myopia` | 10 | `peephole-immediate-prop` |
| 2 | `peephole-forwarding` | 11 | `peephole-jmp-chain` |
| 3 | `peephole-immediates` | 12 | `peephole-shifts` |
| 4 | `peephole-reduce` | 13 | `peephole-zero-test` |
| 5 | `peephole-algebra` | 14 | `peephole-copies` |
| 6 | `peephole-pairs` | 15 | `peephole-dead-regs` |
| 7 | `peephole-movs` | 16 | `peephole-abs` |
| 8 | `peephole-dead-stores` | 17 | `peephole-jumps` |
| 9 | `peephole-loads` | | |

Después repite la ronda hasta que una ronda no cambia nada (o se han ejecutado `-fmax-passes=N` rondas). El trabajo de una pasada a menudo crea una forma para otra posterior: una copia que `peephole-copies` deja de usar es una escritura muerta para `peephole-dead-regs`, que va después en la misma ronda. `-v` imprime cada ronda que hizo algo. El Pong en C necesitó dos rondas (119 cambios, y luego 1); el Pong en Lua, cuatro (1737, 47, 8, 1). (El orden está en el `main.c` de v32opt, y los programas en Lua reciben una decimoctava pasada, `peephole-lua-checks`, antes que las demás: [capítulo 8](08-your-language.es.md#lua-con-v32lua)).

## El archivo de laboratorio

[`examples/ch10-peephole/peephole.asm`](examples/ch10-peephole/peephole.asm) tiene una pequeña función para cada pasada, que contiene la forma que busca esa pasada, y un `main` que las llama una tras otra. Se ensambla (`v32as peephole.asm`), pero no hace nada útil al ejecutarse. [`onepass.sh`](examples/ch10-peephole/onepass.sh) ejecuta una sola pasada sobre él, por encima de `-O0`, e imprime el recuento de `-t` y cada función que cambió la pasada, tal como la escribió `-d`:

```sh
cd examples/ch10-peephole
sh onepass.sh peephole-pairs        # una pasada: v32opt peephole.asm -O0 -fpeephole-pairs -d
sh onepass.sh -O1                   # un nivel:   v32opt peephole.asm -O1 -d
```

`-d` se lee como en el [capítulo 9](09-reading-the-output.es.md#-d-cada-cambio-y-quién-lo-hizo): `; [DEBUG pass] old` es una línea que la pasada eliminó o sustituyó, una línea sangrada con cuatro espacios es una que escribió una pasada, y el resto no se tocó. `-d` quita los comentarios al final de las líneas que reescribe, así que los comentarios del archivo de laboratorio solo aparecen en las líneas sin tocar.

Cada salida de este capítulo es lo que imprimió v32opt `20261207-release`. Conviene saber dos cosas antes de leerlas:

- **Una pasada puede encontrar formas en otras funciones.** Varias pasadas se solapan: `peephole-algebra`, ejecutada sola, también hace el trabajo de `peephole-reduce`. La salida muestra cada función que cambió una pasada, no solo la que lleva su nombre.
- **Las funciones comparten registros.** v32opt sigue las llamadas ([más abajo](#registros-muertos-y-copias)), y `main` llama a las funciones seguidas, así que un registro que deja una función puede leerlo la siguiente. Eso conserva unas pocas instrucciones que de otro modo desaparecerían, y las salidas dicen dónde.

## Parejas y movimientos

Dos pasadas buscan instrucciones que deshacen, o repiten, la anterior.

**`peephole-pairs`** elimina una instrucción que una vecina hace inútil:

```
_pairs:                  ; peephole-pairs
  ieq R0, R1
; [DEBUG peephole-pairs] cib R0
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] push R3
; [DEBUG peephole-pairs] pop R3
  ret
```

`cib` convierte un valor en 0 o 1, y `ieq` ya dejó 0 o 1. Un `bnot` deshace el `bnot` anterior. Un `push` seguido de un `pop` del mismo registro deja tanto el registro como la pila donde estaban. El recuento fue `peephole-pairs:5`: `-t` cuenta instrucciones, no formas.

La pareja `push`/`pop` no tiene por qué ser contigua. v32lua guarda un valor en la pila alrededor de código que podría llamar a una función, y cuando ese código resulta ser un único `MOV`, la pareja se queda sin nada que proteger. Esto es del Pong en Lua con `-O1`:

```
    MOV   R1, [BP + 2] ; load 'player'
; [DEBUG peephole-pairs] PUSH R1
    MOV   R2, 0x3F800000 ; 1
; [DEBUG peephole-pairs] POP R1
```

El `MOV` entre ellas no cambia ni `R1` ni la pila, así que la pareja desaparece. En el Pong en Lua esta pasada eliminó 422 instrucciones, casi todas parejas de este tipo.

**`peephole-movs`** elimina un movimiento cuyo resultado ya contiene el destino:

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
  mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
  mov R0, R2
  ret
```

El segundo `mov R1, 100` repite el primero. Después de `mov R2, R3` los dos registros son iguales, así que `mov R3, R2` (el movimiento «espejo») no cambia nada. La repetición tampoco tiene por qué ser contigua, mientras nada en medio escriba el registro. Esto es de `itoa`, la función del SDK que convierte números en texto, tal como la compiló el compilador oficial dentro del Pong en C++:

```
  mov R0, 1073741824
  mov [BP-52], R0
; [DEBUG peephole-movs] mov R0, 1073741824
  mov R1, [BP+4]
```

El C era `int half_complement = 0x40000000; int half_complement_mod = 0x40000000 % base;`. El compilador cargó la constante una vez por cada sentencia. El almacenamiento intermedio lee `R0` pero no lo cambia, así que la segunda carga desaparece.

## Reenvío y recargas

Cuatro pasadas trabajan sobre la memoria. Un compilador que mantiene cada variable en memoria escribe un valor y lo vuelve a leer, a menudo en la línea siguiente. La lectura no hace falta mientras el valor siga en un registro.

**`peephole-forwarding`** sustituye la carga de una palabra recién almacenada por una copia del registro que la almacenó:

```
_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
    MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret
```

La pasada solo conserva lo que sabe a través de un almacenamiento en otra palabra cuando puede asegurar que las dos no pueden ser la misma: dos desplazamientos desde un mismo registro que no cambia, o dos direcciones constantes distintas (`mov [global_x], R1` / `mov [global_y], R2` / `mov R3, [global_x]` sigue leyendo `R1`).

Aquí `mov R2, R1` ocupa lo mismo que `mov R2, [BP-1]`, pero no lee memoria. La pasada además fue un paso más allá: el `mov R0, R2` posterior ahora lee `R1` directamente. Por sí solo eso no cambia el tamaño. Junto con las otras pasadas (más abajo) la copia en `R2` desaparece.

**`peephole-compiler-myopia`** es la misma idea cuando la carga vuelve al registro que almacenó la palabra:

```
_myopia:                 ; peephole-compiler-myopia
  mov [BP-2], R0
; [DEBUG peephole-compiler-myopia] mov R0, [BP-2]
  ret
```

`R0` sigue conteniendo la palabra, así que la recarga desaparece, con su inmediato: dos palabras y un ciclo. Su nombre (miopía del compilador) viene de cómo trabaja un compilador sencillo: compila cada sentencia como si no pudiera ver la anterior. Es la pasada más frecuente en el Pong en C++ compilado con el compilador oficial (35 aciertos).

**`peephole-loads`** se ocupa de dos cargas de la misma palabra:

```
_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
  iadd R1, R2
  mov R0, R1
  ret
```

La segunda carga se convierte en una copia de la primera, una palabra más corta (sin inmediato).

**`peephole-dead-stores`** elimina una escritura que se sobrescribe antes de que nada la lea:

```
_dead_stores:            ; peephole-dead-stores
; [DEBUG peephole-dead-stores] mov [BP-3], R1
  mov [BP-3], R2
  ret
```

El manual de v32opt la describe para la memoria, pero también lo hace con los registros. Ejecutada sola sobre el archivo de laboratorio, también cambió otras dos funciones:

```
_movs:                   ; peephole-movs
; [DEBUG peephole-dead-stores] mov R1, 100
  mov R1, 100           ; R1 already holds 100
...
_dead_regs:              ; peephole-dead-regs
  mov R1, R0            ; R1 is never read
; [DEBUG peephole-dead-stores] mov R2, 7
  mov R2, R0
```

El `mov R1, 100` repetido perdió esta vez su primera copia, no la segunda. En cualquier caso queda una instrucción. En el Pong en Lua esta pasada eliminó 55 instrucciones, por ejemplo el `MOV R0, BOXED_NIL` de v32lua, el valor de retorno por defecto de una función, cuando la función fija su propio valor antes de que nada lea `R0`.

Las cuatro pasadas se detienen ante las mismas cosas: una instrucción que podría escribir la palabra en medio (un almacenamiento a través de otro registro, que podría apuntar a ella, o un `CALL`), y una etiqueta, a la que un salto desde otro lugar podría llegar con otros valores ([más abajo](#lo-que-una-mirilla-no-puede-ver-más-allá)).

## Álgebra y reducción de fuerza

Seis pasadas simplifican la aritmética sobre un único registro.

**`peephole-algebra`** elimina instrucciones que no hacen nada, y convierte una multiplicación por 2 en una suma:

```
_algebra:                ; peephole-algebra
; [DEBUG peephole-algebra] mov R1, R1
; [DEBUG peephole-algebra] iadd R0, 0
; [DEBUG peephole-algebra] imul R0, 2
    IADD R0, R0
  ret


_reduce:                 ; peephole-reduce
; [DEBUG peephole-algebra] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-algebra] imul R2, 1
; [DEBUG peephole-algebra] idiv R3, 1
  iadd R0, R1
  ret
```

En Vircon32 cada instrucción tarda un ciclo, así que `iadd R0, R0` no es más rápida que `imul R0, 2`; es más pequeña, porque no tiene inmediato. Como muestra la segunda función, `peephole-algebra` por sí sola también hace todo el trabajo de `peephole-reduce`.

**`peephole-reduce`** es la pasada de «reducción de fuerza»: multiplicaciones y divisiones por 0, 1 y 2.

```
_reduce:                 ; peephole-reduce
; [DEBUG peephole-reduce] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-reduce] imul R2, 1
; [DEBUG peephole-reduce] idiv R3, 1
  iadd R0, R1
  ret
```

(También cambió el `imul R0, 2` de `_algebra` por `IADD R0, R0`). Las versiones de coma flotante solo reciben las reglas exactas: `FMUL R, 1.0` desaparece, `FMUL R, 0.0` se queda, porque infinito por cero no es cero. En el Pong en C++ se disparó dos veces, ambas en `itoa`: `2 * half_complement_mod` y `2 * (half_complement / base)`.

**`peephole-shifts`** hace lo mismo con los desplazamientos:

```
_shifts:                 ; peephole-shifts
; [DEBUG peephole-shifts] shl R0, 0
; [DEBUG peephole-shifts] shl R1, 1
    IADD R1, R1
  iadd R0, R1
  ret
```

**`peephole-immediates`** combina sumas y restas de constantes sobre el mismo registro:

```
_immediates:             ; peephole-immediates
; [DEBUG peephole-immediates] iadd R0, 5
    IADD R0, 2
; [DEBUG peephole-immediates] isub R0, 3
; [DEBUG peephole-immediates] iadd R1, 10
; [DEBUG peephole-immediates] isub R1, 10
  ret
```

+5 −3 es +2, y +10 −10 es nada, así que ambas instrucciones desaparecen.

**`peephole-immediate-prop`** pliega un `MOV` constante en la aritmética que le sigue:

```
_immediate_prop:         ; peephole-immediate-prop
; [DEBUG peephole-immediate-prop] mov R0, 10
    MOV R0, 15
; [DEBUG peephole-immediate-prop] iadd R0, 5
  ret
```

Ejecutada sola, también hizo el trabajo de `peephole-immediates` y eliminó `iadd R0, 0`, `imul R2, 1` e `idiv R3, 1` (`peephole-immediate-prop:7`). Nunca hace más grande una instrucción. Un plegado cuyo resultado no cabría en 32 bits se deja como está, y `mov R1, 42` / `iadd R2, R1` no se convierte en `iadd R2, 42`, porque eso añade un inmediato al `iadd` y no ahorra nada a menos que el `mov` pueda desaparecer. Ese caso le corresponde a `peephole-copies` ([más abajo](#registros-muertos-y-copias)), que comprueba que sí puede.

**`peephole-abs`** reconoce un valor absoluto escrito por el camino largo, como una comparación, una bifurcación y una negación, y sustituye las tres por `iabs`:

```
_abs:                    ; peephole-abs
  mov R0, R1
; [DEBUG peephole-abs] ilt R0, 0
; [DEBUG peephole-abs] jf R0, _abs_done
; [DEBUG peephole-abs] isgn R1
    IABS R1
  mov R0, R1
  ret
```

Esto es en lo que se convierte `if (x < 0) x = -x;`. Además de dos instrucciones, elimina una bifurcación y la etiqueta, así que las pasadas que se detienen en las etiquetas ahora pueden ver a través de ese punto. El 0 o 1 de la comparación en `R0` ya no se genera, así que la pasada demuestra primero que `R0` no se lee después. También se reconoce la misma forma sobre una variable que sigue en memoria (carga, comparación, bifurcación, carga, negación, almacenamiento). Hay dos formas que no: un `if`/`else` que calcula los dos casos por separado, y la versión de coma flotante, porque negar difiere de `fabs` en −0,0 y en los NaN.

## Saltos

Tres pasadas trabajan con saltos. Dos de ellas solo necesitan las etiquetas; la tercera necesita saber qué registros se leen después.

**`peephole-jumps`** hace cuatro limpiezas, tres de ellas aquí:

```
_jumps:                  ; peephole-jumps
; [DEBUG peephole-jumps] jt R0, _jumps_test
    JF R0, _jumps_end
; [DEBUG peephole-jumps] jmp _jumps_end
_jumps_test:
  mov R0, 1
; [DEBUG peephole-jumps] jmp _jumps_end
; [DEBUG peephole-jumps] DEAD CODE ELIMINATED
; [DEBUG peephole-jumps] mov R0, 2
_jumps_end:
  ret
```

- **Un salto condicional por encima de un salto** (`jt R0, A` / `jmp B` / `A:`) se convierte en un único salto condicional en sentido contrario (`jf R0, B`). Es la forma que toma cada `if` en la salida del compilador oficial.
- **Un salto a la línea siguiente**: el segundo `jmp _jumps_end` aterriza donde la ejecución iría de todos modos. Lo mismo vale cuando entre el salto y su destino solo hay etiquetas, comentarios o líneas en blanco.
- **Código inalcanzable**: después de un `jmp` incondicional, nada llega a `mov R0, 2` antes de la siguiente etiqueta, así que desaparece. `-d` marca el tramo con `DEAD CODE ELIMINATED`.

La cuarta limpieza es un `jt`/`jf` a la línea siguiente. En la salida `-O1` del Pong en C++, el `if (!value) goto digits_stored;` de `itoa` muestra exactamente la primera regla:

```
  bnot R0
; [DEBUG peephole-jumps] jf R0, __if_1647_end
    JT R0, __label_1667_digits_stored
; [DEBUG peephole-jumps] jmp __label_1667_digits_stored
__if_1647_end:
```

**`peephole-jmp-chain`** envía un salto directamente al final de una cadena de saltos:

```
_jmp_chain:              ; peephole-jmp-chain
; [DEBUG peephole-jmp-chain] jt R0, _chain_1
    JT R0, _chain_end
  mov R0, 0
  ret
_chain_1:
; [DEBUG peephole-jmp-chain] jmp _chain_2
_chain_2:
; [DEBUG peephole-jmp-chain] jmp _chain_end
_chain_end:
  mov R0, 1
  ret
```

`jt R0, _chain_1` llegaba a `_chain_1` solo para saltar dos veces más, así que ahora va a `_chain_end`. Eso ahorra dos ciclos cada vez que se toma el salto. Los dos saltos del medio pueden entonces desaparecer, porque ningún otro código salta a `_chain_1` ni a `_chain_2`, y la instrucción anterior a cada uno de ellos nunca cae hacia abajo (un `ret`, y luego el salto que se elimina). Un salto al que todavía se pudiera llegar se queda, y v32opt lo mantiene funcionando. Una cadena que vuelve sobre sí misma (`L: jmp L`) se deja como está.

La cadena del laboratorio es lo bastante corta como para que `peephole-jumps` sola también elimine esos dos saltos: cada uno va a la línea siguiente. Una cadena real suele estar dispersa, como en la salida de v32lua, donde cada función se salta con un salto a su etiqueta `_skip` y los saltos se suceden (`peephole-jmp-chain:4` en el Pong en Lua).

**`peephole-zero-test`** sabe que `jt` y `jf` ya comparan un registro con cero:

```
_zero_test:              ; peephole-zero-test
; [DEBUG peephole-zero-test] mov R1, R0
; [DEBUG peephole-zero-test] ieq R1, 0
; [DEBUG peephole-zero-test] jt R1, _zero_test_is_zero
    JF    R0, _zero_test_is_zero
  mov R0, 1
  ret
_zero_test_is_zero:
  mov R0, 2
  ret
```

«Copia `R0`, pregunta si la copia es cero, salta si lo es» es «salta si `R0` es falso». El original dejaba 0 o 1 en `R1` y el código nuevo no, así que la pasada demuestra primero que `R1` no se vuelve a leer nunca a ninguno de los dos lados del salto. Para eso sigue los saltos y mira dentro de las funciones llamadas, y todo lo que no puede seguir cuenta como una lectura. Solo comparaciones enteras: `FEQ` trata −0,0 como cero, y `jf` comprueba los bits.

La misma forma en el Pong en C (el mismo `itoa`, de la copia de `string.h` que viene con v32cc) es `value == 0x80000000`, hecha como un `xor` y una comprobación de cero:

```
  xor R0, 0x80000000
; [DEBUG peephole-zero-test] ieq R0, 0
; [DEBUG peephole-zero-test] jf R0, .if_73_end
    JT    R0, .if_73_end
```

v32lua escribe esta forma a menudo (el manual de v32opt menciona sus búsquedas en tablas en línea), y es la cuarta pasada más frecuente del Pong en Lua (111).

## Registros muertos y copias

Las dos últimas pasadas limpian lo que dejan las demás, y lo que deja la promoción a registros de `-O2` ([capítulo 12](12-registers-instead-of-memory.es.md)). Son las únicas pasadas de `-O1` que miran más allá de unas pocas líneas: para decidir si un registro se vuelve a leer, siguen todos los caminos desde ese punto, a través de los saltos y dentro de las funciones llamadas. Todo lo que no pueden seguir (un salto a una dirección guardada en un registro, los registros `R11` a `R15`) cuenta como lectura. `R0` cuenta como leído en cada `ret`, porque es el valor de retorno, salvo que las pistas digan que la función no devuelve nada (v32cc escribe `;@fn F returns=0` en una función `void`). Un registro que un llamador lee después de la llamada también cuenta.

**`peephole-dead-regs`** elimina una instrucción cuyo único efecto es escribir un registro que nunca se lee:

```
_dead_regs:              ; peephole-dead-regs
; [DEBUG peephole-dead-regs] mov R1, R0
; [DEBUG peephole-dead-regs] mov R2, 7
  mov R2, R0
  iadd R0, R2
  ret
```

`R1` no se vuelve a leer en ningún sitio, y `R2` se escribe de nuevo antes de leerse. Ejecutada sola sobre el archivo de laboratorio, la pasada también se llevó los dos `bnot R2` de `_pairs`, el primer `mov R1, 100` de `_movs` y el `imul R2, 1` de `_reduce`. Lo que no se llevó es igual de instructivo:

```
_reduce:                 ; peephole-reduce
  imul R1, 0            ; x * 0 es 0
; [DEBUG peephole-dead-regs] imul R2, 1
  idiv R3, 1            ; x / 1 es x
  iadd R0, R1
  ret
```

`imul R1, 0` se queda porque `iadd R0, R1` lo lee. `idiv R3, 1` se queda porque una división nunca es candidata: una división entre un registro que podría valer cero lanza un error, y la pasada solo elimina instrucciones que no pueden hacerlo. Y en `_movs`, el segundo `mov R1, 100` se queda porque main llama a continuación a `_algebra`, y su `mov R1, R1` lee `R1`. Ahí está en acción la nota de «los registros se comparten» del [archivo de laboratorio](#el-archivo-de-laboratorio).

**`peephole-copies`** elimina las copias que quedan después de mover un valor a un registro para trabajar con él:

```
_copies:                 ; peephole-copies
; [DEBUG peephole-copies] mov R1, R0
; [DEBUG peephole-copies] iadd R1, 1
    iadd R0, 1
; [DEBUG peephole-copies] mov R0, R1
; [DEBUG peephole-copies] mov R2, 5
; [DEBUG peephole-copies] imul R0, R2
    imul R0, 5
  ret
```

Tres reescrituras, sobre código lineal (sin etiqueta, salto ni llamada en medio):

- **Copiar, trabajar y copiar de vuelta** (`mov R1, R0` / `iadd R1, 1` / `mov R0, R1`): el trabajo se hace sobre el propio `R0` y las dos copias desaparecen, siempre que `R1` no se lea después.
- **Una copia leída en lugar del original:** después de `mov Rt, Rs`, las lecturas posteriores de `Rt` leen `Rs`, y la copia desaparece si `Rt` queda muerto. En `_dead_regs`, `mov R2, R0` / `iadd R0, R2` se convirtió en `iadd R0, R0`. En `_movs`, el movimiento simétrico se convirtió en `mov R3, R3`, que `peephole-algebra` elimina cuando se ejecutan las dos.
- **Una constante leída en lugar de su registro:** `mov R2, 5` / `imul R0, R2` se convirtió en `imul R0, 5`. Eso le cuesta a `imul` un inmediato y ahorra el `mov` entero, así que solo se hace cuando el `mov` desaparece. Eso significa como mucho dos lecturas, todas en formas que admiten un inmediato, y el registro muerto después de la última. Las constantes de coma flotante también se tratan, comprobando que el número significa lo mismo en la instrucción de coma flotante que en el registro.

`peephole-copies` es la pasada más frecuente en todos los programas compilados que se miden en este capítulo: 40 aciertos en el Pong de C, 89 en el Pong de C++, 147 en el Pong de Lua.

## Las pasadas juntas

`sh onepass.sh -O1` ejecuta las diecisiete. El archivo de laboratorio pasa de 111 instrucciones y 65 inmediatos a 75 y 41 (recuentos de `v32as -c -T`, como en el [capítulo 9](09-reading-the-output.es.md#el-modelo-de-costes)), con `total:43`: 42 cambios en la primera ronda y uno en la segunda, donde `peephole-dead-stores` elimina un `mov` que `peephole-abs` dejó sobrescrito. Tres funciones muestran cómo las pasadas se pasan el trabajo unas a otras:

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
; [DEBUG peephole-copies] mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
; [DEBUG peephole-copies] mov R0, R2
    mov R0, R3
  ret

_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret

_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
; [DEBUG peephole-copies] iadd R1, R2
    iadd R1, R1
  mov R0, R1
  ret
```

En `_forwarding`, la carga se convirtió en una copia (`peephole-forwarding`), el `mov R0` se redirigió para saltársela y `peephole-dead-regs` eliminó después la copia que nadie leía: de tres instrucciones y dos inmediatos a dos y uno. En `_loads`, `MOV R2, R1` sobrevive, porque la siguiente función a la que llama main, `_dead_stores`, guarda `R2`.

La misma cadena se da en código real. Estas son unas pocas líneas de `itoa` en el Pong de C++, tal como las escribió el compilador oficial y tal como las dejó `-O1`:

```
  mov [BP-54], R0                       mov [BP-54], R0
  mov R0, [BP-54]                     ; [DEBUG peephole-compiler-myopia] mov R0, [BP-54]
  mov R1, [BP+4]                      ; [DEBUG peephole-loads] mov R1, [BP+4]
  imod R0, R1                         ; [DEBUG peephole-copies] MOV R1, R2
  mov [BP-55], R0                     ; [DEBUG peephole-copies] imod R0, R1
                                          imod R0, R2
                                        mov [BP-55], R0
```

El C es `digit_value = sum_remainders % base`. `R0` todavía contenía `sum_remainders` (`peephole-compiler-myopia`). `R2` todavía contenía `base`, cargado unas líneas antes para `value % base`, así que la carga se convirtió en `MOV R1, R2` (`peephole-loads`). Después `peephole-copies` hizo que `imod` leyera `R2` y eliminó la copia. Cinco instrucciones y cuatro inmediatos se convirtieron en tres y dos.

## Lo que una mirilla no puede ver más allá

Una etiqueta es un muro. Se puede llegar a una etiqueta desde cualquier salto que la nombre, con cualquier valor en los registros. Una pasada de mirilla solo ve las líneas que tiene delante, no desde dónde más llega el programa, así que no lleva un hecho más allá de una etiqueta. La última función del archivo de laboratorio es `_myopia` con una etiqueta entre el guardado y la carga, y un bucle que salta de vuelta a ella:

```
_label_between:         ; la forma de _myopia, con una etiqueta en medio
  mov [BP-2], R0
_label_between_again:   ; un salto desde cualquier sitio puede llegar aquí
  mov R0, [BP-2]        ; así que esta recarga se queda
  isub R0, 1
  mov [BP-2], R0
  jt R0, _label_between_again
  ret
```

`-O1` lo deja todo tal cual. Aquí la recarga es de hecho redundante en los dos caminos que llegan a la etiqueta: la primera llegada acaba de guardar `R0`, y el salto del bucle también acaba de guardar `R0`. Ver eso exige mirar a la vez todos los caminos que llegan a la etiqueta, lo que necesita el grafo de flujo de control de la función ([capítulo 11](11-whole-function-analysis.es.md)). Mejor aún, la palabra `[BP-2]` podría vivir en un registro durante todo el bucle, de modo que no haya nada que guardar ni recargar. Eso es lo que hacen las pasadas de promoción del [capítulo 12](12-registers-instead-of-memory.es.md), para funciones organizadas como las organiza un compilador.

`CALL` es el otro muro. Una función llamada puede cambiar cualquier posición de memoria, así que las pasadas de memoria olvidan lo que sabían. Qué registros puede cambiar una llamada depende de la convención de llamada ([capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador)). Las dos pasadas de vida de registros miran en cambio dentro de la función llamada.

## En programas reales

`-t` para los tres Pong del capítulo 8, cada uno compilado sin el optimizador y pasado a `v32opt -O1` (el Pong de C con v32cc `-O1`, el Pong de C++ con el compilador oficial, el Pong de Lua con v32lua y `-L lua`):

| pasada | Pong de C | Pong de C++ | Pong de Lua |
|---|---|---|---|
| `peephole-pairs` | | | 422 |
| `peephole-movs` | 20 | 43 | 40 |
| `peephole-compiler-myopia` | 20 | 35 | 7 |
| `peephole-forwarding` | | 11 | 38 |
| `peephole-loads` | 6 | 14 | |
| `peephole-dead-stores` | 4 | 5 | 55 |
| `peephole-algebra` | 9 | | |
| `peephole-reduce` | | 2 | |
| `peephole-shifts` | | | 12 |
| `peephole-immediates` | | 20 | 1 |
| `peephole-immediate-prop` | | | 2 |
| `peephole-jumps` | 5 | 10 | 816 |
| `peephole-jmp-chain` | 3 | 3 | 4 |
| `peephole-zero-test` | 10 | 2 | 111 |
| `peephole-dead-regs` | 3 | 7 | 71 |
| `peephole-copies` | 40 | 89 | 147 |
| `peephole-lua-checks` | | | 67 |
| **total** | **120** | **241** | **1793** |
| instrucciones | 2667 → 2575 | 4148 → 3978 | 11121 → 10187 |
| inmediatos | 1806 → 1735 | 2340 → 2229 | 5896 → 5585 |

Cada compilador deja su propio tipo de desperdicio. El compilador oficial escribe las recargas y las cargas repetidas propias de un compilador que ve una sentencia cada vez. v32cc ya evita la mayoría (aquí se le pidieron pistas, así que su salida es la que recomienda el capítulo 8), y lo que le queda a `-O1` son sobre todo copias. v32lua escribe parejas de volcado (*spill*), pruebas con cero y saltos alrededor de cada función, y las pasadas de Lua son las que más trabajo tienen.

(`peephole-abs` no encontró nada en estos tres juegos). Los recuentos no son instrucciones eliminadas. Una reescritura cuenta sin eliminar nada (`imul R0, 2` → `iadd R0, R0`), y una misma línea puede contarla más de una pasada. El Pong de C++ perdió 170 instrucciones con 241 recuentos. El Pong de Lua perdió 934 con 1793: su recuento de 816 en `peephole-jumps` es muy superior a los saltos que muestra `-d` (92 líneas), así que lee el recuento de esa pasada como trabajo hecho, no como líneas ahorradas.

Lo que vale `-O1` en tiempo, para el Pong de C++ con el compilador oficial (`levels.sh` del [capítulo 5](05-choosing-a-level.es.md), entrada `A@10-12,Down@20-40`, fotogramas 261 a 2000):

| Pong de C++, `compile` oficial | tamaño | ciclos por fotograma, media / máximo | firma |
|---|---|---|---|
| sin optimizar | 26400 bytes | 3706 / 4303 | 1100798144 |
| `-O1` | 25268 bytes | 3581 / 4165 | 1100798144 |
| `-O3` ([capítulo 8](08-your-language.es.md#c-con-v32c)) | 21264 bytes | 2402 / 2979 | 1100798144 |

`-O1` ahorra un 4 % del tamaño y un 3 % del tiempo, con el mismo juego fotograma a fotograma. Es lo típico: las pasadas de mirilla son seguras y baratas, pero no pueden eliminar el mayor coste del código compilado, que es que cada variable vive en memoria. Los capítulos 11 a 13 tratan de las pasadas que sí pueden.

## Resumen

- `-O1` son diecisiete pasadas locales ejecutadas como una ronda, en un orden fijo, que se repite hasta que una ronda no cambia nada.
- **Parejas y movimientos** (`pairs`, `movs`): instrucciones que deshacen o repiten a su vecina, también con código no relacionado entre ellas.
- **Reenvío y recargas** (`forwarding`, `compiler-myopia`, `loads`, `dead-stores`): memoria que se vuelve a leer mientras el valor sigue en un registro, y escrituras que nadie lee. Las detienen las etiquetas y las llamadas.
- **Álgebra y reducción de fuerza** (`algebra`, `reduce`, `shifts`, `immediates`, `immediate-prop`, `abs`): aritmética que no hace nada o que se puede hacer con menos palabras. Solo reglas exactas para coma flotante.
- **Saltos** (`jumps`, `jmp-chain`, `zero-test`): saltos sobre saltos, saltos a la línea siguiente, código inalcanzable, cadenas y comparaciones con cero que `jt`/`jf` ya hacen.
- **Registros muertos y copias** (`dead-regs`, `copies`): escrituras que nadie lee y copias que nadie necesita, demostradas siguiendo cada camino y cada llamada.
- Las pasadas se alimentan unas a otras, y `-t` cuenta trabajo, no instrucciones ahorradas.

| Quieres | Haz |
|---|---|
| una pasada sola | `v32opt IN.asm -O0 -fpeephole-NAME -d -o OUT.asm` (o `sh onepass.sh peephole-NAME IN.asm`) |
| `-O1` sin una pasada | `v32opt IN.asm -O1 -fno-peephole-NAME` |
| las rondas y sus recuentos | `v32opt IN.asm -O1 -v -o /dev/null` |
| una sola ronda | `-fmax-passes=1` |
| lo que hizo cada pasada, en totales | `v32opt IN.asm -O1 -t -o /dev/null` |

Anterior: [Leer la salida](09-reading-the-output.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Análisis de función completa](11-whole-function-analysis.es.md)

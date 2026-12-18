[English](19-debugging-optimized-code.md) | **Español** | [Français](19-debugging-optimized-code.fr.md)

# 19. Depurar código optimizado

> **Itinerario:** programador con experiencia. Lee primero el [capítulo 12](12-registers-instead-of-memory.es.md), y el [capítulo 7](../v32sim/07-source-level-debugging.es.md) de la serie de v32sim para las órdenes del depurador. Necesitas v32cc, v32opt, v32as, `packrom` y v32sim.

Depura la compilación sin optimizar cuando puedas. A veces no se puede: el error solo aparece en la optimizada, o la no optimizada es demasiado lenta para llegar a él. Este capítulo trata de lo que v32opt conserva para el depurador, de lo que vale esa información después de que el código se haya reorganizado y de cómo comprobarla.

## Contenido

- [El programa](#el-programa)
- [Qué pasa a través del optimizador](#qué-pasa-a-través-del-optimizador)
- [Comprobar los registros](#comprobar-los-registros)
- [La misma sesión en las dos compilaciones](#la-misma-sesión-en-las-dos-compilaciones)
- [Líneas que han desaparecido](#líneas-que-han-desaparecido)
- [Código del compilador oficial](#código-del-compilador-oficial)
- [El grafo de flujo de control](#el-grafo-de-flujo-de-control)
- [Cuando el depurador no basta](#cuando-el-depurador-no-basta)

## El programa

[`score.c`](examples/ch19-debug/score.c) tiene lo que hace interesante depurar código optimizado: una función pequeña que se expandirá en línea, un bucle que se desenrollará en parte y otro que se desenrollará por completo.

```c
int weight( int value )                  // línea 5
{
    return value * 3 + 1;                // línea 7
}

int tally( int bonus )
{
    int total = bonus;
    for( int i = 0; i < 16; i++ )        // línea 13
    {
        total += weight( hits[ i ] );    // línea 15
    }
    return total;                        // línea 17
}
```

Compílalo con `-g` para la información de depuración, y con `-O1` para las [pistas](08-your-language.es.md#c-con-v32cc-y-su--o1). El `Make.sh` generado construye el cartucho sin optimizar y el gemelo optimizado, ambos con archivos de depuración:

```sh
v32cc -O1 -g score.c -o obj/score.asm --rom-xml obj/score.xml
./Make.sh
```

[`check.sh`](examples/ch19-debug/check.sh) hace esto, ejecuta todo lo que se muestra más abajo y lo compara con [`expected.txt`](examples/ch19-debug/expected.txt).

## Qué pasa a través del optimizador

El compilador escribe comentarios en el ensamblador, y v32opt los arrastra consigo ([las reglas completas](https://github.com/wedge1020/v32opt/blob/main/doc/srcmarks.md)):

| Marcador | Dice | Qué hace v32opt con él |
|---|---|---|
| `;@src FILE:LINE` | las instrucciones de debajo vienen de esta línea | lo mueve con ellas; las copias conservan la línea de su original |
| `;@var NAME loc=...` | dónde vive una variable | lo reescribe cuando la variable se mueve a un registro |
| `;@scope {` ... `}` | dónde es visible una variable | lo mantiene alrededor de su código |
| `;@home FROM TO` | a partir de aquí el valor está en otro sitio | lo escribe él mismo, en cada movimiento |

`-g` conserva los marcadores de código fuente, y es el valor por defecto cuando la entrada tiene alguno. `-g0` (o `--strip-src`) los elimina.

Este es el principio de `tally` después de `-O3`, con la parte del medio recortada:

```asm
;@home BP-1 R5
;@home BP-2 R4
;@var bonus loc=BP+2 type=int
;@var total loc=R5 type=int
;@src score.c:12
  mov R0, [BP+2]
    mov R5, R0
;@scope {
;@var i loc=R4 type=int
;@src score.c:13
    MOV R4, 2
;@home R4 optimized-out
.v32opt_unroll_1:
    ...
.v32opt_loop_1:
;@src score.c:15
    mov R1, [R4]
  mov [SP], R1
;@src score.c:7
    imul R1, 3
    iadd R1, 1
;@src score.c:15
    iadd R5, R1
```

Léelo como el relato del optimizador sobre lo que hizo:

- `total` pasó de `[BP-1]` a `R5`, y su registro lo dice.
- `i` pasó a `R4`, y después dejó de existir. `R4` se puso a 2, la dirección de `hits[0]`: la pasada de [integración del índice](13-inlining-and-loops.es.md#el-contador-es-la-dirección-loop-index) convirtió el contador en un puntero. El registro ya no contiene ningún valor de `i`, así que el registro de la variable termina con `;@home R4 optimized-out`.
- Las dos instrucciones de `weight`, pegadas dentro del bucle, siguen diciendo `score.c:7`.

> [!NOTE]
> La línea `;@home R4 optimized-out` se escribe a partir de `20261205-dev`. Antes, un depurador mostraba la dirección como valor de `i`.

## Comprobar los registros

Dos opciones verifican, después de que se hayan ejecutado todas las pasadas, que los marcadores siguen teniendo sentido. Añádelas al compilar:

```sh
$ v32opt obj/score.asm -O3 -o var/scoreOpt.asm --check-src --check-vars
$ echo $?
0
```

`--check-src` comprueba que cada instrucción tiene una línea de código fuente, y que esa línea pertenece a la función en la que está, o a una función que podría haberse expandido en línea ahí. `--check-vars` comprueba que ningún registro de variable apunta todavía a una posición de pila que el código dejó de usar, y que los ámbitos están equilibrados. Cualquiera de las dos termina con estado de salida 3 y nombra el problema. Un marcador cambiado a mano a una línea que no puede ser correcta muestra cómo se ve eso:

```text
$ v32opt var/wrong.asm -O0 --check-src -o var/x.asm
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov R0, [BP-1]
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov [BP-3], R0
...
v32opt: --check-src: 17 problem(s) with the source markers
```

Estas comprobaciones tratan de la coherencia de los registros. No pueden decir si un valor mostrado es el correcto. Si una variable del gemelo parece incorrecta, compárala con la compilación sin optimizar antes de creértelo.

## La misma sesión en las dos compilaciones

[`sessions/walk.cmd`](examples/ch19-debug/sessions/walk.cmd) se detiene en el bucle, echa un vistazo, avanza paso a paso y ejecuta hasta el final de la función:

```text
break score.c:15
continue
locals
step
step
step
step
unbreak 0
until score.c:17
locals total
finish
quit
```

Ejecútalo con `v32sim -q -L C bin/score.v32 < sessions/walk.cmd`, y otra vez con `bin/scoreOpt.v32`. La compilación sin optimizar:

```text
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, BP-1)
i = 0    (int, BP-2)
[step] score.c:5 in weight: int weight( int value )
[step] score.c:7 in weight:     return value * 3 + 1;
[step] score.c:8 in weight: }
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, BP-1)
```

El gemelo:

```text
[breakpoint] triggered on 0x20000011 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, R5)
i = <optimized out>    (int, -, optimized-out)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, R5)
```

La respuesta es la misma. El camino hasta ella, no:

- **`total` está en un registro**, y el depurador lo sigue. **`i` ha desaparecido**, y el depurador lo dice.
- **Un paso no entra en `weight`.** Ya no hay ninguna llamada. El paso va a la línea 7 *en tally*: `bt` no mostraría ningún marco para `weight`, y `value` no existe.
- **Las líneas 7 y 15 se alternan.** Una línea de código fuente está ahora en varios sitios, con instrucciones de otra línea entre medias.
- **Un punto de ruptura se detiene menos a menudo.** `break score.c:15` pone una sola dirección, la primera instrucción de la primera copia. El bucle se desenrolló cuatro veces, así que el gemelo se detiene ahí una vez cada cuatro vueltas. Para ver cada vuelta, pon un punto de ruptura por dirección en cada copia, o avanza paso a paso.

> [!TIP]
> Las variables globales viven en la RAM en todos los niveles y nunca son `<optimized out>`. Cuando necesitas ver un valor en el gemelo, una global que lo contenga es la forma más segura. Escribirlo en una global `volatile` obliga al compilador y a v32opt a ser honestos sobre cuándo se escribe ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#accesos-volátiles)).

## Líneas que han desaparecido

`reset()` borra cuatro palabras con un bucle de cuatro vueltas, que `-O3` desenrolla por completo. [`sessions/lines.cmd`](examples/ch19-debug/sessions/lines.cmd) pide un punto de ruptura en el `for` (línea 22) y en la asignación (línea 23). En el gemelo:

```text
[break] line 22 has no code; using line 23
[break] 0x20000051 (score.c:23 in reset)
[break] 0x20000051 (score.c:23 in reset)
[breakpoint] triggered on 0x20000051 (score.c:23 in reset)
result = 0    (int, @0x00000001)
hits = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}    (int[16], @0x00000002)
k = <optimized out>    (int, -, optimized-out)
```

La prueba y el avance del bucle ya no existen, así que la línea 22 no tiene instrucciones, y v32sim mueve el punto de ruptura a la siguiente línea que sí las tiene. El contador `k` nunca llega a un registro ni a la pila.

## Código del compilador oficial

El `compile -g` oficial no escribe marcadores en el ensamblador. Escribe un archivo aparte con números de línea, que v32opt no lee, así que las líneas se perderían en la primera pasada. `v32srcmark.py`, un script que viene con v32opt, convierte ese archivo en marcadores:

```sh
compile score.c -o score.asm -g
v32srcmark.py score.asm
v32opt score.asm -O3 -o scoreOpt.asm
v32as -g scoreOpt.asm -o scoreOpt.vbin
```

El programa optimizado se detiene y avanza entonces por líneas, como el de v32cc:

```text
[breakpoint] triggered on 0x2000001C (score.c:15 in tally)
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
```

Líneas, y solo líneas: el compilador oficial no registra nada sobre las variables, así que no hay `locals`. Ejecuta `v32srcmark.py` sobre la salida del compilador antes de que nada más la toque.

## El grafo de flujo de control

Cuando las líneas saltan de un lado a otro, una imagen de los bloques ayuda. `--dot` escribe el grafo de flujo de control de v32opt en formato de Graphviz ([capítulo 11](11-whole-function-analysis.es.md#--dot-dibujar-el-grafo)), y [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) recorta de él una función:

```sh
sh ../ch11-wholefn/fngraph.sh obj/score.asm tally -O3
```

Para `tally`, la entrada tiene 7 bloques y 7 aristas. Después de `-O3` tiene 12 bloques y 15 aristas, que se leen así:

```mermaid
flowchart TD
    A["entrada: total en R5, dirección en R4"] --> B{"¿quedan 4 o más?"}
    B -->|sí| C["bucle, cuatro copias del cuerpo"]
    C -->|"quedan 4 o más"| C
    C --> D{"¿queda alguna?"}
    B -->|no| D
    D -->|sí| E["bucle, una copia"]
    E -->|"queda alguna"| E
    E --> F["devolver total"]
    D -->|no| F
```

Esa es la forma de todo bucle parcialmente desenrollado. La imagen de arriba está simplificada a mano: en el grafo real, cada copia del cuerpo es un bloque propio.

## Cuando el depurador no basta

- **Encuentra la pasada.** Si el gemelo está mal, el método del [capítulo 7](07-when-something-breaks.es.md) encuentra el nivel, la pasada y el cambio concreto, sin leer una sola línea de código optimizado.
- **Marca los cambios.** `-d` escribe un comentario en cada cambio, con la pasada que lo hizo y lo que había antes ([capítulo 9](09-reading-the-output.es.md#-d-cada-cambio-y-quién-lo-hizo)).
- **Avanza instrucción a instrucción.** En el modo `asm`, v32sim muestra exactamente lo que se ejecuta. Con el `.asm` optimizado abierto al lado, no hay nada oculto.

---

Anterior: [Ajuste, perfiles y pruebas de rendimiento](18-tuning-profiles-and-benchmarks.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Dentro de v32opt](20-inside-v32opt.es.md)

[English](14-the-optimizer-as-a-lab-partner.md) | **Español** | [Français](14-the-optimizer-as-a-lab-partner.fr.md)

# 14. El optimizador como compañero de laboratorio

> **Itinerario:** estudiante (y el profesor). Lee primero los [capítulos 9](09-reading-the-output.es.md) y [10](10-the-peephole-passes.es.md). Necesitas v32opt, v32as, `packrom` y v32sim. Ningún compilador: todo lo de aquí es ensamblador escrito a mano.

La forma más rápida de aprender lo que hace una instrucción es decir qué va a pasar y después comprobarlo. v32opt es un buen compañero para eso. Hace afirmaciones pequeñas y concretas sobre tu código, las hace de una en una si se lo pides y nunca se cansa de que se lo vuelvas a preguntar. También es un compañero con límites, y descubrirlos enseña tanto como verlo trabajar.

Este capítulo es un método de tres pasos, **predecir, ejecutar, explicar**, aplicado a un programa. Al final superas al optimizador a mano y compruebas que no has hecho trampa. El [siguiente capítulo](15-labs.es.md) es una serie de ejercicios que usan los mismos dos scripts.

## Contenido

- [Predecir, ejecutar, explicar](#predecir-ejecutar-explicar)
- [El banco de pruebas](#el-banco-de-pruebas)
- [Una pasada cada vez](#una-pasada-cada-vez)
- [Un cambio cada vez](#un-cambio-cada-vez)
- [Contar lo que has ahorrado](#contar-lo-que-has-ahorrado)
- [Superar al optimizador](#superar-al-optimizador)
- [Cuando tu mejora está mal](#cuando-tu-mejora-está-mal)
- [Notas para profesores](#notas-para-profesores)
- [Resumen](#resumen)

## Predecir, ejecutar, explicar

1. **Predecir.** Antes de ejecutar nada, apunta lo que esperas: qué líneas van a cambiar, en qué, y cuántos ciclos ahorra eso. «Será más rápido» no es una predicción. «`iadd R3, 0` desaparece y el programa tarda 7 ciclos menos» sí lo es.
2. **Ejecutar.** Deja que v32opt lo haga y que v32sim cuente.
3. **Explicar.** Cada diferencia entre lo uno y lo otro es la parte interesante. Si v32opt cambió algo que no esperabas, busca la razón por la que se le permite. Si dejó algo que esperabas que cambiara, busca la razón por la que no puede, o convéncete de que simplemente no busca eso.

El tercer paso tiene tres respuestas posibles, y conviene decir a cuál te refieres:

| v32opt conservó una instrucción porque | Ejemplo | Quién podría eliminarla |
|---|---|---|
| eliminarla cambiaría el programa | una carga de una palabra que una llamada puede haber escrito | nadie |
| no puede demostrar que eliminarla sea seguro | una carga después de un guardado a través de un puntero | tú, si sabes más que él |
| ninguna pasada busca eso | `mov R2, readings` dentro de un bucle que nunca lo cambia | tú, o una versión futura |

## El banco de pruebas

El programa de este capítulo es [`examples/ch14-partner/partner.asm`](examples/ch14-partner/partner.asm). Hace siete lecturas, `i * 5 + 1`, y suma el doble de cada una:

```asm
__function_fill:                ; readings[i] = i * 5 + 1, para i = 0..6
  mov R1, 0
  mov R2, readings
_fill_loop:
  mov R3, R1
  imul R3, 5
  mov R4, R3
  iadd R4, 1
  mov [R2], R4
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 7
  jt R0, _fill_loop
  mov [howmany], R1
  ret

__function_total:               ; la suma de 2*readings[i] para las siete
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
  imul R3, 2
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

Un **programa de laboratorio** es un archivo de ensamblador completo que guarda sus resultados en la RAM a partir de la dirección `0x1000` y termina en `hlt`. Un comentario dice cuáles deben ser los resultados:

```asm
; expect: 224 7
```

[`lab.sh`](examples/ch14-partner/lab.sh) compila un archivo así, lo ejecuta en v32sim, compara las palabras de `0x1000` con la línea `expect` y cuenta dos cosas: los **ciclos** (las instrucciones que ejecutó el cartucho, desde la primera hasta el `hlt`) y las **palabras** del programa. Con opciones de v32opt después del nombre del archivo, primero lo optimiza:

```sh
$ cd examples/ch14-partner
$ sh lab.sh partner.asm
partner, as written: results ok, 157 cycles, 58 words
$ sh lab.sh partner.asm -O1
partner, -O1: results ok, 150 cycles, 55 words
$ sh lab.sh partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
```

El `results ok` importa tanto como los números. Un programa más rápido con la respuesta equivocada no es una mejora, y el script termina con estado 1 cuando las palabras no coinciden.

> [!NOTE]
> v32sim necesita una BIOS. Si no encuentra la tuya, define `V32BIOS` con un `StandardBios.v32` ([capítulo 2 de v32sim](../v32sim/02-installing.es.md)). Los scripts la pasan.

## Una pasada cada vez

Empieza por la pregunta más pequeña: ¿qué le hace **una** pasada a este programa? Toma `peephole-reduce`, la pasada para multiplicaciones y divisiones por 0, 1 y 2 ([capítulo 10](10-the-peephole-passes.es.md#álgebra-y-reducción-de-fuerza)).

**Predecir.** `partner.asm` tiene una instrucción de ese tipo, `imul R3, 2`, en el segundo bucle. Debería convertirse en `iadd R3, R3`. Las dos son una instrucción, así que los ciclos no deberían moverse; el programa debería quedar una palabra más pequeño, porque desaparece el inmediato `2`. `imul R3, 5` no está en la lista.

**Ejecutar.** El [`onepass.sh` del capítulo 10](examples/ch10-peephole/onepass.sh) ejecuta una sola pasada sobre cualquier archivo:

```sh
$ sh ../ch10-peephole/onepass.sh peephole-reduce partner.asm
peephole-reduce:1
total:1
__function_total:               ; the sum of 2*readings[i] over the seven
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
; [DEBUG peephole-reduce] imul R3, 2
    IADD R3, R3
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

**Explicar.** Un cambio, el que se predijo. Ahora prueba la pasada vecina y vuelve a predecir antes de seguir leyendo: ¿qué hace `peephole-algebra`, que «elimina instrucciones que no hacen nada»?

```sh
$ sh ../ch10-peephole/onepass.sh peephole-algebra partner.asm
peephole-algebra:2
total:2
...
; [DEBUG peephole-algebra] iadd R3, 0
; [DEBUG peephole-algebra] imul R3, 2
    IADD R3, R3
...
```

Dos cambios, no uno. `peephole-algebra` también convierte una multiplicación por 2 en una suma; las pasadas se solapan. Una predicción que falló de esta forma vale más que una que acertó: corrige la imagen que tenías de la pasada, y esa imagen la habías sacado de su nombre.

## Un cambio cada vez

Un nivel completo hace muchos cambios, y la salida solo muestra dónde acabaron. `--trigger-max=N` hace que v32opt se detenga después de sus primeros N cambios (el [capítulo 7](07-when-something-breaks.es.md#de-la-pasada-al-cambio-concreto) lo usó para cazar un error). Ejecútalo con 1, luego con 2, luego con 3, comparando cada salida con la anterior, y verás trabajar al optimizador. [`steps.sh`](examples/ch14-partner/steps.sh) hace exactamente eso:

```sh
$ sh steps.sh partner.asm -O3
partner.asm -O3: 3 change(s)

---- change 1 of 3: peephole-reduce
@@ -49,3 +49,3 @@
   iadd R3, 0
-  imul R3, 2
+    IADD R3, R3
   iadd R0, R3

---- change 2 of 3: peephole-algebra
@@ -48,3 +48,2 @@
   mov R3, [R2]
-  iadd R3, 0
     IADD R3, R3

---- change 3 of 3: omit-frame-pointers
@@ -14,4 +14,2 @@
 __function_main:
-  push BP
-  mov BP, SP
   call __function_fill
@@ -20,4 +18,2 @@
 _main_end:
-  mov SP, BP
-  pop BP
   ret
```

Fíjate en los cambios 1 y 2. El `imul` está **debajo** del `iadd R3, 0` en el archivo, y se cambió primero. Los cambios se numeran en el orden en que v32opt los hace: ejecuta una pasada sobre todo el programa, luego la siguiente, en el [orden de la ronda](10-the-peephole-passes.es.md#cómo-se-ejecuta--o1), y `peephole-reduce` (4.ª) se ejecuta antes que `peephole-algebra` (5.ª). Solo dentro de una misma pasada siguen los números el archivo de arriba abajo.

Con `-q`, `steps.sh` muestra solo la pasada de cada cambio. Esa es la lista que hay que predecir:

```sh
$ sh steps.sh -q partner.asm -O3
change 1: peephole-reduce
change 2: peephole-algebra
change 3: omit-frame-pointers
```

Tres cosas que conviene saber al contar cambios:

- **Un cambio es una decisión, no una línea.** `omit-frame-pointers` eliminó cuatro instrucciones en un solo cambio. `promote-regs` mueve una variable a un registro y reescribe cada línea que la usa, también como un solo cambio ([capítulo 7](07-when-something-breaks.es.md#de-la-pasada-al-cambio-concreto)).
- **`-t` cuenta de otra forma.** Para la misma ejecución, `v32opt partner.asm -O3 -t` da `peephole-algebra:1`, `peephole-reduce:1`, `omit-frame-pointers:4`, `total:6`: instrucciones, donde `--trigger-max` cuenta tres decisiones.
- **Desactivar una pasada cambia la lista.** `sh steps.sh partner.asm -O1 -fno-peephole-reduce` muestra a `peephole-algebra` haciendo los dos cambios.

`dce` y `constant-folding` no escriben ningún comentario `[DEBUG]` ([capítulo 9](09-reading-the-output.es.md#lo-que--d-no-muestra)). `steps.sh` llama a sus cambios `(unmarked: dce or constant-folding)`, y el diff muestra lo que desapareció.

## Contar lo que has ahorrado

`lab.sh -p` añade una columna: cuántas veces se ejecutó cada línea del programa que ejecutó.

```sh
$ sh lab.sh -p partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
  times  line
      1    call __function_main
      1    hlt
...
         __function_total:               ; the sum of 2*readings[i] over the seven
      1    mov R1, 0
      1    mov R0, 0
         _total_loop:
      7    mov R2, readings
      7    iadd R2, R1
      7    mov R3, [R2]
      7      IADD R3, R3
      7    iadd R0, R3
      7    iadd R1, 1
      7    mov R4, R1
      7    ieq R4, 7
      7    jf R4, _total_loop
      1    ret
```

Ahora los números cuadran, y deberías poder hacerlos cuadrar antes de mirar:

| Paso | Ciclos | Palabras | Por qué |
|---|---|---|---|
| tal como está escrito | 157 | 58 | |
| `peephole-reduce` | 157 | 57 | el mismo número de instrucciones; el inmediato `2` ha desaparecido |
| `peephole-algebra` | 150 | 55 | una instrucción menos, ejecutada 7 veces; también tenía un inmediato |
| `omit-frame-pointers` | 146 | 51 | cuatro instrucciones, cada una ejecutada una vez |

La columna también te dice dónde mirar después. Casi todo se ejecuta 7 veces. Lo que ahorres dentro de un bucle cuenta siete veces; lo que esté fuera cuenta una.

## Superar al optimizador

v32opt quitó 11 ciclos de 157. Los dos bucles salieron con casi todas las instrucciones con las que entraron. ¿Por qué?

- **Las pasadas de bucle no actuaron.** Reconocen los bucles que escriben los compiladores: un marco con variables locales, una prueba al principio, un salto hacia atrás al final ([capítulo 13](13-inlining-and-loops.es.md)). Estos bucles tienen forma de bucle escrito a mano.
- **Nada saca código de un bucle.** `mov R2, readings` da el mismo valor en cada vuelta. Ninguna pasada de v32opt saca una línea así.
- **Nada reorganiza un cálculo.** En `fill`, `R3` contiene `i * 5`, y se copia a `R4` para sumarle 1. `R3` no se vuelve a leer, así que la suma se podría hacer en `R3`. `peephole-copies` sustituye una lectura de una copia por una lectura del original; aquí la copia se modifica después de hacerse, y seguir en `R3` en su lugar supone reescribir las líneas que vienen detrás.

Las tres cosas te tocan a ti. Toma como punto de partida la salida `-O3` de v32opt, haz un cambio cada vez y ejecuta `lab.sh` después de **cada** uno:

| Cambio a mano | Ciclos | Palabras |
|---|---|---|
| (v32opt `-O3`) | 146 | 51 |
| `fill`: sumar el 1 en `R3` y prescindir de `R4` | 139 | 50 |
| `total`: asignar `R2` una vez, antes del bucle, y avanzarlo con `iadd R2, 1` | 133 | 51 |
| `total`: duplicar la suma una vez después del bucle, en lugar de cada lectura dentro de él | 127 | 51 |
| `total`: dejar que `R2` sea también el contador, y compararlo con la dirección final | 119 | 47 |
| `fill`: mantener en `R1` el propio valor `i * 5 + 1`, y avanzarlo de 5 en 5 | **99** | 44 |

El resultado es [`partner-hand.asm`](examples/ch14-partner/partner-hand.asm). Su segundo bucle:

```asm
__function_total:               ; la suma de 2*readings[i] para las siete
  mov R2, readings              ; un puntero que recorre, y cuenta
  mov R0, 0
_total_loop:
  mov R3, [R2]
  iadd R0, R3
  iadd R2, 1
  mov R4, R2
  ilt R4, 0x2007                ; readings + 7
  jt R4, _total_loop
  iadd R0, R0                   ; duplicar la suma una vez, no cada lectura
  ret
```

Nueve instrucciones por vuelta se convirtieron en seis. Ahora devuélvele el trabajo al optimizador:

```sh
$ sh lab.sh partner-hand.asm -O3
partner-hand, -O3: results ok, 99 cycles, 44 words
```

No le queda nada por hacer. Ese es el final de esta ronda, y no la prueba de que 99 sea lo mejor posible: solo dice que ninguna pasada ve nada más.

Fíjate en qué usaron los pasos. El paso 3 se apoya en la aritmética: el doble de a más el doble de b es el doble de la suma de a y b. Eso se cumple exactamente con los enteros de la consola, incluso cuando desbordan. **No** se cumple exactamente con los números en coma flotante, donde cada suma redondea. v32opt no puede sacar una duplicación de un bucle en absoluto; tú sí puedes, y entonces es tu trabajo saber cuándo es cierto.

## Cuando tu mejora está mal

Este es un despiste que cualquiera puede cometer. El final de las lecturas es `readings + 7`; escribe uno menos:

```asm
  ilt R4, 0x2006                ; readings + 7
```

```sh
$ sh lab.sh partner-wrong.asm
partner-wrong, as written: WRONG RESULTS, 93 cycles, 44 words
  expected: 224 7
  got:      162 7
```

Más rápido que nunca, y mal: el bucle se detiene una lectura antes, y 224 − 162 = 62 es el doble de la última lectura, 31. (`partner-wrong.asm` no está entre los ejemplos; `sed 's/0x2007 /0x2006 /' partner-hand.asm > partner-wrong.asm` lo crea).

Esta es la única regla del [capítulo 1](01-introduction.es.md#la-única-regla) aplicada a ti. Al optimizador lo obligan a cumplirla sus baterías de pruebas; a tu trabajo a mano lo obliga la línea `expect`, y solo hasta donde esa línea mira. Siete lecturas con un único conjunto de valores es una prueba débil. Antes de fiarte de una reescritura, pruébala con otras entradas, y sobre todo en los extremos: cero vueltas, una vuelta, números negativos, los valores más grandes. El [laboratorio 5](15-labs.es.md#laboratorio-5--un-atajo-que-está-mal) trata de una reescritura que pasa todas las pruebas positivas.

## Notas para profesores

**Una sesión de cincuenta minutos** sobre este capítulo, con estudiantes que ya han escrito algo de ensamblador:

| Minutos | Actividad |
|---|---|
| 10 | El modelo de costes: una instrucción, un ciclo; contar a mano los bucles de `partner.asm` y comprobarlo con `sh lab.sh -p partner.asm` |
| 10 | Predecir qué hacen `-fpeephole-reduce` y `-fpeephole-algebra`; ejecutarlas |
| 10 | Predecir la lista de `steps.sh -q partner.asm -O3`; comentar por qué el orden no es el del archivo |
| 15 | Superar a `-O3`, un cambio cada vez; una tabla en la pizarra con el mejor número de ciclos hasta el momento |
| 5 | Romperlo a propósito: encontrar una entrada o un límite que haga incorrecta una versión rápida |

**Evaluación.** `lab.sh` termina con 0 solo cuando los resultados coinciden y se cumplen todas las líneas `goal` ([capítulo 15](15-labs.es.md#cómo-se-evalúa-un-laboratorio)), así que una carpeta de archivos de estudiantes se puede evaluar con un bucle. Los ciclos y las palabras son exactos y se repiten de una ejecución a otra: el mismo archivo da los mismos números en cualquier máquina con las mismas herramientas. Da a todos los estudiantes la misma versión de v32opt, porque una más nueva puede encontrar más.

**Cosas que sorprenden a los estudiantes**, que conviene decir pronto:

- A partir de `-O2`, `dce` elimina las funciones a las que nadie llama. Una función pegada en un archivo para «ver qué le pasa» desaparece salvo que algo la llame.
- Un archivo de laboratorio no tiene línea `;@hints`, así que v32opt supone la convención de llamada del compilador oficial, en la que una función conserva los registros que cambia ([capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador)). Un estudiante que espera que desaparezca una escritura en `R3` antes de un `ret` debería preguntarse quién podría leer `R3` después. v32opt sí se lo pregunta: sigue a los llamadores.
- Cada instrucción cuesta un ciclo. `idiv` es tan barata como `iadd`, así que muchos trucos de otros procesadores aquí no ganan nada.

**Tus propios laboratorios** solo necesitan un archivo `.asm` con una línea `expect`, un `hlt` y, opcionalmente, líneas `goal`. El principio de [`lab.sh`](examples/ch14-partner/lab.sh) las enumera.

## Resumen

- **Predecir, ejecutar, explicar.** Di qué líneas van a cambiar y qué ahorra eso, ejecuta v32opt y v32sim, y justifica cada diferencia.
- `lab.sh` comprueba primero los resultados y después cuenta ciclos y palabras; `-p` muestra cuántas veces se ejecutó cada línea.
- Una pasada: `-O0 -fNAME` (`onepass.sh`). Un cambio: `--trigger-max=N` (`steps.sh`).
- Los cambios se numeran en el orden en que se hacen, pasada tras pasada, no desde el principio del archivo hacia abajo. Un cambio es una decisión de una pasada, y `-t` cuenta instrucciones.
- Puedes superar al optimizador en bucles escritos a mano: saca trabajo del bucle, termina un cálculo donde empezó, deja que un registro haga dos trabajos. Comprueba después de cada paso.
- Un programa más rápido pero incorrecto es un programa incorrecto. Prueba los extremos.

| Quieres | Haz |
|---|---|
| comprobar y medir un archivo de laboratorio | `sh lab.sh FILE.asm [OPTIONS]` |
| cuántas veces se ejecutó cada línea | `sh lab.sh -p FILE.asm [OPTIONS]` |
| una pasada sola | `sh ../ch10-peephole/onepass.sh peephole-NAME FILE.asm` |
| cada cambio, uno a uno | `sh steps.sh FILE.asm -O3` |
| solo la lista de pasadas | `sh steps.sh -q FILE.asm -O3` |

Anterior: [Expansión en línea y bucles](13-inlining-and-loops.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Laboratorios](15-labs.es.md)

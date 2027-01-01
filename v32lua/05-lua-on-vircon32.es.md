[English](05-lua-on-vircon32.md) | **Español** | [Français](05-lua-on-vircon32.fr.md)

# 5. Lua en Vircon32

v32lua compila Lua a lenguaje ensamblador de Vircon32, que el ensamblador convierte en el código
del cartucho. No hay intérprete ni bytecode, así que el Lua que escribes se comporta como Lua en
casi todo, pero difiere en un puñado de sitios que importan en los juegos: todo número es un float
de 32 bits, por defecto no hay recolección de basura, faltan algunas funciones estándar, y muchos
nombres que escribes (`spr`, `btn`, `ioports.gpu.x`, ...) no son funciones en absoluto, sino
atajos que el compilador convierte en instrucciones de hardware.

Este capítulo no es un curso de Lua. Trata el subconjunto de Lua que necesitas para desarrollar
juegos y, sobre todo, lo que aquí es distinto. Si nunca has visto Lua, lee antes un tutorial corto
(el libro "Programming in Lua" está gratis en internet) y vuelve.

Este documento describe v32lua `20270101-release`. El subconjunto del lenguaje sigue creciendo, así que
donde algo probablemente vaya a cambiar se indica «en el momento de escribir esto».

## Contenido

- [El modelo mental](#el-modelo-mental)
- [Dónde se ejecuta el código](#dónde-se-ejecuta-el-código)
- [Valores y tipos](#valores-y-tipos)
- [Números](#números)
- [Cadenas](#cadenas)
- [Tablas](#tablas)
- [Funciones, clausuras y retornos múltiples](#funciones-clausuras-y-retornos-múltiples)
- [Locales y globales](#locales-y-globales)
- [Control de flujo](#control-de-flujo)
- [Metatablas](#metatablas)
- [El subconjunto de la biblioteca estándar](#el-subconjunto-de-la-biblioteca-estándar)
- [Lo que no está disponible](#lo-que-no-está-disponible)
- [Intrínsecas: nombres que reconoce el compilador](#intrínsecas-nombres-que-reconoce-el-compilador)
- [Palabras de color en bruto y la advertencia sobre nil](#palabras-de-color-en-bruto-y-la-advertencia-sobre-nil)
- [Peculiaridades del compilador que conviene conocer](#peculiaridades-del-compilador-que-conviene-conocer)
- [Unas palabras sobre la memoria](#unas-palabras-sobre-la-memoria)
- [Juntándolo todo](#juntándolo-todo)

## El modelo mental

Tres hechos explican casi todo lo que sigue.

1. **Todo valor es una palabra de 32 bits.** Un número es un float32 IEEE 754 normal y corriente.
   Todo lo demás (nil, booleanos, cadenas, tablas, funciones) se empaqueta en un patrón de bits
   que un float real nunca puede tener (una «caja NaN», *NaN box*), con una dirección de 22 bits
   o una constante pequeña en los bits bajos. Así, un valor cuesta una palabra de RAM esté donde
   esté, y la aritmética es la propia instrucción de float de la CPU, sin paso de desempaquetado.
   Los detalles a nivel de bits están en el
   [NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md) del proyecto
   original; rara vez los necesitarás.
2. **El compilador conoce los nombres.** `ioports.gpu.x = 10` no es una escritura en una tabla;
   es una instrucción `OUT`. `spr(...)`, `btn(...)`, `music.play(...)` y compañía también se
   reconocen por su nombre y se convierten en código en línea o en una llamada a una rutina
   interna. Se llaman *intrínsecas* (ver más abajo).
3. **Por defecto, el montón solo crece.** Las tablas, las cadenas construidas en tiempo de
   ejecución y las clausuras se reservan en la RAM con un asignador de puntero incremental, y no
   se libera nada salvo que actives un [modo de montón](13-memory-and-arenas.es.md#elegir-un-modo-de-montón). Eso va bien para un juego que reserva sus tablas al principio y las
   reutiliza, y es fatal para uno que construye tablas y cadenas nuevas en cada fotograma.
   Consulta [Unas palabras sobre la memoria](#unas-palabras-sobre-la-memoria).

> [!NOTE]
> Como el compilador genera código a partir de los nombres, una errata en una propiedad de
> `ioports` o una llamada a una función que no existe es un error *de compilación*, no una
> sorpresa en tiempo de ejecución. Lee los mensajes del compilador; suelen ser precisos.

## Dónde se ejecuta el código

Un programa es un conjunto de declaraciones de nivel superior más los puntos de entrada. El
compilador necesita al menos uno de `main()` o `game_loop()` (el capítulo 6 explica la diferencia)
y, opcionalmente, `init()`.

```lua
speed = 2.5                 -- una global, inicializada antes de que se ejecute nada
local lives = 3             -- una local del bloque principal: también se guarda como global

function init()             -- se ejecuta una vez, antes de main()/game_loop()
    ioports.gpu.bgcolor = 0xFF003366
end

function game_loop()        -- se ejecuta una vez por fotograma
    -- ...
end
```

Las sentencias de nivel superior (la línea `speed = 2.5` de arriba, o un constructor de tabla) se
ejecutan una vez al arrancar, antes de `init()`. Úsalas para constantes, tablas y definiciones de
funciones. Pon dentro de una función todo lo que dibuje o reaccione a la entrada.

Dos detalles que recordar:

* Un `local` declarado en el nivel superior del archivo (fuera de toda función) se **promueve a
  global**: de lo contrario su almacenamiento sería una ranura de pila en un marco que ya ha
  retornado. Sigue comportándose como local en cuanto al ámbito, y lo mismo vale para las locales
  de nivel superior que entran con `--#include`.
* Un `local` dentro de un `do ... end` suelto, o dentro del cuerpo de un `if`/`while`/`for` del
  bloque principal, que luego lee una función, no se diagnostica en el momento de escribir esto.
  Declara esas variables en el nivel superior del archivo, o dentro de la función.

## Valores y tipos

| Tipo | Ejemplos | Notas |
|---|---|---|
| `nil` | `nil` | Valor ausente. Guardar `nil` en una tabla borra la clave. |
| `boolean` | `true`, `false` | Solo `nil` y `false` son falsos. |
| `number` | `3`, `-0.5`, `0xFF`, `1e-3` | Float32. No hay subtipo entero. (El [modo entero](16-advanced-features.es.md#modo-entero---int) los convierte todos en enteros.) |
| `string` | `"hi"`, `'hi'`, `[[long]]` | Inmutables; consulta [Cadenas](#cadenas). |
| `table` | `{}`, `{1, 2}`, `{x = 1}` | La única estructura de datos. |
| `function` | `function() end` | De primera clase; se admiten clausuras. |

`type(v)` devuelve los nombres habituales (`"number"`, `"string"`, `"table"`, `"function"`,
`"boolean"`, `"nil"`). No hay `userdata` ni `thread`.

> [!WARNING]
> **El cero es verdadero.** Como en todo Lua, `0` y `""` son verdaderos. Esto muerde en Vircon32
> porque muchos puertos de hardware devuelven enteros normales: `if ioports.inp.left then` es
> *siempre* verdadero, incluso con el botón suelto, porque un botón suelto se lee como un número
> `<= 0`. Compara de forma explícita (`if ioports.inp.left > 0 then`) o usa `btn()`, que devuelve
> un booleano de verdad. Los puertos que de verdad son booleanos (`ioports.inp.status`,
> `ioports.mem.connected`, ...) ya devuelven `true`/`false`.

## Números

Hay exactamente un tipo de número: precisión simple IEEE 754. Esta única decisión da forma al
resto de la sección.

**Precisión.** Un float32 tiene 24 bits significativos. Los números enteros son exactos hasta
2^24 = 16.777.216; por encima de eso, sumar 1 puede dejar el valor igual (`16777216 + 1` sigue
siendo `16777216`). Las fracciones nunca son exactas en binario, así que no compares floats
calculados con `==`; compara rangos (`x >= 100`) o trabaja en unidades enteras. Esto sobra para
coordenadas, salud, puntuaciones y contadores de fotogramas, y no basta para marcas de tiempo en
milisegundos ni para empaquetar un valor de 32 bits en un número de Lua.

> [!NOTE]
> Este capítulo describe el modo por defecto, el **modo float**. La opción `--int` compila un
> programa con enteros de 32 bits, lo que conserva los 32 bits y cambia lo que hace `/`. Se
> describe en el [capítulo 16](16-advanced-features.es.md#modo-entero---int).

**Operadores.** `+ - * /` corresponden directamente a las instrucciones de float de la CPU. Los
demás tienen el significado de Lua, que difiere de C:

| Expresión | Resultado | Nota |
|---|---|---|
| `7 // 2` | `3` | División entera por defecto (una división de float y luego floor). |
| `-7 // 2` | `-4` | Redondea hacia menos infinito, no hacia cero. |
| `-7 % 3` | `2` | `a % b` es `a - floor(a / b) * b`: el signo sigue a `b`. |
| `math.fmod(-7, 3)` | `-1` | El resto al estilo de C, si lo quieres. |
| `2 ^ 10` | `1024` | Potencia. |
| `5 / 0` | número positivo muy grande | Ver más abajo. |
| `5 % 0` | `0` | Sin error. |

**La división por cero no falla.** El Lua real da `inf` o `nan`. Aquí esos patrones de bits
chocarían con las etiquetas usadas para cadenas y tablas, y la CPU de Vircon32 lanza un error de
hardware al dividir por cero, así que el compilador pone respuestas finitas en su lugar: `x / 0` y
`x // 0` dan más o menos `math.huge` (que aquí es un número finito grande, de unos 3,4e15, no un
infinito de verdad; un float32 puede contener números mayores), `x % 0` da `0`, y
`math.log(0)`, `math.sqrt(-4)` y casos similares dan sustitutos finitos. La tabla completa está en
el [NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md#arithmetic-with-no-boxable-answer)
original. La regla práctica: una división por cero no hará que tu juego se cuelgue, pero el número
que produce no tiene sentido, así que protégela.

**La aritmética sobre lo que no son números no se comprueba.** Una cadena numérica se convierte
(`"5" + 1` es `6`), como en Lua. `nil + 1` o `"abc" + 1` *no* lanzan un error; el resultado
simplemente no tiene sentido. La única excepción es el bucle `for` numérico, que se detiene con
una pantalla de error en tiempo de ejecución (`'FOR' LIMIT MUST BE A NUMBER`) si su inicio, su
límite o su paso no es un número.

**Los operadores de bits** (`& | ~ << >>`, `~` unario) existen, trabajan sobre palabras de 32 bits
y convierten de vuelta a float32. Los operandos se redondean hacia abajo y se toman módulo 2^32,
`>>` es un desplazamiento lógico, y el resultado conserva solo 24 bits significativos, así que
máscaras como `0xFF000000` son exactas pero `0xDEADBEEF` se redondea. Las expresiones de literales
se pliegan al compilar.

**Los puertos enteros truncan.** Los puertos de hardware que contienen enteros (`ioports.gpu.x`,
`region`, `minX`, ...) convierten el número que escribas truncando hacia cero:

```lua
ioports.gpu.x = 12.7     -- guarda 12
ioports.gpu.x = -12.7    -- guarda -12 (hacia cero, no floor)
```

Un *literal* numérico, en cambio, se guarda como su palabra de 32 bits exacta, y por eso funciona
`ioports.gpu.bgcolor = 0xFF003366` aunque ese valor no quepa exactamente en un float32. Los floats
que calculas son distintos; consulta
[Palabras de color en bruto](#palabras-de-color-en-bruto-y-la-advertencia-sobre-nil). Los puertos float
(`gpu.scaleX`, `gpu.angle`, `spu.chanvolume`, ...) guardan el número tal cual.

**Forma de texto.** Convertir un número en cadena (`tostring`, concatenación, `print`) muestra
los números enteros sin punto decimal (`5`, no `5.0`) y los demás con hasta seis cifras decimales
y sin ceros finales (`0.5`, `2.25`).

**Literales.** Se aceptan las formas decimal, hexadecimal (`0xFF`) y con exponente (`1e-3`,
`2.5E4`). No hay literal de carácter `'x'`; usa `string.byte("x")` o el código numérico.

## Cadenas

Las cadenas son secuencias inmutables de códigos de carácter, comparadas por contenido
(`"a" .. "b" == "ab"` es verdadero, y las cadenas funcionan como claves de tabla por contenido).
En memoria hay dos tipos, y la diferencia importa:

* **Cadenas en ROM.** Cada literal de cadena de tu código fuente se recoge al compilar, se
  eliminan los duplicados y se guarda en la ROM del cartucho. No usan RAM, y mostrarlas o
  compararlas es barato.
* **Cadenas en RAM.** Todo lo que se construye mientras el juego se ejecuta (`..`,
  `string.sub`, `string.format`, `tostring` de un número que guardas, ...) se reserva en el
  montón, a razón de aproximadamente una palabra por carácter más una pequeña cabecera, y **nunca
  se libera** en el modo por defecto.

```lua
local title = "GAME OVER"                 -- ROM: gratis
local msg   = "Score: " .. score          -- RAM: reserva memoria cada vez que se ejecuta
```

Así que concatenar dentro de un bucle por fotograma es una fuga lenta: 60 cadenas nuevas por
segundo. Tres hábitos la evitan:

* Construye una cadena una vez y reutilízala (cuando cambia la puntuación, no en cada fotograma).
* Muestra la etiqueta y el número por separado. `print(x, y, score)` con un número lo convierte en
  un búfer temporal y no reserva nada permanente.
  ```lua
  print(10, 10, "SCORE")
  print(90, 10, score)         -- sin reserva de memoria
  ```
* Usa `--gc arena` y envuelve el fotograma en `arena.mark()` / `arena.release(m)`, o deja que
  limpie el recolector de `--gc marksweep` (capítulo 13).

`#s` es la longitud. No existe `s[i]`; usa `string.sub(s, i, i)` o `string.byte(s, i)`. Los
caracteres son códigos del rango de la fuente de la BIOS, parecido a Windows-1252, no UTF-8, así
que limita las cadenas del código fuente a ASCII salvo que sepas que la fuente tiene el glifo.

Los métodos de cadena funcionan sobre valores: `s:sub(2, #s)`, `("abc"):upper()`, `s:len()`.
Consulta la [lista de la biblioteca](#el-subconjunto-de-la-biblioteca-estándar) para ver qué admite realmente
cada función; `find` y `gsub` son operaciones simples de subcadenas, no buscadores de patrones.

## Tablas

Las tablas son a la vez arrays y diccionarios, y la implementación se divide en consecuencia:

* **Parte de array.** Las claves enteras `1, 2, 3, ...` viven en un array de palabras normal que
  crece duplicándose. Las lecturas y escrituras son O(1).
* **Parte hash.** Todo lo demás (claves de cadena, números fraccionarios o negativos, tablas como
  claves, huecos grandes) vive en una tabla hash de direccionamiento abierto. Las claves de cadena
  se dispersan por *contenido*, y las claves literales llevan un hash precalculado por el
  compilador, así que `obj.field` es rápido.

```lua
local list = {10, 20, 30}
list[#list + 1] = 40            -- añadir al final: O(1)
local pos = {x = 3, y = 4}      -- parte hash
pos.z = 5
pos.x = nil                     -- borrar una clave
```

`#t` da la longitud de la parte de secuencia, como en Lua: fiable en tablas sin huecos
(`{1, 2, 3}`), más o menos indefinida en tablas con huecos `nil`. Usa una variable de recuento
aparte si necesitas huecos.

`ipairs(t)` recorre `1, 2, 3, ...` hasta el primer `nil`; `pairs(t)` visita cada clave en un orden
no especificado (no dependas de él). Ambos se compilan a iteradores específicos del entorno de
ejecución; no hay función `next()` para llamar a mano. Los iteradores propios
(`for x in iter, state, init do`) también funcionan.

Están disponibles `table.insert`, `table.remove`, `table.sort` (con una función de comparación
opcional), `table.concat`, `table.unpack`, `table.pack` y `table.move`. Ten en cuenta que **no
hay `unpack` suelto**; escribe `table.unpack`.

Crear una tabla reserva memoria, así que crea los objetos del juego en `init()` y reutilízalos (un
*pool* con una bandera `active` es el patrón clásico) en lugar de crear `{x=..., y=...}` en cada
fotograma.

## Funciones, clausuras y retornos múltiples

```lua
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function minmax(a, b)            -- varios resultados
    if a < b then return a, b end
    return b, a
end
local lo, hi = minmax(9, 4)            -- 4, 9
```

* **Retornos múltiples.** Los tres primeros valores vuelven en registros y los demás pasan por un
  pequeño búfer reservado. Una llamada o `...` como *último* elemento de una lista se expande a
  todos sus valores (`f(a, g())`, `{g()}`, `return x, ...`), hasta **32 valores**; a partir de
  ahí se descartan.
* **Argumentos variables.** `function f(...)` funciona, pero no hay `select()`. Recógelos con
  `local t = {...}` y usa `#t` y `t[i]` (el [ejemplo](#juntándolo-todo) lo hace).
* **Clausuras.** Una función puede capturar las locales que la rodean. Las variables capturadas se
  comparten entre las clausuras que las capturan, exactamente como en Lua:
  ```lua
  local function counter()
      local n = 0
      return function() n = n + 1; return n end
  end
  local next_id = counter()
  next_id()      -- 1
  next_id()      -- 2
  ```
  Una clausura es un registro en el montón, así que crear clausuras en un bucle crítico cuesta lo
  mismo que crear tablas.
* **Métodos.** `function Obj.f(a) end` y `function Obj:f(a) end` son azúcar sintáctico para
  guardar una función bajo una clave; `obj:f(x)` pasa `obj` como primer argumento oculto `self`.
* **La recursividad** funciona. Cada llamada usa pila, y la pila vive en la misma RAM de 4M
  palabras que el montón, así que una recursividad muy profunda es mala idea.
* **Los nombres de función son globales.** `function f() end` en el nivel superior crea una
  global; una `local function` sigue siendo local.

`return` sin valor está permitido en cualquier sitio (incluidos `main()` y el interior de `if` o
bucles) y devuelve `nil`.

## Locales y globales

Las globales viven en direcciones fijas de la RAM; las locales viven en el marco de pila de la
función. Ambas son una sola carga o un solo almacenamiento, así que la diferencia de velocidad es
pequeña, pero las locales siguen siendo la mejor opción por defecto:

* Una local de la que el compilador puede ver que solo contiene números le permite saltarse la
  comprobación de «¿esto es de verdad un número?» en la aritmética. Una global puede contener
  cualquier cosa, así que la aritmética sobre una global lleva unas cuantas instrucciones extra
  para detectar (y convertir) una cadena numérica.
* Las locales mantienen los nombres fuera del espacio de nombres global, donde podrían chocar con
  las intrínsecas o con nombres de archivos incluidos con `--#include`.

Usa globales para el estado que debe durar entre fotogramas y funciones (`player`, `score`,
tablas), y locales para todo lo temporal. Las declaraciones `local` de nivel superior (promovidas
a globales, como se vio arriba) son un buen término medio para el estado privado de un módulo en
un solo archivo.

> [!TIP]
> Los bucles críticos se benefician de guardar un campo de tabla o una ruta larga en una local:
> `local px = player.x` una vez, y después usa `px`, en lugar de indexar la tabla cinco veces.

## Control de flujo

Todo el control de flujo de Lua está disponible: `if / elseif / else`, `while`,
`repeat ... until`, `for i = a, b [, step]` numérico, `for k, v in ...` genérico, `break`, `goto`
y `::labels::` (el modismo habitual `goto continue` funciona, incluso con el mismo nombre de
etiqueta en varios bucles). `and`/`or` evalúan en cortocircuito y devuelven el operando, así que
`x = x or 10` sirve para valores por defecto.

El `for` numérico evalúa su límite y su paso una sola vez, y la variable del bucle es una copia:
asignar a `i` dentro del cuerpo no cambia la iteración. Un paso de 0 no es un error aquí.

## Metatablas

Se admiten `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` y `rawequal`, con estos
metamétodos:

| Evento | Admitido |
|---|---|
| `__index` (tabla o función) | sí, las cadenas funcionan |
| `__newindex` (tabla o función) | sí, para las claves que la tabla no tiene |
| `__call` | sí |
| `__tostring`, `__len`, `__metatable` | sí |
| `__add`, `__sub`, `__mul`, `__eq`, `__lt`, `__le`, `__concat`, `__unm`, ... | **no** |

Los operadores se compilan a instrucciones de float sin más; comprobar si cada operando es una
tabla ralentizaría toda la aritmética, así que la sobrecarga de operadores sencillamente no existe.
Una clase de vector necesita llamadas a métodos (`a:add(b)`) en lugar de `a + b`. Los patrones de
clases se tratan en el capítulo 15.

```lua
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

local v = Vec.new(3, 4)
local n = v:len2()          -- 25
```

## El subconjunto de la biblioteca estándar

En el momento de escribir esto:

| Biblioteca | Disponible |
|---|---|
| base | `type tostring tonumber pairs ipairs setmetatable getmetatable rawget rawset rawlen rawequal` |
| `math` | `abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, constantes `pi huge e` |
| `string` | `byte char find format gsub len lower rep reverse sub upper` |
| `table` | `concat insert move pack remove sort unpack` |
| `system` | `wait halt date time frames cycles` (propias de Vircon32; capítulo 6) |

Notas sobre las que no son exactamente lo que esperas:

* `string.find(s, pat)` y `string.gsub(s, pat, repl)` hacen una búsqueda o sustitución de
  **subcadena simple**. No hay patrones de Lua ni capturas, `find` devuelve solo el índice de
  inicio, y no hay argumento `init`. `string.match` y `string.gmatch` no existen. Para analizar
  texto, recorre con un bucle usando `string.byte`/`string.sub`.
* `string.format` admite `%d %i %u %f %e %g %s %c %q %x %X` y `%%`, con anchura, precisión y las
  banderas `-` y `0`. Las banderas `+`, espacio y `#` no se reconocen. Llámala como
  `string.format(...)`, no como método.
* `math.random()` devuelve un float en `[0, 1)`; `math.random(n)` un entero en `[1, n]`;
  `math.random(m, n)` un entero en `[m, n]`. Lee el generador de números aleatorios por hardware
  de la consola, así que la secuencia es idéntica en cada arranque hasta que le das una semilla
  (capítulo 6).
* `math.pi` es 3,14159...; las funciones trigonométricas trabajan en radianes.
* `table.sort` necesita una función de comparación que sea un «menor que» estricto (`a < b`,
  nunca `<=`), como en el Lua estándar.
* `tostring` y `tonumber(s [, base])` funcionan como en Lua.

## Lo que no está disponible

Esto no está implementado (todavía). Casi todo detiene la compilación con un error, así que lo
descubres de inmediato.

| Lo que falta | Por qué / qué hacer en su lugar |
|---|---|
| `pcall`, `error`, `assert` | No hay maquinaria de excepciones. Valida las entradas, devuelve `nil`/`false` y compruébalo. Usa [`ioports`/`print`](#intrínsecas-nombres-que-reconoce-el-compilador) para mostrar un mensaje de depuración. |
| `coroutine.*` | No está implementado. Escribe una máquina de estados: una variable con el estado actual y una función por estado (capítulo 6). |
| `select`, `next` | Usa `local t = {...}` con `#t`, y `pairs`. |
| `unpack` suelto | `table.unpack`. |
| `string.match`, `string.gmatch` | Recorre con un bucle usando `string.byte` / `string.sub`, o `string.find` para una subcadena fija. |
| Caracteres de patrón en `find`/`gsub` | El patrón es siempre texto literal. |
| `os.*`, `io.*`, `debug.*`, `utf8.*`, `package.*` | No hay sistema operativo, sistema de archivos, depurador, biblioteca Unicode ni sistema de módulos: es un error de compilación. Usa `system.date()` / `system.time()` para el reloj, `memcard.*` para el almacenamiento (capítulo 14), `print(x, y, v)` para la salida y para mostrar un valor, el depurador v32sim para trazas de pila y puntos de ruptura, y `--#include` en lugar de `package`. |
| `require`, `dofile`, `load` | Usa `--#include "file.lua"`, un pegado en tiempo de compilación (capítulo 15). |
| `__add`, `__eq`, `__lt`, `__concat`, ... | Usa métodos con nombre. |
| `("%d"):format(x)` | Un error de compilación cuando el receptor es un literal de cadena; usa `string.format("%d", x)`. |
| `collectgarbage()` | Un error de compilación salvo que el programa se compile con `--gc marksweep`; consulta el [capítulo 13](13-memory-and-arenas.es.md#el-recolector-de-basura---gc-marksweep). |

Las lecturas de las bibliotecas `os`, `io`, `coroutine`, `debug`, `utf8` y `package` son errores
de compilación, con un mensaje que nombra la alternativa (las de `debug`, `utf8` y `package` son
nuevas en v32lua `20261128-dev`; antes compilaban y fallaban en tiempo de ejecución):

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
[Semantic Error] on line 3: 'io.write' is not supported: v32lua has no 'io' library (there are no files or standard streams: draw text with print(x, y, text), persistent data goes through the memory card (memcard.*)). A program that defines its own 'io' table is not affected
[Semantic Error] on line 3: 'coroutine.create' is not supported: v32lua has no 'coroutine' library (coroutines are not implemented: use a state variable that is updated every frame (or a closure that keeps its own state)). A program that defines its own 'coroutine' table is not affected
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
[Semantic Error] on line 2: 'utf8.len' is not supported: v32lua has no 'utf8' library (strings are plain bytes, one per character: use string.byte, string.sub and # instead). A program that defines its own 'utf8' table is not affected
[Semantic Error] on line 2: 'package.path' is not supported: v32lua has no 'package' library (there are no modules: use --#include "file.lua" to paste a file in before compiling). A program that defines its own 'package' table is not affected
[Semantic Error] on line 3: string method ':format()' is not supported (the string methods are len, sub, upper, lower, rep, byte, find, reverse and gsub); use string.format(fmt, ...) instead of (fmt):format(...)
```

Cuenta cualquier lectura, no solo las llamadas: `if os then` es el mismo error
(`'os' is not supported: ...`), así que no puedes comprobar si existe la biblioteca. Dos límites
que conviene saber:

- Un programa que define su propio `os`, `io`, `coroutine`, `debug`, `utf8` o `package` no se ve
  afectado: una asignación a una global con ese nombre, o una local o un parámetro que se llame
  así, la convierte en tu tabla (`os = { time = ... }` y después `os.time()` compila).
- La comprobación de métodos de cadena solo se aplica a un receptor que sea un **literal de
  cadena**, `("%d"):format(x)`. `s:format(x)` sobre una variable sigue compilando, y detiene el
  cartucho en tiempo de ejecución con la pantalla roja `V32LUA PANIC`
  (`RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE`); escribe `string.format(s, x)`. Otros
  nombres con punto desconocidos (un `bogus.thing()` mal escrito) tampoco se diagnostican: se
  compilan como la búsqueda en una tabla global que no existe, y acaban en la misma pantalla de
  pánico al ejecutarse.

`print` tampoco es el `print` de Lua: recibe primero la posición en pantalla,
`print(x, y, value)`, y dibuja con la fuente de la BIOS (capítulo 7). No hay `printf` ni salida
estándar.

## Intrínsecas: nombres que reconoce el compilador

Una **intrínseca** es un nombre que el compilador convierte en instrucciones en línea o en una
llamada a una rutina interna, sin ninguna función ni tabla de Lua detrás. Las grandes familias
son:

| Familia | Ejemplos | Se convierte en |
|---|---|---|
| `ioports.*` | `ioports.gpu.x`, `ioports.inp.left`, `ioports.spu.volume` | Una instrucción `IN`/`OUT` por cada lectura o escritura (más una conversión float/entero) |
| `system.*` | `system.wait()`, `system.frames`, `system.cycles` | `WAIT`, `HLT`, lecturas de los puertos del temporizador |
| gráficos | `spr`, `rect`, `rectfill`, `print`, `rgba`, `color`, `hex` | Secuencias de la GPU en línea o una rutina interna |
| entrada | `btn`, `btnp`, `key`, `keyp`, `kbd.*`, `mouse`, `mouse.*` | Lecturas de puertos (y un poco de estado) |
| sonido | `music.*`, `sfx.*` | Secuencias lineales de `OUT` cuando los argumentos se conocen al compilar |
| datos | `tilemap.*`, `memcard.*`, `arena.*` | Rutinas internas |
| `math.*`, `string.*`, `table.*` | `math.floor`, `string.sub`, ... | Instrucciones en línea o rutinas del entorno de ejecución |

La referencia de cada una está en [api/native-api.md](api/native-api.es.md) y en el
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md) original. Lo que necesitas saber
aquí son las consecuencias de la idea:

* **Las erratas se detectan.** Una categoría o propiedad de `ioports` desconocida es un error de
  compilación que enumera los nombres válidos. Escribir en un puerto de solo lectura o leer uno de
  solo escritura también es un error.
* **Se resuelven por nombre, al compilar.** `ioports.gpu.x` no es una búsqueda en una tabla, y no
  hay ninguna tabla `ioports` detrás del nombre que puedas pasar de un lado a otro. No intentes
  crear un alias de un prefijo con `local g = ioports.gpu` (el compilador no te lo impide, pero no
  se guarda nada real); escribe siempre la ruta completa. Del mismo modo, los *alias* de
  music/sfx son nombres, no valores (`play = music.play` hace que `play(...)` sea un alias, pero
  no puedes meter `music.play` en una tabla ni pasarlo a una función).
* **Tu propia función gana.** Definir una función con el mismo nombre *sustituye* a la
  intrínseca. Es deliberado, para portar código y para cambiar el comportamiento:
  ```lua
  function spr(id, x, y)      -- ahora cada spr(...) llama a esta
      print(x, y, id)
  end
  ```
  Lo mismo vale para `rgba`, `color`, `rect`, `rectfill`, `mouse`, `kbd` y el resto. La otra cara
  es el choque accidental: si llamas `rect`, `color`, `btn` o `spr` a una función o variable
  global para tus propios fines, acabas de desactivar la interna. Elige otros nombres
  (`draw_rect`, `tint`) salvo que lo hagas a propósito.
* **Importa qué API está activa.** Los nombres de arriba son la API *nativa* de Vircon32. Con
  `--#api "pico8"` o `--#api "tic80"`, `spr`, `btn`, `print`, `rect` y otros pasan a ser las
  funciones de esa consola (consulta [api/pico8-api.md](api/pico8-api.es.md) y
  [api/tic80-api.md](api/tic80-api.es.md)).

## Palabras de color en bruto y la advertencia sobre nil

Los colores son palabras de 32 bits en orden `0xAABBGGRR` (capítulo 7). `rgba()`, `color()` y
`hex()` devuelven la *palabra en bruto*, no un número de Lua. Una palabra en bruto cuyos bits altos
coincidan por casualidad con una de las etiquetas del lenguaje **es** ese valor para el resto del
programa: `rgba(0, 0, 192, 255)` es `0xFFC00000`, que es `nil`, y cualquier cosa de la forma
`0xFF8xxxxx` parece una tabla.

Pasar una palabra así directamente a una llamada o a un puerto (`spr(...)`,
`ioports.gpu.multiply = rgba(...)`) siempre es seguro, porque solo se copia. Los problemas empiezan
cuando la *guardas o la compruebas*:

```lua
local c = rgba(0, 0, 192, 255)   -- ¡c se lee como nil!
if c then ... end                -- toma la rama falsa
colors[1] = c                    -- valor nil: borra la clave
```

El modismo seguro es guardar los **componentes** (tres o cuatro números normales) y llamar a
`rgba()` donde dibujas. Si necesitas una tabla de colores, guarda los colores empaquetados como
*números* en decimal o hexadecimal y envuelve cada uso en `color(n)`; los detalles y el límite de
precisión de 24 bits del float32 están en el capítulo 7.

## Peculiaridades del compilador que conviene conocer

* **Los puntos de entrada son obligatorios.** Un programa necesita `main()` o `game_loop()`; sin
  ninguno es un error de compilación. Si existen los dos, se ejecuta `main()` y `game_loop()` no
  se llama nunca.
* **`print` recibe primero `x, y`.** `print(10, 10, "hi")`.
* **Un aviso no es un error.** Un `main()` sin `system.wait()` ni `ioports.gpu.sync()` provoca un
  aviso semántico: sin un `WAIT`, el programa corre a toda velocidad por los fotogramas o se
  detiene.
* **Distribución fija.** La página de ROM del programa es limitada: el código de las funciones
  debe caber en los primeros 2M palabras y las cadenas y los datos en los primeros 4M palabras de
  la ROM del programa. Las texturas y los sonidos no cuentan. No llegarás a esto en un juego
  normal; el código de arranque lo comprueba y muestra una pantalla `CART ERROR` si ocurre.
* **No hay tipo entero.** `3` y `3.0` son el mismo número. Las claves de tabla `1` y `1.0` son la
  misma clave. (En [modo
  entero](16-advanced-features.es.md#modo-entero---int) solo hay enteros, más los floats que pidas.)
* **RAM reservada.** La dirección 0 es el puntero del montón, la 1 y la 2 son temporales, y las
  globales empiezan en la 3. Nunca tocas esto salvo que escribas ensamblador (capítulo 16).
* **Avisos que puedes silenciar.** `-w` suprime todos los avisos; es mejor leerlos una vez que
  ocultarlos.

## Unas palabras sobre la memoria

Por defecto, el montón es un **asignador de puntero incremental sin recolector de basura**: cada
tabla, cadena de tiempo de ejecución y clausura que creas permanece hasta que se reinicia la
consola. El entorno de ejecución sí reutiliza los bloques que abandona una tabla al crecer, pero
una tabla muerta nunca se recicla.

La consecuencia para el estilo es sencilla: reserva memoria en `init()` o al cargar el nivel,
reutiliza los objetos en el bucle de fotogramas, y no construyas cadenas ni tablas en cada
fotograma. Si necesitas datos temporales por fotograma, el modo opcional `--gc arena` te permite
marcar el montón, reservar libremente y liberar de una vez todo lo reservado desde la marca. El
otro modo opcional, `--gc
marksweep`, es un recolector de basura: no necesita cambios en el programa y cuesta una pausa de
vez en cuando. Todo ello, con las cifras, la API `arena.*`, `collectgarbage()` y la ayuda de
depuración `--gc-check`, está en el [capítulo 13](13-memory-and-arenas.es.md).

## Juntándolo todo

[`examples/ch05-lua-tour/lua_tour.lua`](examples/ch05-lua-tour/lua_tour.lua)
es un programa solo de texto, sin recursos, que pone a prueba las piezas de arriba: división
entera y módulo con negativos, división por cero, el límite de precisión de 2^24, añadir a tablas
e `ipairs`/`pairs`, un contador con clausura, una pequeña clase `Vec` con `__index`, argumentos
variables recogidos en una tabla, y `string.format`. Construye sus líneas de salida una vez, antes
del bucle de fotogramas, y el bucle solo las muestra, que es el patrón respetuoso con la memoria
descrito arriba. Compila tal cual:

```sh
v32lua --no-build-scripts -o obj/lua_tour.asm lua_tour.lua
```

<details>
<summary>Listado: lua_tour.lua</summary>

```lua
--#title "Lua tour"
--#version "1.0"

-- números ----------------------------------------------------------------
local function numbers()
    local a = 7 // 2          --  3  división entera por defecto (floor)
    local b = -7 // 2         -- -4  redondea hacia menos infinito
    local c = -7 % 3          --  2  el resultado toma el signo del divisor
    local d = 5 / 0           -- un número finito enorme, no un error
    local e = 5 % 0           --  0
    local big = 16777216 + 1  -- 16777216: un float32 no puede contener 2^24 + 1
    return a, b, c, d, e, big
end

-- tablas -----------------------------------------------------------------
local function tables()
    local list = {10, 20, 30}
    list[#list + 1] = 40              -- añadir al final
    local sum = 0
    for i, v in ipairs(list) do sum = sum + v end
    local pos = {x = 3, y = 4}
    local n = 0
    for k, v in pairs(pos) do n = n + 1 end
    return sum, n, #list
end

-- clausuras y upvalues ----------------------------------------------------
local function counter()
    local n = 0
    return function()
        n = n + 1
        return n
    end
end

-- metatablas: una clase diminuta -------------------------------------------
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

-- argumentos variables sin select() -----------------------------------------
local function sum_all(...)
    local t = {...}
    local s = 0
    for i = 1, #t do s = s + t[i] end
    return s
end

function main()
    local a, b, c, d, e, big = numbers()
    local s, n, len = tables()
    local next_id = counter()
    next_id()
    next_id()
    local v = Vec.new(3, 4)

    -- Construye cada línea de texto UNA vez (concatenar reserva memoria).
    local lines = {}
    local function row(text) lines[#lines + 1] = text end
    row("7 // 2 = " .. a .. ", -7 // 2 = " .. b .. ", -7 % 3 = " .. c)
    row("5 / 0 = " .. d)
    row("5 % 0 = " .. e .. ", 2^24 + 1 = " .. big)
    row("sum " .. s .. ", pairs " .. n .. ", # " .. len)
    row("counter " .. next_id() .. ", len2 " .. v:len2())
    row("sum_all " .. sum_all(1, 2, 3, 4))
    row(string.format("%5.2f|%04d|%s|%x", 3.14159, 42, "hi", 255))

    while true do
        ioports.gpu.clear(0, 0, 48)
        for i = 1, #lines do
            print(10, i * 20 - 10, lines[i])   -- dibujar una cadena ya hecha es gratis
        end
        system.wait()
    end
end
```

</details>

Resultado esperado: siete líneas de texto sobre fondo azul oscuro. La primera muestra `3`, `-4` y
`2`; la tercera muestra `0` y `16777216`; la cuarta `100`, `2`, `4`; la quinta `3` y `25`; la
sexta `10`.

---

← [4. El proceso de compilación](04-build-pipeline.es.md) · [Índice](README.es.md) · [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) →

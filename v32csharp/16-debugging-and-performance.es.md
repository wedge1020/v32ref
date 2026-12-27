[English](16-debugging-and-performance.md) | **Español** | [Français](16-debugging-and-performance.fr.md)

# 16. Depuración y rendimiento

Un programa que se detiene con un mensaje, uno que da una respuesta equivocada y uno que pierde fotogramas necesitan herramientas distintas, y v32sim tiene una para cada caso. Este capítulo averigua la cadena de llamadas que hay detrás de una excepción, sigue un error por el código `.cs` en el depurador, lee el C que escribe v32csharp, perfila el scroller del [capítulo 14](14-tutorial-scroller.es.md), mide el optimizador y las comprobaciones, y termina con las dos puertas a lo que hay debajo de C#: `[Native]` y `v32.Peek`/`v32.Poke`. Los programas y los archivos de comandos están en [examples/ch16-debugging/](examples/ch16-debugging/).

## Contenido

- [Averiguar dónde se detuvo](#averiguar-dónde-se-detuvo)
- [Depurar con v32sim](#depurar-con-v32sim)
  - [Compilar para el depurador](#compilar-para-el-depurador)
  - [Una respuesta equivocada](#una-respuesta-equivocada)
  - [Dentro de un método](#dentro-de-un-método)
- [Leer el C generado](#leer-el-c-generado)
- [Averiguar en qué se va el tiempo](#averiguar-en-qué-se-va-el-tiempo)
  - [Fotograma a fotograma](#fotograma-a-fotograma)
  - [Función por función](#función-por-función)
  - [Probar un cambio](#probar-un-cambio)
- [El optimizador](#el-optimizador)
- [Lo que cuestan las comprobaciones](#lo-que-cuestan-las-comprobaciones)
- [Llamar a C](#llamar-a-c)
- [Leer y escribir memoria](#leer-y-escribir-memoria)

## Averiguar dónde se detuvo

El mensaje de una excepción no capturada dice cuál es el error, pero no la línea. [where.cs](examples/ch16-debugging/where.cs) abre cuatro puertas de una sala, y la segunda sala se sale del final del array:

```csharp
static class Program
{
    static int[] doors = new int[4];

    static void Open(int door) => doors[door] = 1;

    static void Enter(int room)
    {
        for (int side = 0; side < 4; side++)
            Open(room + side);
    }

    static void Main()
    {
        Enter(0);
        Console.WriteLine("first room");
        Enter(1);
        Console.WriteLine("second room");
    }
}
```

```text
first room
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

Toda excepción que nadie captura, venga de un `throw` o de una comprobación en tiempo de ejecución, la imprime una misma función del entorno de ejecución, `cs_panic_s0`. Un punto de ruptura ahí detiene el programa con todos sus llamadores aún en la pila. Compila con `-g` y pasa los comandos a v32sim desde un archivo con `-C`:

```sh
v32csharp where.cs -g -o obj/where.vbin --rom-xml=obj/where.xml && ./Make.sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/where.cmd bin/where.v32
```

[sessions/where.cmd](examples/ch16-debugging/sessions/where.cmd) pide la traza de llamadas y después mira las variables de dos marcos:

```text
# stop where the program is about to print its exception, and look at the callers
break cs_panic_s0
continue
bt
frame 3
locals l_door
up
locals l_side
locals l_room
quit
```

```text
[breakpoint] triggered on 0x20000526 (csrt.c:3175 in cs_panic_s0)
#0  cs_panic_s0 (csrt.c:3175)
#1  cs_fail_s0 (csrt.c:2188)  [0x200005DA]
#2  cs_ck (csrt.c:1189)  [0x2000029E]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
#5  Program_Main_s0 (where.cs:24)  [0x2000045C]
#6  main (where.cs:25)  [0x2000051F]
#7  ?? [0x2000000B]
#8  __boot (StubBios.asm:71)  [0x10000008]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
12	    static void Open(int door) => doors[door] = 1;
l_door = 4    (int, BP+2)
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
17	            Open(room + side);
l_side = 3    (int, BP-1)
l_room = 1    (int, BP+2)
```

Lee la traza de arriba abajo hasta la primera línea tuya: `cs_ck` es la comprobación del índice de un array, y `where.cs:12` es el acceso que falló. Se pidió la puerta 4, desde la sala 1, lado 3.

Los nombres son los de las funciones de C. Un método `Open` de la clase `Program` es `Program_Open`, y la etiqueta que le da el depurador termina en `_s0`. Del mismo modo, una variable local o un parámetro `door` es `l_door`, un campo `Health` es `f_Health`, y un campo estático `total` de `Program` es `Program_s_total`.

## Depurar con v32sim

### Compilar para el depurador

`-g` anota de qué línea `.cs` salió cada instrucción y dónde vive cada variable:

```sh
v32csharp blast.cs -g -o obj/blast.vbin --rom-xml=obj/blast.xml && ./Make.sh
```

El `Make.sh` que escribe construye además una gemela optimizada, `bin/blastOpt.v32`. Depura la normal: el optimizador mueve y elimina código y variables.

v32sim lee los comandos del teclado en su indicador, de un archivo con `-C` o de la entrada estándar. `-q` quita la cabecera y el eco, `-L src` hace que avance por líneas de código fuente, `--source` muestra la línea en cada paso, y `--max-frames` pone fin a una sesión cuyo programa no terminaría nunca. Los comandos que se usan aquí:

| Comando | Hace |
|---|---|
| `break FILE:LINE`, `break LABEL` | detenerse en una línea de código, o en una función |
| `unbreak N` | quitar el punto de ruptura N |
| `continue` | seguir hasta la próxima parada |
| `next`, `step` | ejecutar una línea, pasando por encima de las llamadas o entrando en ellas |
| `finish` | ejecutar hasta que vuelva la función actual |
| `bt` | la cadena de llamadores |
| `frame N`, `up`, `down` | elegir el llamador que se quiere mirar |
| `locals NAME` | una variable local o un parámetro de ese marco |
| `print/d NAME` | una variable; `/d` para decimal |
| `x/d ADDRESS COUNT` | palabras de memoria |
| `watch NAME != VALUE` | detenerse cuando cambie una variable global |
| `quit` | salir |

### Una respuesta equivocada

[blast.cs](examples/ch16-debugging/blast.cs) hace estallar una bomba que debería quitar 10 puntos a cada uno de tres monstruos:

```csharp
class Monster
{
    public string Name;
    public int Health;

    public Monster(string name, int health)
    {
        Name = name;
        Health = health;
    }

    public void Hurt(int damage)
    {
        Health -= damage;
    }
}
```

```csharp
static class Program
{
    static int total;

    static void Blast(Monster[] monsters, int damage)
    {
        for (int i = 0; i < monsters.Length - 1; i++)
        {
            monsters[i].Hurt(damage);
            total += damage;
        }
    }

    static void Main()
    {
        var monsters = new[]
        {
            new Monster("bat", 12),
            new Monster("slime", 30),
            new Monster("ghost", 25),
        };
        Blast(monsters, 10);
        foreach (var m in monsters)
            Console.WriteLine($"{m.Name,-6}{m.Health,4}");
        Console.WriteLine($"damage done: {total}");
    }
}
```

![La pantalla de consola: bat 2, slime 20, ghost 25, damage done 20](images/ch16-blast.png)

El fantasma conserva sus 25. O no se llama a `Hurt` para él, o se llama y no hace nada. Un punto de ruptura en el bucle de `Blast` dice cuál de las dos. `--break=FILE:LINE` lo pone desde la línea de órdenes:

```sh
v32sim -q --fast -L src --source --max-frames=200 --break=blast.cs:35 -C sessions/loop.cmd bin/blast.v32
```

```text
# how often does the body of Blast's loop run?
# (the breakpoint is on the command line: --break=blast.cs:35)
continue
bt
locals l_i
continue
locals l_i
continue
```

```text
[break] 0x2000051B (blast.cs:35 in Program_Blast_s0)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
l_i = 0    (int, BP-1)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
l_i = 1    (int, BP-1)
```

El tercer `continue` ya no se detiene. El cuerpo se ejecutó con `i` igual a 0 y a 1, y no a 2: la condición dice `monsters.Length - 1`, y debería decir `monsters.Length`.

### Dentro de un método

El mismo programa enseña el resto de los comandos. [sessions/hurt.cmd](examples/ch16-debugging/sessions/hurt.cmd) se detiene en `Hurt`, lee el objeto, vuelve al llamador y después espera a que cambie `total`:

```sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/hurt.cmd bin/blast.v32
```

```text
# one call of Hurt, by the method's C name: step, look at the object, go back
break Monster_Hurt_s0
continue
next
locals l_damage
locals self
x/d 0x0010000D 3
finish
next
print/d Program_s_total
unbreak 0
watch Program_s_total != 10
continue
bt
quit
```

```text
[breakpoint] triggered on 0x200004D9 (blast.cs:22 in Monster_Hurt_s0)
[next] blast.cs:23 in Monster_Hurt_s0:     }
l_damage = 10    (int, BP+3)
self = 0x0010000D    (ptr, BP+2)
0x0010000D/d: 21
0x0010000E/d: 32
0x0010000F/d: 2
[finish] running until Monster_Hurt_s0 (blast.cs:23) returns
[finish] blast.cs:35 in Program_Blast_s0:             total += damage;
[next] blast.cs:34 in Program_Blast_s0:             monsters[i].Hurt(damage);
Program_s_total(0x0000001F)/d: 10
Watchpoint set: [Program_s_total] != 0x0000000A
[wpoint] triggered: [Program_s_total] != 0x0000000A (current: 0x00000014 vs 0x0000000A)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`self` es el `this` de C#, la dirección del objeto. Sus tres palabras son el tipo del objeto, una referencia al nombre y `Health`, 2: el murciélago, después del golpe. La dirección es la misma en cada ejecución de este programa, y otro programa coloca sus objetos en otro sitio, así que imprime primero `self`.

## Leer el C generado

`--keep-c` conserva junto al `.vbin` el C que escribió v32csharp:

```sh
v32csharp blast.cs -g --keep-c -o obj/blast.vbin      # obj/blast.c stays
```

`-o obj/blast.c` escribe el C y no pasa de ahí. Estas son la clase y dos de los métodos:

```c
struct Monster {
    const cs_type *t;
    cs_string * f_Name;
    int f_Health;
};
```

```c
static void Monster_Hurt(Monster * self, int l_damage)
{
#line 22 "blast.cs"
    (self->f_Health = (self->f_Health - l_damage));
}

static void Program_Blast(cs_array * l_monsters, int l_damage)
{
#line 32 "blast.cs"
    {
        int l_i = 0;
        for (; (l_i < (l_monsters->length - 1)); ++l_i) {
#line 34 "blast.cs"
            Monster_Hurt(((Monster * *)(l_monsters + 1))[cs_ck(l_monsters, l_i)], l_damage);
#line 35 "blast.cs"
            (Program_s_total = (Program_s_total + l_damage));
        }
    }
}
```

Una clase es una `struct` cuya primera palabra apunta a su tipo, que es lo que leen `is` y las llamadas virtuales. Un método es una función corriente que recibe el objeto como `self`. Un array es una cabecera seguida de sus elementos, y `cs_ck` comprueba el índice de camino a uno de ellos. Las líneas `#line` vienen de `-g`.

El C enseña lo que cuesta una línea de C#: una llamada oculta, la copia de una estructura, un objeto creado donde no se esperaba ninguno.

## Averiguar en qué se va el tiempo

Un fotograma tiene 250.000 ciclos ([capítulo 8](08-game-loop-and-scenes.es.md)). Mide antes de cambiar nada. Aquí el objeto de estudio es el scroller, compilado con `-g` y con `-DGODMODE`, para que la nave sobreviva a una partida larga dirigida por un guion:

```sh
cd ../scroller
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
    -g -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

El guion de las pulsaciones de botones está en [play.txt](examples/ch16-debugging/play.txt). Recorre los dos niveles.

### Fotograma a fotograma

`--frame-stats=FILE` escribe una fila por cada fotograma, e imprime un resumen al final:

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --frame-stats=frames.csv bin/scroller.v32
```

```text
[frame-stats] 4700 frames (first 0 skipped), csv frames.csv
[frame-stats] cpu: mean 15.74%  p95 28.59%  max 37.48%  frames at 100%: 0
[frame-stats] gpu: mean 37.70%  p95 41.43%  max 41.77%  frames at 100%: 0
```

`frames at 100%` es la cifra que importa: cada uno de esos llegó tarde. El CSV dice cuáles fueron los fotogramas caros, y `--input` con `--screenshot-at` enseña qué había en la pantalla en ese momento.

### Función por función

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --profile-by=function --profile-top=12 bin/scroller.v32
```

```text
# 184970081 instructions executed; hottest functions:
    17058091   9.2%    110 addresses  Level_DrawGround_s0  (from 0x200010E9)
    17036602   9.2%     22 addresses  cs_str_at  (from 0x200008B7)
    14569888   7.9%     16 addresses  cs_ck  (from 0x20000851)
    12459615   6.7%    119 addresses  World_ShotsVersus_Drone_s0  (from 0x20002B9C)
    10326260   5.6%     35 addresses  Box_ctor_new_s0  (from 0x200011CC)
     9736188   5.3%     33 addresses  Actor_get_Box_s0  (from 0x2000123A)
     7546932   4.1%      9 addresses  cs_nz_s0  (from 0x200036A6)
     7225370   3.9%    119 addresses  World_ShotsVersus_Tank_s0  (from 0x20002C72)
     6951268   3.8%    443 addresses  cs_wait_end_s0  (from 0x2000420B)
     6348132   3.4%     21 addresses  Pool_Drone_get_Item_s0  (from 0x20002709)
     5015612   2.7%     17 addresses  Box_ctor_s0  (from 0x200011B0)
     4316256   2.3%     21 addresses  Pool_Shot_get_Item_s0  (from 0x200023C7)
```

Destacan tres cosas:

- **Dibujar el suelo.** `Level_DrawGround` lee un carácter de una cadena por cada tile de la pantalla, y cada lectura es una llamada a `cs_str_at`, que comprueba la referencia (`cs_nz`) y el índice.
- **Cajas de colisión.** `Actor_get_Box`, `Box_ctor_new` y `Box_ctor` suman un 13,6%. El bucle que prueba los disparos contra los enemigos vuelve a pedir `shot.Box` para cada enemigo.
- **Comprobaciones de índice.** `cs_ck` por sí sola es un 7,9%.

Un método o una clase genéricos aparecen una vez por cada tipo con el que se usan: `ShotsVersus<T>` es `ShotsVersus_Drone` y `ShotsVersus_Tank`. La biblioteca de C no tiene etiquetas propias, así que sus instrucciones se cuentan en la etiqueta que la precede, que aquí es `cs_wait_end_s0`.

### Probar un cambio

El perfil sugiere dos cambios. En `World.ShotsVersus`, construir la caja del disparo una sola vez, fuera del bucle interior. El disparo no se mueve mientras se prueban los enemigos:

```csharp
Box box = shot.Box;
for (int j = 0; j < enemies.Size; j++)
{
    T enemy = enemies[j];
    if (!enemy.Alive || !box.Overlaps(enemy.Box)) continue;
```

En `Level`, guardar las filas como `char[][]`, para que leer un tile sea un acceso a un array y no una llamada:

```csharp
private readonly char[][] rows;

// in the constructor
this.rows = new char[rows.Length][];
for (int i = 0; i < rows.Length; i++) this.rows[i] = rows[i].ToCharArray();

// in DrawGround
char[] line = rows[row];
```

Cada uno se midió en una copia del juego, en los fotogramas de partida (del 60 al 4400):

| Scroller | ciclos de media | percentil 95 | peor fotograma |
|---|---|---|---|
| como en el capítulo 14 | 42.097 | 72.066 | 93.704 (37%) |
| la caja construida una vez | 40.000 | 63.717 | 78.202 (31%) |
| la caja una vez y `char[][]` | 38.304 | 61.730 | 76.252 (31%) |
| lo mismo, con `-O3` | 27.913 | 47.619 | 61.438 (25%) |

El primer cambio es una línea y le quita 15.000 ciclos al peor fotograma. El segundo gana mucho menos de lo que prometía su puesto en el perfil, porque el índice de un array también se comprueba. Mide cada cambio por separado. El juego de los ejemplos conserva el código más sencillo del capítulo 14: le sobra margen.

## El optimizador

`-O1`, `-O2`, `-O3` y `-Os` pasan el ensamblador por v32opt. El scroller, compilado de cada manera:

| Opciones | ciclos de media | percentil 95 | peor fotograma | programa, palabras |
|---|---|---|---|---|
| ninguna | 42.097 | 72.066 | 93.704 | 22.884 |
| `-O1` | 40.554 | 69.741 | 90.748 | 22.075 |
| `-O2` | 37.129 | 65.043 | 85.772 | 21.577 |
| `-O3` | 33.836 | 60.256 | 80.897 | 22.059 |
| `-Os` | 36.716 | 64.894 | 85.495 | 20.976 |

`-O3` quita un 20% a la media y un 14% al peor fotograma, y es la que hay que usar en un juego. `-Os` da el programa más pequeño.

El `bin/scrollerOpt.v32` que construye `Make.sh` no es lo mismo que `-O3`: pasa v32opt al ensamblador ya terminado y tiene una media de 37.020 ciclos. `-O2` y `-O3` dados a v32csharp escriben además la comprobación del índice en el propio código, en lugar de la llamada a `cs_ck`. Para publicar la versión más rápida, compila con `v32csharp -O3` y empaqueta `bin/scroller.v32`.

## Lo que cuestan las comprobaciones

`--no-bounds-check` omite las comprobaciones de índice de los arrays. `--null-checks` añade una prueba a cada acceso a un miembro, donde por omisión algunos quedan al azar ([capítulo 15](15-saves-and-errors.es.md)).

| Opciones | ciclos de media | peor fotograma | programa, palabras |
|---|---|---|---|
| ninguna | 42.097 | 93.704 | 22.884 |
| `--no-bounds-check` | 36.810 | 85.078 | 22.553 |
| `-O3` | 33.836 | 80.897 | 22.059 |
| `-O3 --no-bounds-check` | 29.928 | 74.448 | 21.493 |
| `--null-checks` | 75.597 | 163.435 | 27.103 |
| `-O3 --null-checks` | 64.350 | 145.914 | 25.458 |

Quitar las comprobaciones de índice ahorra alrededor de un octavo. Después, un índice equivocado lee o sobrescribe lo que haya ahí y el programa sigue adelante, así que hazlo solo con un juego que se haya jugado entero con las comprobaciones puestas, y solo si los fotogramas lo necesitan.

`--null-checks` cuesta mucho más: este juego pasa de un 37% de fotograma en el peor caso a un 65%. Desarrolla con ella mientras los fotogramas lo permitan, y publica sin ella.

## Llamar a C

Un método `static extern` marcado con `[Native("name")]` llama a la función de C de ese nombre. La función tiene que formar parte del C que compila v32cc, lo que en la práctica significa la biblioteca de C de Vircon32 y el entorno de ejecución:

```csharp
static class Clock
{
    [Native("get_time")] public static extern int SecondsToday();
}
```

`int`, `float` y las estructuras se pasan como sus tipos de C, y una referencia como un puntero al objeto tal como lo dispone el entorno de ejecución.

## Leer y escribir memoria

Vircon32 tiene un único espacio de direcciones de palabras de 32 bits: la RAM desde 0 y el programa del cartucho desde `0x20000000`. `v32.Peek(address)` lee una palabra y `v32.Poke(address, value)` escribe una:

```csharp
static class Program
{
    static void Main()
    {
        int t = Clock.SecondsToday();
        Console.WriteLine($"time     {t / 3600:D2}:{t / 60 % 60:D2}:{t % 60:D2}");

        const int ProgramRom = 0x20000000;          // where the cartridge's program starts
        Console.WriteLine($"rom      {v32.Peek(ProgramRom):X8}");

        const int Spare = 0x00300000;               // high in RAM: nothing here reaches it
        v32.Poke(Spare, 1234);
        Console.WriteLine($"ram      {v32.Peek(Spare)}");
    }
}
```

```sh
v32csharp native.cs -o obj/native.vbin --rom-xml=obj/native.xml && ./Make.sh
v32sim -r -q --fast --fixed-clock=2026,0,45296 --max-frames=62 bin/native.v32
```

`--fixed-clock` fija la fecha y la hora de la consola, para que la ejecución se pueda repetir:

```text
time     12:34:56
rom      4F600000
ram      1234
Press any key to continue
```

Nada comprueba la dirección. La RAM contiene las variables del programa en la parte baja, el heap por encima de ellas y la pila en lo alto, así que un `Poke` en una dirección inventada puede cambiar cualquiera de ellos. Ninguno de los dos métodos llega a los puertos de E/S: el camino al hardware son las clases de `Vircon32`.

← [15. Guardado y errores](15-saves-and-errors.es.md) · [Índice](README.es.md)

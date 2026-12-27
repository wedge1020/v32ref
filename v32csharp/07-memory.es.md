[English](07-memory.md) | **Español** | [Français](07-memory.fr.md)

# 7. Memoria

En .NET reservas memoria y el recolector de basura hace el resto. En Vircon32 tienes 4 millones de palabras de RAM, 250.000 ciclos por fotograma y ningún sistema operativo, y eliges, cuando v32csharp compila el programa, cómo se liberan los objetos: a mano, en bloque o con un recolector. Este capítulo describe los tres modos, muestra lo que reserva memoria sin parecerlo y mide lo que cuesta cada cosa. La unidad es la palabra de 32 bits.

Los programas están en [examples/ch07-memory/](examples/ch07-memory/). Miden con `v32.HeapUsed()`, las palabras en uso en el montón, y `Time.CycleCounter()`, los ciclos gastados desde que empezó el fotograma. Las cifras salen de la compilación sin optimizador; con él los ciclos son algo menos.

## Contenido

- [Los tres modos](#los-tres-modos)
- [Qué reserva memoria](#qué-reserva-memoria)
  - [Un List que crece](#un-list-que-crece)
- [malloc: libera tú](#malloc-libera-tú)
  - [Qué libera Delete](#qué-libera-delete)
  - [Lo que cuesta Delete](#lo-que-cuesta-delete)
- [arena: liberar en bloque](#arena-liberar-en-bloque)
- [gc: un recolector](#gc-un-recolector)
  - [Lo que cuesta una recolección](#lo-que-cuesta-una-recolección)
- [Un programa, tres modos](#un-programa-tres-modos)
- [Quedarse sin memoria](#quedarse-sin-memoria)
- [Qué modo para qué juego](#qué-modo-para-qué-juego)

## Los tres modos

| Opción | Los objetos se liberan | `v32.Delete` | Montón |
|---|---|---|---|
| `--alloc=malloc` (por defecto) | cuando llamas a `v32.Delete` | libera | el de la biblioteca de C |
| `--alloc=arena` | todos los creados desde una marca, con `v32.ArenaRelease` | no libera (aun así llama a `Dispose`) | un bloque |
| `--alloc=gc` | cuando nada los referencia | libera al momento | un bloque, con un recolector |

`--heap-words=N` fija el tamaño de la arena o del montón del recolector; por defecto es toda la memoria libre menos 131.072 palabras que se reservan para la biblioteca de C. El modo es también un símbolo del preprocesador, `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` o `V32CSHARP_GC`, así que un mismo fuente puede hacer lo correcto en cada uno.

Los campos estáticos y las locales de tipos por valor no están en el montón: un `int` o un `struct` ahí no cuesta nada «liberarlo».

## Qué reserva memoria

`new` reserva memoria, y también varias cosas que no dicen `new`: unir cadenas, interpolar, meter un valor en un `object` (boxing), una lambda que captura una local, `params`, un segundo controlador en un evento. [costs.cs](examples/ch07-memory/costs.cs) hace cada una 100 veces y divide.

| Operación | Palabras: malloc | arena | gc | Ciclos: malloc | arena | gc |
|---|---|---|---|---|---|---|
| `new Bullet()` (4 float, 1 bool) | 6 | 6 | 8 | 257 | 81 | 160 |
| `new int[16]` | 20 | 20 | 22 | 315 | 120 | 199 |
| `"enemy: " + name` | 17 | 17 | 19 | 384 | 189 | 268 |
| `$"HP {hp}"` | 10 | 10 | 12 | 1084 | 1055 | 1134 |
| `$"{name} HP {hp}/100"` | 20 | 20 | 22 | 1628 | 1599 | 1678 |
| `name.Substring(1)` | 9 | 9 | 11 | 376 | 181 | 260 |
| `object box = hp` | 2 | 2 | 4 | 251 | 74 | 153 |
| lambda que no captura nada | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda que captura una local | 4 | 3 | 7 | 475 | 121 | 288 |
| método como delegado (`scaler.Apply`) | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda que solo lee un campo de `this` | 0 | 0 | 0 | 30 | 30 | 30 |
| segundo `+=` en un evento, y luego `-=` | 5 | 5 | 7 | 1203 | 1359 | 1447 |
| llamada con `params` (3 valores) | 7 | 7 | 9 | 326 | 131 | 210 |
| `Video.Print(0, 340, $"HP {hp}")` | 0 | 0 | 0 | 1352 | 1356 | 1356 |

![costs.cs con --alloc=malloc](images/ch07-costs.png)

- Un objeto ocupa una palabra para su tipo más una por cada campo. Un array tiene 4 palabras delante de sus elementos, y una cadena tiene 5 palabras además de sus caracteres. El recolector añade 2 palabras a cada bloque. Con malloc, la biblioteca de C guarda además una cabecera por bloque, que `HeapUsed` no cuenta.
- **El texto pasado directamente a `Video.Print` o `Console.Write` no cuesta montón**: una cadena interpolada, también con `+ "x"` detrás, y el `ToString()` de un número o de un valor de enumeración. Se construye en una zona temporal que se reutiliza, así que dibujar `$"Score: {score}"` en cada fotograma es seguro en todos los modos. Guarda la misma cadena en un campo y es un objeto del montón. La zona temporal (16.384 palabras) se toma de la biblioteca de C la primera vez que hace falta.
- La interpolación es la cara en tiempo: de 1.000 a 1.700 ciclos. Construye la cadena del marcador cuando cambie el valor, o imprímela directamente.
- Una lambda es gratis salvo que capture una **local** o un parámetro. El delegado que crea no es un objeto, así que con malloc no se puede liberar lo que capturó: crea esas lambdas una vez, no en cada fotograma.
- `foreach` sobre un array, `List` o `Dictionary` no reserva nada. Llamar a un iterador reserva una vez (10 palabras para uno muy pequeño), y sus pasos no reservan nada.

`s += "ab"` diez veces deja 153 palabras atrás: cada paso crea una cadena nueva y más larga y conserva las viejas. v32csharp avisa cuando una cadena creada en un bucle no se libera nunca:

```text
warn.cs:2: warning: this string is allocated in a loop and never freed (-Wno-alloc)
warn.cs:2: note: with --alloc=malloc (the default) nothing frees it: pass it straight to Console.Write or Video.Print (which use scratch space), free it with v32.Delete, or use --alloc=gc or --alloc=arena
```

> [!NOTE]
> Lee `v32.HeapUsed()` en una variable antes de ponerlo en una cadena interpolada. Mientras se construye el texto, su búfer puede estar también en el montón.

### Un List que crece

Un `List<T>` empieza con sitio para 4 y se duplica cuando se llena, copiándolo todo. [grow.cs](examples/ch07-memory/grow.cs) añade 200 números a una lista nueva y a una creada con `new List<int>(200)`:

```text
200 Adds             grows  words  cycles  worst Add
new List<int>()          6    252   44206       9703
new List<int>(200)       0      0   22819         65
```

Eso es con malloc. La arena no puede devolver los búferes viejos, así que allí la lista que crece usó 528 palabras. La lista con la capacidad fijada tarda la mitad, y ningún `Add` suyo cuesta más de 65 ciclos. Da a una lista la capacidad que vaya a necesitar.

## malloc: libera tú

En el modo por defecto cada objeto vive hasta que llamas a `v32.Delete`, o hasta que se apaga la consola.

### Qué libera Delete

`v32.Delete(x)` llama a `Dispose()` si `x` es `IDisposable`, y luego libera `x`. `v32.Free(x)` solo libera.

| Borras | Qué se libera | Qué no |
|---|---|---|
| un objeto | el objeto | lo que referencian sus campos |
| un array | el array | los objetos que contiene |
| un `List`, `Dictionary`, `Queue`, `Stack` | la colección y su almacenamiento | los elementos |
| un `StringBuilder` | el constructor y su búfer | |
| una cadena | la cadena | (un literal se deja en paz) |

`using var sb = new StringBuilder();` solo llama a `Dispose()`: el búfer desaparece, y las 3 palabras del constructor se quedan.

Tres errores que evitar, de los que la consola no informa: usar un objeto después de borrarlo (sus palabras se volverán a entregar), borrarlo dos veces y borrar una cadena que otra cosa aún guarda. Un método de cadena que no cambia nada devuelve la **misma** cadena, como en .NET: después de `var t = s.Substring(0);`, `t` y `s` son un solo objeto, y borrar `t` borra `s`.

### Lo que cuesta Delete

`v32.Delete` cuesta unos 300 ciclos, más o menos como `new`, haya los objetos que haya en el montón. [delete.cs](examples/ch07-memory/delete.cs) crea y borra un objeto pequeño mientras otros siguen vivos:

```text
live objects     new    Delete
           0     262       455
         100     281       295
         500     281       295
        1000     281       295
        2000     281       295
```

El primer borrado de un programa cuesta algo más, una sola vez. Cien objetos creados y borrados en un fotograma gastan alrededor de una cuarta parte de él, así que liberar las cosas según mueren durante la partida está bien. Una [reserva](06-classes-and-collections.es.md#una-reserva-genérica) cuesta todavía menos, porque ni reserva ni libera.

## arena: liberar en bloque

Con `--alloc=arena` todo sale de un bloque, un objeto detrás de otro, que es la forma más rápida de reservar. Nada se libera por separado. `v32.ArenaMark()` recuerda por dónde va la arena, y `v32.ArenaRelease(mark)` libera todo lo reservado desde entonces, en un solo paso, sean cuantos sean los objetos. [arena.cs](examples/ch07-memory/arena.cs):

```csharp
static void Frame(int frame)
{
    int mark = v32.ArenaMark();
    var particles = new List<Particle>();
    for (int i = 0; i < 10; i++)
        particles.Add(new Particle { X = i, Y = frame });
    Console.WriteLine($"  frame {frame}: {v32.HeapUsed()} words in use");
    v32.ArenaRelease(mark);
}
```

```text
level loaded: 315 words in use
  frame 1: 388 words in use
  frame 2: 388 words in use
  frame 3: 388 words in use
between frames: 315 words in use
level over: 11 words in use
history holds 99,99,99,99,99,99,99,99
```

Una marca al empezar un nivel y otra al empezar un fotograma cubren la mayoría de los juegos. Una liberación no llama a `Dispose()`.

> [!WARNING]
> Liberar suelta todo lo más nuevo que la marca, también lo que un objeto **más viejo** obtuvo después de ella. La última línea de arriba es ese error: `history` es una lista creada antes de la marca, creció después, y su nuevo almacenamiento se liberó y luego se reutilizó.
>
> ```csharp
> int inside = v32.ArenaMark();
> for (int i = 0; i < 8; i++) history.Add(i);       // the list grows: new storage
> v32.ArenaRelease(inside);                          // and it is gone
> var other = new int[16];
> for (int i = 0; i < 16; i++) other[i] = 99;        // the same words
> ```
>
> Da a las colecciones de larga vida su capacidad antes de la primera marca, y no guardes cadenas u objetos nuevos en campos de larga vida entre una marca y su liberación.

## gc: un recolector

Con `--alloc=gc` un recolector de marcado y barrido libera lo que nada referencia: escribes C# como siempre. Se ejecuta dentro de una reserva, cuando las palabras reservadas desde la última pasada superan `--gc-threshold` (por defecto, una cuarta parte del montón) o cuando el montón no tiene sitio, y cuando llamas a `v32.GCCollect()`. Busca referencias en los campos estáticos, en la pila y en los registros, y es conservador: un número que casualmente parece la dirección de un objeto mantiene vivo ese objeto. No llama a `Dispose()`.

### Lo que cuesta una recolección

[collect.cs](examples/ch07-memory/collect.cs) cronometra una recolección con distintas cosas vivas:

```text
live on the heap                     words    cycles
nothing                                  0      2209
100 objects with a reference           500     12274
1000 objects with a reference         5005    102423
4000 objects with a reference        20005    402423
1000 objects with none, in array      6011     66587
one int[100000]                     100016      2519
1000 dead objects: 5010 words -> 10, 59315 cycles
```

- Cuenta unos **100 ciclos por cada objeto vivo** que tenga referencias. 1.000 de ellos son menos de medio fotograma; 4.000 son más de uno y medio.
- Las cadenas, los arrays de números y los objetos sin campos de referencia se conservan pero nunca se leen, así que un mapa o una tabla grandes no cuestan casi nada.
- Los objetos muertos también cuestan, al barrerlos: aquí unos 60 ciclos cada uno.

Una recolección que no cabe en lo que queda del fotograma es un fotograma perdido. `v32.GCIdle(words)` recoge solo si se han reservado al menos esas palabras desde la última vez, y dice si lo hizo: llámalo donde una pausa no se vea, en un fundido, un menú o un cambio de nivel, y la recolección automática llegará pocas veces.

```csharp
v32.GCIdle(20000);      // at the end of a level
```

`v32.GCCount()` cuenta las recolecciones hechas hasta ahora.

## Un programa, tres modos

[waves.cs](examples/ch07-memory/waves.cs) combate 100 oleadas. Cada oleada crea una lista de 50 enemigos con nombre, suma sus puntos de vida y la suelta. Un mismo fuente sirve para los tres modos:

```csharp
#if V32CSHARP_ARENA && !LEAK
            int mark = v32.ArenaMark();
#endif
            total += Fight(wave);
#if V32CSHARP_ARENA && !LEAK
            v32.ArenaRelease(mark);
#endif
```

y, al final de `Fight`:

```csharp
#if V32CSHARP_MALLOC && !LEAK
        foreach (Enemy e in enemies)
        {
            v32.Delete(e.Name);
            v32.Delete(e);
        }
        v32.Delete(enemies);
#endif
```

`-DLEAK` deja fuera la liberación. La compilación gc usa `--gc-threshold=20000` para que haya recolecciones durante la ejecución.

```sh
$ v32csharp waves.cs --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=arena -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=gc --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

| Compilación | Montón tras la oleada 100 (palabras) | Ciclos de una oleada, normal | Peor oleada | Recolecciones |
|---|---|---|---|---|
| malloc, con borrados | 16.384 (la zona temporal) | unos 135.000 | 153.795 | |
| malloc, `-DLEAK` | 108.608 y creciendo | crece desde 106.000 | 299.130 | |
| arena, con liberaciones | 0 | unos 80.000 | 86.492 | |
| arena, `-DLEAK` | 98.300 y creciendo | unos 80.000 | 86.467 | |
| gc | sube y baja, unas 20.000 como mucho | de 90.000 a 135.000 | 232.293 | 5 |

La arena es la más rápida y la más fácil de hacer bien aquí, porque nada sobrevive a su oleada. Borrar uno a uno cuesta por oleada más de una vez y media, pero se mantiene igual de oleada en oleada y cabe de sobra en un fotograma. El recolector no necesita código y lo paga con alguna oleada desigual de vez en cuando. Olvidarse de borrar es lo peor: el montón crece sin parar, y la misma oleada tarda cada vez más, hasta que ya no cabe en un fotograma.

## Quedarse sin memoria

Sin memoria libre, el programa se detiene:

```sh
$ v32csharp waves.cs --alloc=arena --heap-words=4096 -DLEAK -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

```text
after wave    heap words
         1           937
Out of memory
Press any key to continue
```

`--heap-words` admite de 1.024 a 3.000.000. Para vigilar una fuga mientras desarrollas, dibuja `v32.HeapUsed()` en una esquina de la pantalla: en un juego que está en orden vuelve al mismo valor cada vez que vuelves al mismo sitio.

## Qué modo para qué juego

| Tu juego | Modo | Cómo |
|---|---|---|
| Reparto fijo: Pong, Snake, un rompecabezas | malloc (por defecto) | crea todo durante la carga; imprime el marcador directamente; no borres nada |
| Muchas cosas de vida corta: un juego de disparos | malloc | reservas para balas, enemigos y chispas; `v32.Delete` a lo demás que sueltes, cuando lo sueltes |
| Niveles o escenas que se tiran enteros | arena | una marca al empezar un nivel, una liberación al terminar; una segunda marca por fotograma si necesitas objetos temporales |
| Muchas cadenas y objetos con vidas mezcladas: un RPG, una aventura de texto | gc | mantén pocos objetos vivos con referencias; `GCIdle` en fundidos y menús |
| Una herramienta o un programa de prueba | gc | ni una línea de código para la memoria |

Sea cual sea el modo, un juego que no reserva nada mientras se juega no tiene ningún problema de memoria.

---

← [6. Clases y colecciones](06-classes-and-collections.es.md) · [Índice](README.es.md) · [8. Bucle de juego y escenas](08-game-loop-and-scenes.es.md) →

[English](13-tutorial-snake.md) | **Español** | [Français](13-tutorial-snake.fr.md)

# 13. Tutorial: Snake

El segundo juego: Snake sobre una cuadrícula, con manzanas que hacen la serpiente más larga y más rápida, un ordenador que juega una demostración, una pausa y una tabla de puntuaciones máximas con tres iniciales, guardada en la tarjeta de memoria. Pong trataba del movimiento en fracciones de píxel; Snake trata de datos: una cola para el cuerpo, una cuadrícula, un pequeño tipo por valor para una celda y una tabla que tiene que sobrevivir a que se apague la consola.

Las reglas y los números son los del Snake de las series de [V32BASIC](../V32BASIC/11-tutorial-snake.es.md) y [v32cc](../v32cc/11-tutorial-snake.es.md). Los códigos fuente están en [examples/snake/](examples/snake/README.es.md).

![SNAKE en grandes letras verdes, el menú PLAY y DEMO con una manzana junto a PLAY, una tabla de cinco puntuaciones máximas y la línea NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch13-title.png)

## Contenido

- [El diseño](#el-diseño)
- [Los recursos](#los-recursos)
- [Paso 1: una serpiente que gira](#paso-1-una-serpiente-que-gira)
  - [Una celda y una dirección](#una-celda-y-una-dirección)
  - [El cuerpo como una cola](#el-cuerpo-como-una-cola)
  - [Una cola de giros](#una-cola-de-giros)
  - [Dibujar la serpiente](#dibujar-la-serpiente)
- [Paso 2: manzanas, crecimiento y velocidad](#paso-2-manzanas-crecimiento-y-velocidad)
  - [La cuadrícula de ocupación](#la-cuadrícula-de-ocupación)
  - [Colocar una manzana con justicia](#colocar-una-manzana-con-justicia)
- [Paso 3: el juego completo](#paso-3-el-juego-completo)
  - [Los estados](#los-estados)
  - [El jugador controlado por el ordenador](#el-jugador-controlado-por-el-ordenador)
  - [La tabla de puntuaciones máximas](#la-tabla-de-puntuaciones-máximas)
  - [La introducción del nombre](#la-introducción-del-nombre)
  - [La tarjeta de memoria](#la-tarjeta-de-memoria)
- [Probar la tarjeta sin una persona](#probar-la-tarjeta-sin-una-persona)
- [Lo que reserva](#lo-que-reserva)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El diseño

El tablero mide 32 x 17 celdas de 20 x 20 píxeles: 640 x 340, bajo una franja de 20 píxeles para la puntuación. La serpiente avanza una celda cada vez, cada pocos fotogramas; la cruceta la hace girar. Una manzana la alarga 3 celdas, suma 10 puntos más el nivel y, cada dos manzanas, la acelera un fotograma, desde 12 fotogramas por paso (5 pasos por segundo) hasta 5 (12 por segundo). Una pared o su propio cuerpo la matan. Una puntuación que supera alguna de la tabla de cinco pide tres iniciales, y la tabla se guarda en la tarjeta de memoria.

| Tipo | Qué es |
|---|---|
| `Cell` | un `readonly struct`: una columna y una fila |
| `Dir`, `State`, `Ending`, `StepResult`, `CardStatus` | enums |
| `Board` | una clase estática: el tamaño de la cuadrícula y el dibujo |
| `Snake` | el cuerpo, la cuadrícula que ocupa y los giros en espera |
| `Bot` | el jugador controlado por el ordenador |
| `HighScores`, `NameEntry` | la tabla con su archivo, y las tres letras |
| `Game` | la máquina de estados y las reglas |

## Los recursos

`make_assets.py` escribe `assets/snake.png`, de 128 x 64, y cuatro sonidos. Cada imagen es una celda de 20 x 20, dibujada en blanco (la tiñe el color de multiplicación), salvo la manzana, que es roja:

| Región | Dónde | Qué |
|---|---|---|
| cabeza | (0, 0)-(19, 19) | mirando a la derecha, con dos ojos |
| cuerpo | (24, 0)-(43, 19) | un cuadrado redondeado |
| cola | (48, 0)-(67, 19) | con la punta a la derecha |
| manzana | (72, 0)-(91, 19) | con sus propios colores |
| cabeza muerta | (0, 24)-(19, 43) | con los ojos en cruz |

Cada una tiene el punto de anclaje en su centro, así que se dibuja en el centro de su celda y gira alrededor de ese centro.

## Paso 1: una serpiente que gira

[snake1.cs](examples/snake/snake1.cs) tiene una serpiente que se mueve, gira y crece al pulsar A. Una pared la hace empezar de nuevo.

![El tablero con una serpiente corta que va del verde oscuro de la cola al verde claro de la cabeza, y la línea D-PAD STEERS A GROWS LENGTH 6](images/ch13-step1.png)

### Una celda y una dirección

Las cuatro direcciones son un enum cuyo orden se usa en la aritmética: en el sentido de las agujas del reloj desde la derecha, de modo que +1 es un giro a la derecha, +2 una inversión, y la cabeza se gira un cuarto de vuelta por cada una.

```csharp
enum Dir { Right, Down, Left, Up }
```

Una celda son dos números que se copian, se comparan y se devuelven, lo que la convierte en un struct:

```csharp
readonly struct Cell
{
    public readonly int X, Y;
    public Cell(int x, int y) { X = x; Y = y; }

    public bool Inside => X >= 0 && X < Board.Width && Y >= 0 && Y < Board.Height;

    // the next cell in a direction
    public Cell Toward(Dir d) => d switch
    {
        Dir.Right => new Cell(X + 1, Y),
        Dir.Down => new Cell(X, Y + 1),
        Dir.Left => new Cell(X - 1, Y),
        _ => new Cell(X, Y - 1)
    };
```

Un struct vive donde se declara: `new Cell(…)` no reserva nada ([capítulo 7](07-memory.es.md)). `Cell` además sobrecarga `==` y `!=`.

### El cuerpo como una cola

Un paso añade una celda en la cabeza y quita una en la cola. Eso es una cola, y `Queue<Cell>` lo es: por dentro, un búfer circular que no mueve ningún elemento cuando se añade o se quita uno. La cola de la serpiente es `Peek()`. Una cola no muestra su elemento más nuevo, así que la serpiente guarda ella misma `Head`:

```csharp
    void Add(Cell c)
    {
        _body.Enqueue(c);
        Head = c;
    }
```

```csharp
        if (_grow > 0)
            _grow--;
        else
            _body.Dequeue();
        Add(next);
```

Crecer no es una operación aparte: un paso que no saca nada de la cola deja la serpiente una celda más larga.

### Una cola de giros

La serpiente se mueve cada 12 fotogramas, pero en esos 12 fotogramas se pueden pulsar dos direcciones: yendo a la derecha, DOWN y luego LEFT, para volver una fila más abajo. Si solo contara la última pulsación, ganaría LEFT, y LEFT es una inversión, así que se perderían las dos. Por eso los giros esperan en una segunda cola, dos como mucho, y cada uno nuevo se compara con la dirección que la serpiente *tendrá*:

```csharp
    public bool Turn(Dir d)
    {
        Dir last = _turns.Count > 0 ? _lastAsked : Heading;
        if (d == last || d == Back(last) || _turns.Count >= MaxTurns) return false;
        _turns.Enqueue(d);
        _lastAsked = d;
        return true;
    }
```

Cada paso toma el giro más antiguo: `if (_turns.Count > 0) Heading = _turns.Dequeue();`. La cruceta se lee con `IsPressed`, así que mantener una dirección pide un solo giro ([capítulo 10](10-input.es.md)).

### Dibujar la serpiente

`foreach` sobre una cola va del elemento más antiguo al más nuevo, es decir, de la cola a la cabeza:

```csharp
        foreach (Cell c in _body)
        {
            if (i == 1)
                // the tail points away from the cell in front of it
                Board.DrawTail(tail, Between(c, tail), Color.RGB(40, 150, 90));
            if (i > 0 && i < n - 1)
                Board.DrawBody(c, Color.RGB(40 + 130 * i / n, 150 + 105 * i / n, 90 + 30 * i / n));
            i++;
        }
        Board.DrawHead(Head, Heading, Color.RGB(170, 255, 120));
```

El color pasa del de la cola al de la cabeza con números enteros; multiplicar antes de dividir conserva la precisión. La cabeza y la cola van giradas: se fija un ángulo y se dibuja la región rotada ([capítulo 9](09-graphics.es.md)):

```csharp
        Video.SetDrawingAngle((int)facing * QuarterTurn);
        Video.DrawRegionRotatedAt(c.X * CellSize + CellSize / 2, Top + c.Y * CellSize + CellSize / 2);
```

## Paso 2: manzanas, crecimiento y velocidad

[snake2.cs](examples/snake/snake2.cs) añade una clase `Game` con una manzana, una puntuación, un nivel y el aumento de velocidad, y hace sólido el cuerpo. Morir sigue empezando de nuevo.

![Una serpiente de seis celdas yendo a la derecha después de comer, una manzana nueva arriba, y SCORE 11, LENGTH 6 y LEVEL 1 en la franja](images/ch13-step2.png)

La velocidad y el nivel salen los dos del número de manzanas comidas, así que no hay que mantener nada más a la par:

```csharp
    int Level => _foods / FoodsPerLevel + 1;
    int StepFrames => Math.Max(StepStart - _foods / FoodsPerLevel, StepMin);
```

### La cuadrícula de ocupación

¿La celda de delante es parte de la serpiente? La cola podría responder recorriendo el cuerpo entero. Una matriz de dos dimensiones responde al instante:

```csharp
    readonly bool[,] _occupied = new bool[Board.Height, Board.Width];
```

`Add` marca el elemento de la nueva cabeza, y un paso que saca la cola borra el de la cola. La cola conoce el orden de las celdas, la cuadrícula sabe cuáles están ocupadas. Hay un caso sutil:

```csharp
    public bool CanEnter(Cell c)
    {
        if (!c.Inside) return false;
        return !_occupied[c.Y, c.X] || (_grow == 0 && c == _body.Peek());
    }
```

La celda en la que está ahora la cola de la serpiente estará libre cuando llegue la cabeza, porque la cola se mueve en el mismo paso, a menos que la serpiente esté creciendo. Una serpiente que persigue su propia cola en un cuadrado cerrado es legal.

### Colocar una manzana con justicia

Cada celda libre debe tener la misma probabilidad. Probar celdas al azar hasta dar con una libre tarda cada vez más a medida que se llena el tablero. Mejor contar las celdas libres, elegir un número menor que esa cuenta y recorrer el tablero hasta él:

```csharp
    bool PlaceFood()
    {
        int free = Board.Width * Board.Height - _snake.Length;
        if (free <= 0) return false;
        int n = _random.Next(free);
        for (int y = 0; y < Board.Height; y++)
        {
            for (int x = 0; x < Board.Width; x++)
            {
                if (!_snake.IsTaken(x, y) && n-- == 0)
                {
                    _food = new Cell(x, y);
                    return true;
                }
            }
        }
        return false;
    }
```

Devuelve `false` cuando la serpiente llena el tablero, lo que termina la partida.

## Paso 3: el juego completo

[snake.cs](examples/snake/snake.cs) es el juego terminado. Los pasos 1 y 2 están en él casi como eran; el resto son los estados, el jugador controlado por el ordenador, el sonido, las puntuaciones y la tarjeta.

![Una serpiente de 54 celdas que serpentea por el tablero, con SCORE 259, LENGTH 54 y LEVEL 9](images/ch13-play.png)

### Los estados

| Estado | Qué ocurre | Pasa a |
|---|---|---|
| `Title` | el menú (PLAY, DEMO), la tabla y lo que contiene la tarjeta | `Play` con START o A |
| `Play` | el juego, con una persona o con el ordenador | `Paused` con START, `Dying` al chocar |
| `Paused` | el tablero bajo un velo oscuro | `Play` con START |
| `Dying` | la serpiente muerta parpadea en rojo 75 fotogramas | `Entry`, `GameOver`, o `Title` tras una demostración |
| `Entry` | tres iniciales para una nueva puntuación máxima | `GameOver` |
| `GameOver` | qué pasó, la puntuación y la tabla | `Title` con START o A |

`ChangeState` prepara cada estado, y sabe que volver de una pausa no es una partida nueva:

```csharp
            case State.Play:
                if (_state != State.Paused) NewGame();      // a pause is not a new game
                break;
```

Los cuatro botones de la cruceta y las cuatro direcciones son dos matrices paralelas, que solo se leen cuando juega una persona:

```csharp
        if (!_demo)
            for (int i = 0; i < Buttons.Length; i++)
                if (Gamepad.IsPressed(Buttons[i]) && _snake.Turn(Directions[i]))
                    Sfx.Turn(_random);
```

### El jugador controlado por el ordenador

El ordenador de la demostración mira un paso por delante: entre seguir recto, girar a la derecha y girar a la izquierda, toma el movimiento que no lo mata y termina más cerca de la manzana, contando celdas en horizontal y en vertical.

```csharp
        for (int i = 0; i < 3; i++)
        {
            Dir d = i switch
            {
                0 => snake.Heading,
                1 => Snake.Right(snake.Heading),
                _ => Snake.Left(snake.Heading)
            };
            Cell next = snake.Head.Toward(d);
            if (snake.CanEnter(next) && next.DistanceTo(food) < bestDistance)
            {
                bestDistance = next.DistanceTo(food);
                best = d;
            }
        }
```

El `<` hace que seguir recto, que se prueba primero, gane los empates. La elección del ordenador pasa por el mismo `Turn` que la de una persona, así que no puede hacer nada que una persona no pudiera. Como solo mira un paso por delante, antes o después se mete en callejones sin salida, que es lo que quiere una demostración: partidas que terminan.

### La tabla de puntuaciones máximas

Una entrada es un nombre y una puntuación, y la tabla es una matriz de cinco structs, la mejor primero:

```csharp
struct ScoreEntry
{
    public string Name;
    public int Score;
}
```

El puesto de una puntuación nueva es la primera entrada a la que supera (un empate no desplaza a una puntuación más antigua). Al insertarla, las entradas de debajo bajan un puesto, lo que copia los structs, y la última se cae:

```csharp
    public void Insert(int place, char[] name, int score)
    {
        v32.Free(_entries[Count - 1].Name);         // the one that falls off the table
        for (int i = Count - 1; i > place; i--)
            _entries[i] = _entries[i - 1];
        _entries[place].Name = new string(name);
        _entries[place].Score = score;
    }
```

`new string(name)` reserva memoria, así que se libera el nombre que sale de la tabla. Los cinco nombres iniciales son literales, que `v32.Free` deja en paz.

La tabla se imprime con `Video.Print`. Este lee su cadena y no la guarda, así que estas cadenas interpoladas no cuestan memoria que haya que liberar. El formato `,5` alinea la puntuación a la derecha en cinco columnas:

```csharp
            Video.Print(264, line, entry.Name);
            Video.Print(366, line, $"{entry.Score,5}");     // right-aligned in 5 columns
```

### La introducción del nombre

![NEW HIGH SCORE en dorado, SCORE 240 PLACE 1 y tres grandes letras AAA con una barra dorada bajo la primera](images/ch13-entry.png)

Las iniciales son un `char[]`, por el que se puede avanzar con aritmética. UP suma uno y DOWN resta uno, y los dos dan la vuelta entre la A y la Z:

```csharp
        Letters[_cursor] = (char)('A' + (Letters[_cursor] - 'A' + by + 26) % 26);
```

Una letra sigue cambiando mientras se mantiene UP o DOWN, tras una breve espera, como la repetición de un teclado. `IsPressed` e `IsHeld` no pueden decir cuánto tiempo lleva pulsado un botón, pero los contadores en bruto sí: `Gamepad.Up()` es el número de fotogramas que lleva pulsado.

```csharp
    static bool Repeats(int framesHeld) =>
        framesHeld == 1 || (framesHeld >= 20 && (framesHeld - 20) % 6 == 0);
```

RIGHT e LEFT se mueven entre las letras, A pasa a la siguiente y termina en la última, y START termina al momento.

### La tarjeta de memoria

El programa da nombre a sus datos guardados al principio:

```csharp
#saveid "v32cs snake"
```

La tabla va a un archivo, `SCORES1`, como un `int[]`: por cada entrada su puntuación y sus tres letras, y después una suma de comprobación, 21 palabras en total. Si una versión posterior guarda la tabla de otra forma, usa un nombre de archivo nuevo y nunca lee mal uno antiguo. El [capítulo 15](15-saves-and-errors.es.md) tiene la clase `MemoryCard` completa.

Al empezar, el juego lee la tarjeta y decide lo que es:

```csharp
        switch (MemoryCard.State())
        {
            case CardState.None: Status = CardStatus.None; return;
            case CardState.Blank: Status = CardStatus.Blank; return;
            case CardState.Foreign: Status = CardStatus.Foreign; return;
        }
        if (!MemoryCard.Exists(FileName))
        {
            Status = CardStatus.Blank;              // this game's card, with no table yet
            return;
        }

        Status = CardStatus.Damaged;
        int[] file = MemoryCard.Load(FileName);     // a new array: ours to delete
        if (file == null) return;
        if (file.Length == Words && file[Words - 1] == Checksum(file))
        {
            int k = 0;
            for (int i = 0; i < Count; i++)
            {
                _entries[i].Score = file[k++];
                for (int j = 0; j < NameLength; j++)
                    _letters[j] = (char)file[k++];
                v32.Free(_entries[i].Name);
                _entries[i].Name = new string(_letters);
            }
            Status = CardStatus.Loaded;
        }
        v32.Delete(file);
```

La pantalla de título dice cuál ha sido, con una expresión switch de `CardStatus` a una frase. Dos reglas merecen copiarse en cualquier juego que guarde datos:

- **Comprueba antes de usar.** La tabla sustituye a los valores por defecto solo cuando el archivo tiene la longitud correcta y su suma de comprobación coincide. Una tarjeta dañada nunca deja media tabla en el juego.
- **No escribas nunca en una tarjeta que no es tuya.** El propio `MemoryCard` se niega a escribir en la tarjeta de otro juego, y `Save` devuelve `false` cuando la tabla no ha llegado, con el motivo en `MemoryCard.Error()`.

```csharp
        if (MemoryCard.Save(FileName, _file))
        {
            Status = CardStatus.Loaded;
            return true;
        }
        if (MemoryCard.Error() == CardError.NoCard) Status = CardStatus.None;
        else if (MemoryCard.Error() == CardError.Foreign) Status = CardStatus.Foreign;
        return false;
```

La suma de comprobación es un número calculado a partir de las otras veinte palabras. El `% 65521` de cada paso mantiene `sum * 31` lejos del límite de 32 bits:

```csharp
        int sum = 23063;
        for (int i = 0; i < Words - 1; i++)
            sum = (sum * 31 + file[i]) % 65521;
        return sum;
```

## Probar la tarjeta sin una persona

Las partidas de la demostración no entran en la tabla, porque nadie las ha jugado. Un símbolo del preprocesador cambia eso para las pruebas:

```csharp
#if DEMOSAVES
    const bool DemoSaves = true;
#else
    const bool DemoSaves = false;
#endif
```

`-DDEMOSAVES` lo define, y `Make.sh` conserva la opción. Con una tarjeta vacía (una creada por Vircon32, o `mkcart.py --blank-card` de la carpeta `tests/` de v32csharp) y A pulsado cada 50 fotogramas, una demostración sigue a otra, cada buena puntuación entra como AAA y se guarda:

```sh
$ v32csharp snake.cs -DDEMOSAVES -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 -I .../v32csharp/tests/mkcart.py --blank-card card.memc
$ A=$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")
$ v32sim -r -q --fast --fixed-clock --max-frames=20000 -M card.memc --input="DOWN@20,$A" bin/snaketest.v32
```

DOWN en el título elige DEMO. Después A empieza cada demostración, termina cada introducción de nombre y sale de cada pantalla de fin de partida. Tras la ejecución, el juego real, arrancado con la misma tarjeta, carga la tabla:

```sh
$ v32sim -r -q --fast --max-frames=62 -M card.memc --screenshot-at=30 bin/snake.v32
```

![La pantalla de título con cinco puntuaciones AAA de 320 a 104, y SCORES LOADED FROM THE MEMORY CARD](images/ch13-loaded.png)

Cambia un byte de una puntuación en `card.memc` y vuelve a ejecutarlo: la suma de comprobación ya no coincide, y el juego lo dice.

![La pantalla de título con la tabla inventada de ACE a EEL, y CARD DATA DAMAGED: STARTING A NEW TABLE en ámbar](images/ch13-damaged.png)

Sin `-M` la ranura está vacía y el título dice NO MEMORY CARD, como en la primera imagen de este capítulo.

## Lo que reserva

El juego se compila con la opción por defecto, `--alloc=malloc`. Los objetos y las matrices se crean una vez. Lo que ocurre después está acotado:

- La `Queue<Cell>` del cuerpo duplica su matriz cuando una serpiente es más larga que nunca, y libera la anterior. Una partida nueva llama a `Clear`, que conserva la matriz.
- Un nombre nuevo en la tabla sustituye a uno que se libera.
- La matriz de `MemoryCard.Load` se borra en cuanto se ha leído.
- Las cadenas para `Video.Print` son temporales.

Con `v32.HeapUsed()` impreso en pantalla, como en el [capítulo 12](12-tutorial-pong.es.md), una ejecución de partidas de demostración con `-DDEMOSAVES` mostró 17124 palabras en el título, 17407 tras 20.000 fotogramas, y 17407 en todas las comprobaciones hasta el fotograma 100.000.

## Lo que cuesta

De las estadísticas de fotogramas de la ejecución de demostración de 20.000 fotogramas de arriba (`snaketest.v32` y `snaketestOpt.v32`, que juegan partidas distintas porque la semilla incluye el contador de ciclos):

| CPU por fotograma | normal | `Opt` |
|---|---|---|
| media | 5,2% | 5,1% |
| el 95% de los fotogramas por debajo de | 9,6% | 9,6% |
| el peor | 31,4% | 32,0% |

Los peores fotogramas son raros y caben de sobra en el presupuesto de un fotograma. Entre los corrientes, el texto es una parte grande: las pantallas de título y de fin de partida dibujan unas veinte líneas.

## Compílalo y ejecútalo

```sh
$ cd examples/snake
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Pon una tarjeta de memoria en la consola para conservar las puntuaciones máximas.

## Ideas para ampliarlo

- **Paredes que dan la vuelta.** Haz que `Toward` dé la vuelta al tablero, y enseña a `Between` a apuntar la cola a través del borde.
- **Una demostración más lista.** Haz que `Bot` cuente las celdas libres que aún podría alcanzar tras cada movimiento (un relleno por difusión sobre la cuadrícula), y evite los movimientos que dejen demasiado pocas.
- **Obstáculos.** Marca rocas como ocupadas al empezar cada nivel; la serpiente, la manzana y el ordenador las respetan sin más cambios.
- **Dos serpientes.** `Snake` es una clase: crea dos, una por mando.
- **Un nombre más largo.** `NameLength` se usa en todos los sitios donde está el nombre; cambia también el nombre del archivo, porque el archivo antiguo ya no tiene la longitud correcta.

---

← [12. Tutorial: Pong](12-tutorial-pong.es.md) · [Índice](README.es.md) · [14. Tutorial: Scroller](14-tutorial-scroller.es.md) →

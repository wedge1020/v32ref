[English](12-tutorial-pong.md) | **Español** | [Français](12-tutorial-pong.fr.md)

# 12. Tutorial: Pong

El primer juego completo: Pong para uno o dos jugadores, con un ordenador al que se puede ganar, una pantalla de título, una pausa, sonidos, y un destello y una sacudida cuando se marca un punto. Se construye en tres programas, cada uno de ellos un cartucho que funciona: la pista y dos palas, luego una pelota y el marcador, y luego el juego completo. Por el camino, el C# toma su forma habitual: una clase para cada cosa de la pista, una interfaz para quien juega una pala y un enum para el estado del juego.

Las reglas y los números son los del Pong de las series de [V32BASIC](../V32BASIC/10-tutorial-pong.es.md) y [v32cc](../v32cc/10-tutorial-pong.es.md), así que el juego se comporta igual. Los códigos fuente están en [examples/pong/](examples/pong/README.es.md).

![PONG en letras grandes sobre la pista, con el menú 1 PLAYER, 2 PLAYERS, DEMO y una línea de ayuda](images/ch12-title.png)

## Contenido

- [El diseño](#el-diseño)
- [Los recursos](#los-recursos)
- [Paso 1: la pista y dos palas](#paso-1-la-pista-y-dos-palas)
- [Paso 2: una pelota y el marcador](#paso-2-una-pelota-y-el-marcador)
  - [Golpear una pala](#golpear-una-pala)
- [Paso 3: el juego completo](#paso-3-el-juego-completo)
  - [Quién juega una pala](#quién-juega-una-pala)
  - [El jugador controlado por el ordenador](#el-jugador-controlado-por-el-ordenador)
  - [Los estados](#los-estados)
  - [Sonido](#sonido)
  - [Texto en letras grandes](#texto-en-letras-grandes)
  - [La sensación de un punto](#la-sensación-de-un-punto)
- [Nada se reserva mientras funciona](#nada-se-reserva-mientras-funciona)
- [¿De verdad se puede jugar?](#de-verdad-se-puede-jugar)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El diseño

Una pista de 640 x 360 con una pared arriba y otra abajo. Una pala a cada lado, que se mueve arriba y abajo. Una pelota que rebota en las paredes y en las palas, más rápida tras cada golpe de pala y con más ángulo cuanto más lejos del centro de la pala cae. Una pelota que sale de la pista por un lado es un punto para el otro; el primero que llega a 7 gana.

| Tipo | Qué es |
|---|---|
| `Court` | una clase estática: la geometría, la hoja de imágenes y el dibujo |
| `Paddle` | una posición, un color y un controlador |
| `IController` | quien mueve una pala: `HumanController` o `CpuController` |
| `Ball` | una posición y una velocidad; se mueve y rebota |
| `Game` | la máquina de estados, el marcador y todo lo demás |

Las posiciones y las velocidades son `float`: una pelota que se mueve 5 píxeles por fotograma a 20 grados avanza 4,7 en horizontal y 1,7 hacia abajo, y las fracciones se acumulan. `double` sería aquí lo mismo, porque en Vircon32 también es un `float` de 32 bits ([capítulo 5](05-csharp-on-vircon32.es.md)).

## Los recursos

`make_assets.py` escribe `assets/pong.png`, una hoja de 320 x 128 dibujada toda en blanco, y cuatro sonidos cortos:

| Imagen | Dónde está en la hoja | Punto de anclaje |
|---|---|---|
| pala, 12 x 72 | (0, 0)-(11, 71) | su centro |
| pelota, 16 x 16 | (16, 0)-(31, 15) | su centro |
| un trazo de la red, 4 x 16 | (40, 0)-(43, 15) | arriba a la izquierda |
| dígitos del 0 al 9, 32 x 48 cada uno | una fila en y = 80 | arriba a la izquierda |

Todo es blanco para que el color de multiplicación lo tiña: una sola pala y un solo juego de dígitos sirven para un lado azul y un lado naranja ([capítulo 9](09-graphics.es.md)). Las líneas `#texture` y `#sound` del principio de un programa nombran los archivos; cada una define una constante `int` con el número del recurso:

```csharp
#title "Pong"
#version "1.0"
#texture Sheet "assets/pong.png"
#sound HitSound "assets/hit.wav"
#sound WallSound "assets/wall.wav"
#sound PointSound "assets/point.wav"
#sound OverSound "assets/over.wav"
```

## Paso 1: la pista y dos palas

[pong1.cs](examples/pong/pong1.cs) dibuja la pista y mueve dos palas. Antes de dibujar nada, las partes de la hoja se convierten en *regiones*. Los dos últimos números de `DefineRegion` son el punto de anclaje, el punto de la imagen que va donde la dibujas, en coordenadas de la hoja:

```csharp
    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);       // placed by its centre
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);      // placed by its top left corner
    }
```

Una pala sabe cuál es su mando. `Gamepad.Select` elige de cuál tratan las preguntas siguientes:

```csharp
    public void Update()
    {
        Gamepad.Select(_port);
        if (Gamepad.IsHeld(Button.Up)) Y -= Speed;
        if (Gamepad.IsHeld(Button.Down)) Y += Speed;
        Y = Math.Clamp(Y, Court.Top + Height / 2, Court.Bottom - Height / 2);
    }
```

Y `Main` es el bucle de fotograma del [capítulo 8](08-game-loop-and-scenes.es.md): actualizar, dibujar, esperar al fotograma siguiente.

```csharp
        while (true)
        {
            left.Update();
            right.Update();

            Court.Draw();
            Court.DrawPaddle(left);
            Court.DrawPaddle(right);
            Time.EndFrame();
        }
```

![La pista: las paredes, la red discontinua, una pala azul arriba a la izquierda y una naranja abajo a la derecha](images/ch12-step1.png)

## Paso 2: una pelota y el marcador

[pong2.cs](examples/pong/pong2.cs) añade una clase `Ball`, el marcador y las regiones de los dígitos. La pelota espera en el centro 75 fotogramas y luego sale con un pequeño ángulo al azar. Un ángulo y una rapidez dan una velocidad con el coseno y el seno:

```csharp
    void Launch(Random random)
    {
        float angle = (random.NextSingle() * 2 - 1) * ServeSpread;
        _speed = ServeSpeed;
        _vx = _direction * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
    }
```

En .NET `Math.Cos` recibe y devuelve un `double`; aquí recibe y devuelve un `float`, así que no hace falta ninguna conversión.

Una pared invierte la velocidad vertical y devuelve la pelota al interior de la pista. Sin la segunda línea, una pelota metida 3 píxeles en la pared seguiría dentro en el fotograma siguiente, volvería a darse la vuelta y se quedaría pegada:

```csharp
        if (Y - Radius < Court.Top)
        {
            Y = Court.Top + Radius;
            _vy = -_vy;
        }
```

### Golpear una pala

```csharp
    public void Bounce(Paddle paddle)
    {
        float halfWidth = (Paddle.Width + Size) / 2f;
        float halfHeight = (Paddle.Height + Size) / 2f;
        int facing = paddle.Facing;

        if (_wait > 0 || _vx * facing >= 0) return;          // going away from it
        if ((X - paddle.X) * facing < 0) return;             // already behind it
        if (Math.Abs(X - paddle.X) > halfWidth || Math.Abs(Y - paddle.Y) > halfHeight) return;

        float angle = (Y - paddle.Y) / halfHeight * MaxAngle;
        _speed = Math.Min(_speed + Acceleration, MaxSpeed);
        _vx = facing * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
        X = paddle.X + facing * halfWidth;
    }
```

Tres filtros y un rebote. `Facing` es el sentido en el que debe salir la pelota: +1 desde la pala izquierda, -1 desde la derecha. Una pelota que ya va en ese sentido acaba de ser golpeada; una pelota por detrás de la pala se ha fallado; y dos rectángulos colocados por sus centros se solapan cuando los centros están más cerca que la suma de las mitades de sus tamaños, en horizontal y en vertical.

El rebote no se limita a invertir la pelota. El lugar donde cae decide el nuevo ángulo: -60 grados en el borde superior de la pala, 0 en el centro, +60 en el borde inferior. Eso da el control al jugador. Cada golpe suma medio píxel por fotograma de rapidez, hasta 12. Por último, la pelota se coloca en la cara de la pala, para que no esté dentro de ella en el fotograma siguiente.

La pelota no puede saltar por encima de una pala entre dos fotogramas: la zona en la que ambas se solapan tiene 28 píxeles de ancho, más del doble de la rapidez máxima de la pelota.

![La pista con los marcadores 0 y 0 en azul y naranja, y la pelota blanca en movimiento](images/ch12-step2.png)

## Paso 3: el juego completo

[pong.cs](examples/pong/pong.cs) es el juego terminado. La pelota es casi como era. Su `Move` ahora *devuelve* lo que ha pasado, un `BallEvent`, para que la pelota no sepa nada de sonidos ni de puntos:

```csharp
enum BallEvent { None, Wall, OutLeft, OutRight }
```

### Quién juega una pala

Una pala ya no lee un mando. Pregunta a su controlador cuánto debe moverse:

```csharp
// whoever plays a paddle: says how far to move it this frame
interface IController
{
    float Steer(Paddle paddle, Ball ball);
    void Reset();
}
```

```csharp
    public void Update(Ball ball) =>
        Y = Math.Clamp(Y + Controller.Steer(this, ball),
                       Court.Top + Height / 2, Court.Bottom - Height / 2);
```

`HumanController` es el código del paso 1 detrás de esa interfaz. El juego nunca pregunta quién está jugando: un jugador, dos jugadores y la demostración solo se distinguen en los controladores que tienen las palas.

```csharp
        for (int i = 0; i < 2; i++)
        {
            IController controller = i < _players ? _humans[i] : _cpus[i];
            _paddles[i].Take(controller);
            _score[i] = 0;
        }
```

Los cuatro controladores se crean una sola vez, al empezar el juego. Una partida nueva los reparte otra vez, y `Take` llama a `Reset` para que el ordenador olvide la anterior. Crear un `new CpuController()` para cada partida también funcionaría, pero entonces alguien tendría que borrar el viejo ([capítulo 7](07-memory.es.md)).

### El jugador controlado por el ordenador

Un ordenador que mueve su pala a la altura de la pelota en cada fotograma no falla nunca. `CpuController` juega como una persona, mal de las maneras adecuadas:

- **reacciona tarde**: 14 fotogramas después de que la pelota se dirija hacia él;
- **apunta con un error** de hasta 22 píxeles, y solo vuelve a apuntar cada 8 fotogramas;
- una devolución de cada siete **mete la pata**, apuntando a casi una pala de distancia;
- es **más lento** que una persona: 4,4 píxeles por fotograma frente a 6.

```csharp
            if (!_incoming)
            {
                // it has just turned towards us: decide, for this return, whether to blunder
                _blunder = 0;
                if (_random.Next(Blunder) == 0)
                    _blunder = (_random.Next(2) * 2 - 1) * Paddle.Height * 0.8f;
                _think = 0;
                _incoming = true;
            }
            if (_delay > 0)
                _delay--;
            else if (--_think <= 0)
            {
                _target = ball.Y + _blunder + _random.Next(-AimError, AimError + 1);
                _think = Think;
            }
```

Como en .NET, `Next(min, max)` nunca devuelve `max`, de ahí el `+ 1`. El final de `Steer` se mueve hacia el objetivo, no más deprisa que su velocidad, y nada en absoluto cuando está a menos de 4 píxeles, lo que evita que la pala tiemble:

```csharp
        float distance = _target - paddle.Y;
        return Math.Abs(distance) < DeadZone ? 0 : Math.Clamp(distance, -Speed, Speed);
```

### Los estados

El juego es una máquina de estados sobre un enum (el [capítulo 8](08-game-loop-and-scenes.es.md) muestra la otra forma habitual, escenas detrás de una interfaz):

```csharp
enum State { Title, Serve, Play, Point, Paused, GameOver }
```

| Estado | Qué ocurre | Pasa a |
|---|---|---|
| `Title` | el menú sobre la pista vacía | `Serve` con START o A |
| `Serve` | la pelota parpadea en el centro 75 fotogramas | `Play`, o `Paused` |
| `Play` | el peloteo | `Point` cuando la pelota sale, o `Paused` |
| `Point` | un destello, una sacudida y 90 fotogramas de descanso | `Serve`, o `GameOver` tras una victoria |
| `Paused` | nada se mueve | el estado del que venía |
| `GameOver` | el ganador y el peloteo más largo | `Title` con START |

Todo cambio pasa por `ChangeState`, que prepara cada estado en un solo sitio. `Update` es un `switch` sobre el estado, y la pausa es el caso que vale la pena leer:

```csharp
            case State.Paused:
                // straight back, not through ChangeState: that would serve a new ball
                if (StartPressed()) _state = _pausedFrom;
                break;
```

Entrar en `Play` saca una pelota. Un peloteo pausado en su undécimo golpe volvería como un saque nuevo y lento si regresara pasando por `ChangeState`.

El dibujo lee el estado y no cambia nada. Una expresión switch con un patrón `or` dice cuándo se ve la pelota:

```csharp
        bool showBall = _state switch
        {
            State.Play or State.Paused => true,
            State.Serve => _clock / 8 % 2 == 0,
            _ => false
        };
```

### Sonido

Cada clase de sonido tiene su propio canal, de modo que un golpe nuevo corta el anterior y deja en paz a los demás. El golpe y la pared reciben cada vez una velocidad, y por tanto un tono, algo distintos ([capítulo 11](11-sound.es.md)):

```csharp
    static void Start(int sound, int channel, float volume, float speed)
    {
        Audio.PlaySoundInChannel(sound, channel);
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
        Audio.SetChannelSpeed(speed);
    }
```

### Texto en letras grandes

`Video.Print` escribe con la letra de la consola en un solo tamaño, 10 x 20 píxeles por carácter. La letra es una textura corriente, la número -1, cuya región `c` es el carácter `c`, así que un texto ampliado es dibujar regiones con una escala:

```csharp
    public static void Draw(string text, int x, int y, int scale, int color)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        foreach (char c in text)
        {
            Video.SelectRegion(c);
            Video.DrawRegionZoomedAt(x, y);
            x += 10 * scale;
        }
        Video.SetDrawingScale(1, 1);
        Video.SetMultiplyColor(Color.White);
        Video.SelectTexture(Sheet);
    }
```

Deja la escala, el color y la textura como el resto del programa los espera.

### La sensación de un punto

Un punto debe sentirse. Durante diez fotogramas la pantalla destella en blanco, apagándose, y durante dieciséis fotogramas todo lo que hay en la pista se dibuja desplazado unos píxeles, en una cantidad que se va apagando:

```csharp
        Court.ShakeX = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
        Court.ShakeY = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
```

`Court` suma los dos desplazamientos en los dos métodos por los que se dibuja todo lo de la pista, `Put` y `Fill`. El destello es un rectángulo blanco translúcido sobre toda la pantalla:

```csharp
        if (_flash > 0) Court.Fill(0, 0, 640, 360, Color.RGBA(255, 255, 255, _flash * 8));
```

![Una partida en juego: los marcadores 6 y 2, las dos palas y la pelota](images/ch12-play.png)

## Nada se reserva mientras funciona

El programa se compila con la opción por defecto, `--alloc=malloc`, con la que nada se libera si no lo liberas tú. Una cadena o un objeto creado en cada fotograma se iría acumulando hasta agotar la memoria. Por eso el juego crea sus objetos una sola vez, en los inicializadores de campos y en el constructor, y el menú y los mensajes son literales, que viven en el cartucho.

Un mensaje contiene un número. Se crea una vez, al entrar en `GameOver`, después de liberar el de la partida anterior:

```csharp
                v32.Free(_rallyText);       // the last match's (freeing a literal does nothing)
                _rallyText = $"LONGEST RALLY: {_bestRally}";
```

Una cadena interpolada que se pasa directamente a `Video.Print` no necesita liberarse, pero `Font.Centered` es un método nuestro, así que una cadena construida para él es una reserva corriente.

Para comprobarlo, añade esta línea después de `game.Draw();` en una copia del programa y observa el número:

```csharp
            Video.Print(10, 330, $"HEAP {v32.HeapUsed()} F {Time.FrameCounter()}");
```

En una ejecución de 23.000 fotogramas con partidas de demostración mostró 16512 palabras mientras se jugaba (16384 de ellas son la zona donde se construye la cadena temporal de esa misma línea), 16533 a partir de la primera pantalla de fin de partida, y nada más en las partidas siguientes.

## ¿De verdad se puede jugar?

`v32sim` juega una partida de demostración sin ninguna persona: UP en el título mueve el menú a DEMO (da la vuelta), y START empieza.

```sh
$ v32sim -r -q --fast --fixed-clock --max-frames=10000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=9500 --screenshot-file=pong-%d.png bin/pong.v32
```

`--fixed-clock` hace que `new Random()` parta de la misma semilla en cada ejecución, así que la ejecución se repite. En esta, la partida termina 7 a 2, con un peloteo máximo de 8 golpes:

![La pantalla de fin de partida: LEFT WINS! y LONGEST RALLY: 8, sobre la pista atenuada con el marcador 7 a 2](images/ch12-over.png)

Para dos personas, `--input` e `--input2` guionizan los dos mandos.

## Lo que cuesta

De las estadísticas de fotogramas de esa ejecución, y de la misma orden con `bin/pongOpt.v32`, que juega una partida distinta porque la semilla incluye el contador de ciclos:

| CPU por fotograma | `bin/pong.v32` | `bin/pongOpt.v32` |
|---|---|---|
| media | 1,4% | 0,8% |
| el 95% de los fotogramas por debajo de | 2,2% | 1,7% |
| el peor | 7,1% | 6,3% |

El peor fotograma es el segundo, que define las regiones y construye el juego. El presupuesto de un fotograma son 250.000 ciclos, y este juego gasta unos pocos miles. `Opt` es el mismo cartucho con su ensamblador pasado por v32opt ([capítulo 4](04-the-build-pipeline.es.md)).

## Compílalo y ejecútalo

```sh
$ cd examples/pong
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP y DOWN eligen en el título, START juega y pausa. El jugador 1 es el mando 1 a la izquierda, el jugador 2 el mando 2 a la derecha. Los pasos se compilan igual, con `pong1` o `pong2` en lugar de `pong`.

## Ideas para ampliarlo

- **Niveles de dificultad.** Convierte las constantes del ordenador en campos `readonly` que fije el constructor, y ofrece tres en un segundo menú.
- **Un jugador nuevo.** Escribe un tercer `IController`: uno que juegue a la perfección, o uno que use los botones L y R.
- **Efecto.** Añade parte del movimiento de la pala a la velocidad vertical de la pelota cuando la golpea.
- **Marcadores de dos cifras.** Dibuja 10 o más con dos dígitos, y juega a 11.
- **Guarda el peloteo más largo** en la tarjeta de memoria, como Snake guarda sus puntuaciones ([capítulo 13](13-tutorial-snake.es.md)).

---

← [11. Sonido](11-sound.es.md) · [Índice](README.es.md) · [13. Tutorial: Snake](13-tutorial-snake.es.md) →

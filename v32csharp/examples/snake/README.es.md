[English](README.md) | **Español** | [Français](README.fr.md)

# snake: el programa del capítulo 13

Acompaña al [capítulo 13, Tutorial: Snake](../../13-tutorial-snake.es.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ v32sim -M card.memc bin/snake.v32    # jugar, conservando las puntuaciones (card.memc: ver el capítulo)
```

| Archivo | Qué es |
|---|---|
| `snake1.cs`, `snake2.cs` | los pasos: una serpiente que gira; la manzana, la cuadrícula de ocupación, la puntuación y la velocidad |
| `snake.cs` | el juego terminado: menús, un jugador controlado por el ordenador, introducción del nombre, puntuaciones en la tarjeta de memoria, sonido |
| `make_assets.py` | escribe `assets/snake.png` y los cuatro archivos WAV |

Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat card.memc`.

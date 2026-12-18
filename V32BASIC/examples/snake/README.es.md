[English](README.md) | **Español** | [Français](README.fr.md)

# snake: el programa del capítulo 11

Acompaña al [capítulo 11, Tutorial: Snake](../../11-tutorial-snake.es.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32basic snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh     # bin/snake.v32
$ python3 .../v32basic/tests/mkcart.py --blank-card card.memc                    # una tarjeta de memoria vacía
$ v32sim -M card.memc bin/snake.v32                                              # jugar, guardando las mejores puntuaciones
```

| Archivo | Qué es |
|---|---|
| `snake1.bas` | paso 1: la cuadrícula, la serpiente como búfer circular, la dirección |
| `snake2.bas` | paso 2: una cuadrícula de ocupación, la comida, el crecimiento, la puntuación y la velocidad |
| `snake.bas` | el juego terminado: menús, un jugador controlado por el ordenador, introducción del nombre, mejores puntuaciones en la tarjeta de memoria, sonido |
| `make_assets.py` | escribe `assets/snake.png` y los cuatro archivos WAV |

Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat card.memc`.

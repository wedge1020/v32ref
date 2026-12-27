[English](README.md) | **Español** | [Français](README.fr.md)

# pong: el programa del capítulo 12

Acompaña al [capítulo 12, Tutorial: Pong](../../12-tutorial-pong.es.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ v32sim -r --fast --max-frames=10000 --input='UP@20,START@40-41' bin/pong.v32    # una partida del ordenador contra el ordenador
```

| Archivo | Qué es |
|---|---|
| `pong1.cs`, `pong2.cs` | los pasos: la pista y dos palas; una pelota, los rebotes y la puntuación, para dos jugadores |
| `pong.cs` | el juego terminado: la pantalla de título, un jugador controlado por el ordenador, sonido, pausa y efectos |
| `make_assets.py` | escribe `assets/pong.png` y los cuatro archivos WAV |

Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat`.

[English](README.md) | **Español** | [Français](README.fr.md)

# ch09-sound: los programas del capítulo 9

Acompaña al [capítulo 9, Sonido](../../09-sound.es.md).

```sh
$ python3 make_assets.py                                                    # assets/*.wav
$ v32cc soundtest.c -o obj/soundtest.asm --rom-xml obj/soundtest.xml && ./Make.sh   # bin/soundtest.v32
$ v32orun --bios StandardBios.v32 --cart bin/soundtest.v32 -f 400 -s        # las escrituras en los puertos de la SPU
```

| Archivo | Qué muestra |
|---|---|
| `make_assets.py` | escribe los cuatro archivos WAV: un pitido, una explosión (ruido), un salto (barrido) y una frase musical corta en bucle |
| `sounds.h` | las indicaciones `#sound`, en una cabecera |
| `sfx.h` | el gestor de sonido: una tabla de efectos, `sfx_play`, música con inicio de bucle y fundidos |
| `hud.h` | funciones auxiliares de texto y la fila de los 16 estados de canal |
| `beep.c` | el programa más pequeño: A reproduce un pitido, el valor de retorno de `play_sound` |
| `channels.c` | lo que hace `play_sound` cuando se acaban los canales |
| `held.c` | el error de reproducir en cada fotograma de una pulsación, junto a la corrección |
| `soundtest.c` | el cartucho de prueba de sonido (usa `pad.h` de [ch08-input](../ch08-input/)) |
| `manager.c` | `sfx.h` en acción: efectos en sus canales, música que aparece y desaparece con fundidos entre escenas |
| `synth/` | V32SYNTH: `tune.tone` reproducido como notas (`#tone`) y como un VSND grabado creado con `MEDIAtoVIRCON`, alternando con A; compílalo con `make` allí |

Limpia con `rm -rf bin obj Make.sh Make.bat` (en `synth/`, `make clean`).

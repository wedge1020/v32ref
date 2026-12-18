[English](README.md) | **Español** | [Français](README.fr.md)

# ch14-memory: los programas del capítulo 14

Acompaña al [capítulo 14, Memoria y ensamblador](../../14-memory-and-assembly.es.md).

```sh
$ v32basic memory.bas -o obj/memory.vbin --rom-xml=obj/memory.xml && ./Make.sh  # bin/memory.v32
$ v32basic -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh        # bin/bug.v32, con archivos de depuración
$ printf 'break bas_error\nrun 10\nbt\nframe 2\nlocals\nquit\n' > s.cmd
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32                            # dónde se detuvo, y por qué
```

| Archivo | Qué es |
|---|---|
| `memory.bas` | `VARPTR`, `PEEK`, `POKE`, `SADD`, los bits de un SINGLE, `ASM`, un puerto de E/S y una `FUNCTION` en ensamblador, impresos en la pantalla de texto |
| `bug.bas` | un elemento de más: se detiene con `Subscript out of range`, para que el depurador lo encuentre |

Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat s.cmd`.

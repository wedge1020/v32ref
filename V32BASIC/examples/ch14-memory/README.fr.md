[English](README.md) | [Español](README.es.md) | **Français**

# ch14-memory : les programmes du chapitre 14

Complément du [chapitre 14, Mémoire et assembleur](../../14-memory-and-assembly.fr.md).

```sh
$ V32BASIC memory.bas -o obj/memory.vbin --rom-xml=obj/memory.xml && ./Make.sh  # bin/memory.v32
$ V32BASIC -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh        # bin/bug.v32, avec les fichiers de débogage
$ printf 'break bas_error\nrun 10\nbt\nframe 2\nlocals\nquit\n' > s.cmd
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32                            # où il s'est arrêté, et pourquoi
```

| Fichier | Ce que c'est |
|---|---|
| `memory.bas` | `VARPTR`, `PEEK`, `POKE`, `SADD`, les bits d'un SINGLE, `ASM`, un port d'E/S et une `FUNCTION` en assembleur, affichés sur l'écran texte |
| `bug.bas` | un élément de trop : il s'arrête sur `Subscript out of range`, pour que le débogueur le trouve |

Compilez un programme à la fois : `Make.sh` est réécrit pour chaque programme que vous traduisez. Nettoyez avec `rm -rf bin obj Make.sh Make.bat s.cmd`.

[English](README.md) | [Español](README.es.md) | **Français**

# ch17-debug : les programmes du chapitre 17

Complément du [chapitre 17, Débogage](../../17-debugging.fr.md). Aucune ressource graphique ni sonore : les programmes dessinent avec la police du BIOS.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh       # bin/catch.v32 et les fichiers de débogage dans obj/
$ v32cc -g -DBUG=1 -DDEBUG=1 catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh   # le bogue, avec la boîte à outils
$ v32sim -q -L C --source --fast --seed=1 -C session.cmd bin/catch.v32                  # une session de débogage (les commandes sont dans le chapitre)
$ v32sim -r --fast --max-frames=150 --screenshot-at=100 --screenshot-file=shot-%d.png bin/bug_null.v32
```

| Fichier | Ce que c'est |
|---|---|
| `catch.c` | l'exemple suivi tout au long du chapitre : des gouttes tombent, un panier les attrape. `-D BUG=1` (une goutte de vitesse 0), `-D DEBUG=1` (la boîte à outils) |
| `dbg.h`, `say.h` | la boîte à outils (surimpression, `ASSERT`, L met en pause et R avance d'une trame, compteur de cycles) ; une minuscule console texte pour les programmes à bogue |
| `bug_null.c` | un pointeur global que personne n'a initialisé vaut 0, pas NULL (-1). `-D FIXED=1`, `-D CRASH=1` |
| `bug_uninit.c` | trois lectures de locales non initialisées. `-D FIXED=1` |
| `bug_offbyone.c` | `<=` écrit dans la globale suivante. `-D FIXED=1` |
| `bug_signed.c` | décalages, `/`, `%`, signé contre non signé, un compte à rebours qui ne finit jamais. `-D FIXED=1` |
| `bug_float.c` | division entière dans une expression flottante, `(int)` contre `floor`, un prototype manquant. `-D FIXED=1` |
| `bug_stack.c` | récursion sans sortie ; appuyez sur A (`--input='A@50-52'`). `-D FIXED=1` |
| `bug_heap.c` | un niveau qui n'est jamais libéré ; appuyez 30 fois sur A. `-D FIXED=1` |
| `trace.c` | déboguer en affichant : compilez avec `v32cc --hosted -g trace.c ...` |
| `err_syntax.c`, `err_names.c`, `err_link.c`, `badrom.c` | conçus pour échouer (la première ligne des trois premiers est `// v32ref: expect-fail`) ; `badrom.c` se compile avec deux avertissements `rom-hint` que `packrom` transformerait en arrêt |
| `kinds.c` | se compile, avec dix sortes d'avertissements : `v32cc -Wall -Wimplicit-int kinds.c -o /tmp/kinds.asm` |
| `ramsize.c` | `-D HUGE=4190000` produit un avertissement (`ram-size`), `-D HUGE=5000000` une erreur |

Les captures d'écran du chapitre proviennent d'exécutions avec `--input=`, comme `--input='RIGHT@50-100'` (catch), `--input='L@20-21'` (la surimpression, avec `-D DEBUG=1`) et 30 appuis sur A (`bug_heap`). Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

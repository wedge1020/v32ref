[English](README.md) | [Español](README.es.md) | **Français**

# ch05-language : les programmes du chapitre 5

Complément du [chapitre 5, Le C sur Vircon32](../../05-c-on-vircon32.fr.md).

```sh
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh      # bin/sizes.v32
$ v32sim -B StandardBios.v32 bin/sizes.v32                                  # ou n'importe quel émulateur Vircon32
```

| Fichier | Ce qu'il montre |
|---|---|
| `show.h` | la minuscule console texte par laquelle les programmes affichent |
| `sizes.c` | le `sizeof` de chaque type, les adresses et `memcpy`/`memset` en mots, les chaînes |
| `chars.c` | `char` ne déborde jamais ; `signed char`, `unsigned char`, `short` débordent |
| `ints.c` | `int`, `unsigned`, `long long` (avertissement), la division, `>>` (compilez aussi avec `--stock-mode`) |
| `floats.c` | un seul type flottant, les conversions, les fonctions de `math.h` |
| `cost.c` | ce que coûtent les opérations en cycles, mesuré avec le compteur de cycles |
| `traps.c` | division par zéro (A) et lecture à travers `NULL` (B) : l'écran d'erreur du BIOS |
| `nulls.c` | `NULL` vaut -1 ; essayez avec `--null 0` |
| `structs.c` | valeurs de structures, tableau de structures, initialiseurs désignés, littéraux composés |
| `rom.c` | où vivent les données `const`, les globales initialisées et les locales statiques (essayez `--stock-mode`) |
| `flow.c` | `enum`, `switch` (une table de sauts), `?:`, `static`, `inline` |
| `stockstyle.c` | les habitudes du dialecte d'origine : `int[ 5 ] table`, `void main`, `asm { }` |
| `dialect.c` | **conçu pour échouer** (`// v32ref: expect-fail`) : trois choses que seul le dialecte d'origine accepte ; se compile avec `--stock-mode` |
| `warnings.c` | se compile, avec des avertissements de la plupart des sortes : `v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm` |

`dialect.c` et `warnings.c` servent à lire les messages du compilateur ; ce ne sont pas des cartouches qui valent la peine d'être lancées. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

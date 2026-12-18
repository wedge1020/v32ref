[English](11-whole-function-analysis.md) | [Español](11-whole-function-analysis.es.md) | **Français**

# 11. Analyse de la fonction entière

> **Parcours :** connaisseurs de l'assembleur (et les lecteurs étudiants et expérimentés qui suivent). Lisez d'abord le [chapitre 10](10-the-peephole-passes.fr.md). Il vous faut v32opt, v32as et v32cc ; Graphviz (`dot`) pour dessiner les graphes ; et, pour les mesures, les outils du [chapitre 8](08-your-language.fr.md).

Les passes à lucarne du chapitre 10 s'arrêtent à chaque étiquette, parce qu'un saut venu d'ailleurs peut y arriver. `-O2` ajoute des passes qui n'ont pas besoin de s'arrêter, parce qu'elles savent d'où viennent les sauts. Elles découpent le programme en **blocs de base**, des suites de code en ligne droite avec une seule entrée et une seule sortie, et relient les blocs en un **graphe de flot de contrôle**. Ce chapitre dessine ce graphe, puis passe en revue les quatre passes de `-O2` qui ne concernent pas les registres : `cse`, `constant-folding`, `dce` et `omit-frame-pointers`. Les trois autres, les passes de promotion, sont le sujet du [chapitre 12](12-registers-instead-of-memory.fr.md). À la fin, les mesures montrent laquelle des quatre rapporte le plus, et pourquoi le chapitre 12 est nécessaire.

## Sommaire

- [Comment se déroule `-O2`](#comment-se-déroule--o2)
- [Les blocs de base et le graphe](#les-blocs-de-base-et-le-graphe)
- [`--dot` : dessiner le graphe](#--dot--dessiner-le-graphe)
- [Le fichier de travaux pratiques](#le-fichier-de-travaux-pratiques)
- [`cse` : deux fois le même calcul](#cse--deux-fois-le-même-calcul)
- [`constant-folding` : un registre connu sur tous les chemins](#constant-folding--un-registre-connu-sur-tous-les-chemins)
- [`dce` : les fonctions que personne n'appelle](#dce--les-fonctions-que-personne-nappelle)
- [`omit-frame-pointers` : les cadres que personne n'utilise](#omit-frame-pointers--les-cadres-que-personne-nutilise)
- [Sur de vrais programmes](#sur-de-vrais-programmes)
- [Résumé](#résumé)

## Comment se déroule `-O2`

`-O2`, c'est `-O1` plus sept passes : `cse`, `dce`, `constant-folding`, `omit-frame-pointers` et les trois passes de promotion (`promote-regs`, `promote-leaf`, `promote-loops` ; pour Lua, aussi `lua-loop-var`). Elles ne tournent pas toutes au même moment. v32opt travaille en trois phases :

1. **Le tour** du [chapitre 10](10-the-peephole-passes.fr.md#comment-sexécute--o1), répété jusqu'à ce qu'un tour ne change plus rien. À `-O2`, les passes de promotion tournent vers le début de chaque tour, avant les passes à lucarne, et `cse`, `dce` et `omit-frame-pointers` tournent à la fin, après `peephole-jumps`.
2. **Le graphe.** Une fois, après les tours : v32opt construit le graphe de flot de contrôle et y lance `constant-folding`. (À `-O3`, les passes de boucles tournent aussi à ce moment-là : [chapitre 13](13-inlining-and-loops.fr.md).)
3. **Le tour de nettoyage.** Les passes à lucarne à nouveau, sans `peephole-forwarding`, et `omit-frame-pointers`, répétées jusqu'à ce que plus rien ne change. `-v` l'affiche sous la forme `Cleanup Pass applied N follow-up optimizations`.

Le graphe n'est donc construit que par une seule passe. Les autres ont besoin de moins : `cse` travaille à l'intérieur d'un bloc ; `dce` regarde quels noms de fonctions apparaissent où ; `omit-frame-pointers` lit une fonction de haut en bas. Et la question de vivacité du chapitre 10 (ce registre est-il relu ?) trouve sa réponse en suivant les sauts et les appels à la demande, à tous les niveaux à partir de `-O1`.

## Les blocs de base et le graphe

Un **bloc de base** est une suite d'instructions toujours exécutée en entier, de la première à la dernière. Le contrôle ne peut y entrer que par le haut et n'en sortir que par le bas. Un bloc commence donc à une étiquette (quelque chose peut y sauter) et se termine après un saut, un `ret` ou un `call`. Un **graphe de flot de contrôle** a un nœud par bloc et une flèche de chaque bloc vers chaque bloc qui peut s'exécuter ensuite : le bloc suivant dans le fichier (en continuant tout droit), la cible d'un saut, ou les deux, pour un `jt` ou un `jf`.

Voici `calculation` du [chapitre 9](09-reading-the-output.fr.md#lexemple), telle que v32cc l'a écrite, dessinée par v32opt :

![Le graphe de flot de contrôle de calculation : six blocs, le test de la boucle avec deux sorties, et une flèche qui revient du dernier bloc de la boucle vers le test](images/ch11-calculation-cfg.png)

Pour le lire :

- **Le bloc 29** est l'entrée de la fonction : le cadre, et `i = 0`.
- **Le bloc 30** est le test de la boucle, `i < 3000`. Il se termine par `jf`, il a donc deux flèches : vers le bloc 34 quand le test échoue (le saut), et vers le bloc 31 quand il est vrai (en continuant tout droit).
- **Le bloc 31** se termine au `call`. Le contrôle quitte la fonction à cet endroit et revient à l'instruction suivante, donc la flèche va vers le **bloc 32**, pas dans `mix`. Le graphe ne montre pas l'appel lui-même ; une passe qui s'intéresse aux appels les examine à part.
- **Le bloc 33** est `i++`, et son `jmp` est la flèche qui revient au test : l'**arc arrière** (*back edge*) qui fait de ceci une boucle.
- **Le bloc 34** a deux étiquettes, la fin de la boucle et le retour de la fonction, parce que rien ne les sépare.

v32opt écrit les étiquettes locales de v32cc (`.for_9_start`) avec la portée de leur fonction (`.__sc9__for_9_start`), pour que deux fonctions puissent avoir chacune un `.for_9_start` dans le graphe.

Avec le graphe, une question comme « que contient `R2` au début du bloc 30 ? » a une réponse : ce qu'y a laissé chaque bloc dont une flèche mène à 30. C'est la question que les passes à lucarne ne pouvaient pas poser, et le rechargement de `[BP-1]` en haut du bloc 30 en est un bon exemple. La valeur a été stockée au bas des deux blocs qui y mènent (29 et 33), mais une passe à lucarne ne voit que l'étiquette.

## `--dot` : dessiner le graphe

`--dot FILE` écrit le graphe de la **sortie** de v32opt au format de Graphviz. Avec `-O0`, c'est l'entrée inchangée. Le fichier contient tous les blocs du programme, ce qui est trop à lire sauf pour un petit fichier ; [`examples/ch11-wholefn/fngraph.sh`](examples/ch11-wholefn/fngraph.sh) ne garde donc qu'une fonction :

```sh
v32cc -S work.c -o work.asm                       # le work.c du chapitre 9, sans -O1
sh fngraph.sh work.asm calculation                # écrit calculation.dot (et .svg, avec Graphviz)
sh fngraph.sh work.asm calculation -O2            # la même fonction après -O2
dot -Tpng calculation.dot -o calculation.png      # l'image ci-dessus
```

La deuxième commande dessine les six mêmes blocs : à `-O2`, cette `calculation` ne change pas du tout, à cause du `call` dans la boucle. Compilée avec `-O1`, elle change : v32cc indique alors quels registres `mix` laisse intacts, et `-O2` garde `i` dans l'un d'eux à travers l'appel ([chapitre 9](09-reading-the-output.fr.md#comparer-deux-niveaux)). Le chapitre 12 explique ce qu'un appel arrête, et ce qui passe outre.

## Le fichier de travaux pratiques

[`examples/ch11-wholefn/wholefn.asm`](examples/ch11-wholefn/wholefn.asm) contient une petite fonction pour chacune des quatre passes, écrite en nommant les choses comme v32cc (`__function_NAME`), parce que `dce` et `omit-frame-pointers` cherchent cette forme. Comme au chapitre 10, lancez une passe à la fois avec `onepass.sh`, qui accepte n'importe quelles options de v32opt dans son premier argument :

```sh
cd examples/ch11-wholefn
sh ../ch10-peephole/onepass.sh "-O0 -fcse" wholefn.asm
```

Deux des passes, `constant-folding` et `dce`, ne marquent pas leur travail dans la sortie de `-d` ([chapitre 9](09-reading-the-output.fr.md#ce-que--d-ne-montre-pas)). Pour elles, comparez l'entrée et la sortie :

```sh
v32opt wholefn.asm -O0 -fconstant-folding -o out.asm && diff wholefn.asm out.asm
```

## `cse` : deux fois le même calcul

L'**élimination des sous-expressions communes** (*common subexpression elimination*) trouve un calcul fait deux fois sur les mêmes valeurs et donne au second le résultat du premier :

```
__function_cse:         ; global_a * 42 dans R1, puis à nouveau dans R3
  mov R1, [global_a]
  imul R1, 42
  mov R3, [global_a]
; [DEBUG cse] imul R3, 42
    MOV R3, R1
  iadd R1, R3
  mov R0, R1
  ret
```

`R3` part de la même valeur que `R1` (`[global_a]`) et subit la même opération (`imul` par 42), donc il finit avec la même valeur. `mov R3, R1` remplace l'`imul`. Cela économise un mot (le 42) mais pas de temps : une instruction reste une instruction. La passe laisse le reste aux passes à lucarne. Avec `-O1` activé en plus, le `mov R3, [global_a]` désormais inutile et la copie disparaissent tous les deux :

```
__function_cse:         ; global_a * 42 dans R1, puis à nouveau dans R3
  mov R1, [global_a]
  imul R1, 42
; [DEBUG peephole-dead-stores] mov R3, [global_a]
; [DEBUG cse] imul R3, 42
; [DEBUG peephole-copies] MOV R3, R1
; [DEBUG peephole-copies] iadd R1, R3
    iadd R1, R1
  mov R0, R1
  ret
```

Sept instructions et quatre immédiats sont devenus cinq et deux (`sh ../ch10-peephole/onepass.sh "-O1 -fcse" wholefn.asm`).

`cse` travaille à l'intérieur d'**un seul bloc**. La fonction suivante du fichier de travaux pratiques, `__function_cse_label`, est le même code avec une étiquette entre les deux calculs, et aucune passe n'y touche. Elle abandonne aussi à un `call`, et quand quoi que ce soit entre les deux écrit l'un des registres concernés.

Un cas réel, tiré du Pong en C++ du chapitre 8 compilé avec le compilateur d'origine. Son destructeur `Game` appelle `current->leave()`, une méthode virtuelle : le pointeur de l'objet `current` est à l'offset 30 de `Game`. Le compilateur d'origine calcule `this + 30` trois fois :

```
  mov R1, [BP+2]                          ; if (this->current != NULL)
  iadd R1, 30
  mov R0, [R1]
  ine R0, -1
  jf R0, __if_4980_end
  mov R4, [BP+2]                          ; la méthode, depuis la table de current
  iadd R4, 30
  mov R3, [R4]
  mov R2, [R3]
  iadd R2, 2
  mov R1, [R2]
; [DEBUG peephole-dead-regs] mov R3, [BP+2]   ; current, comme argument
; [DEBUG cse] iadd R3, 30
    MOV R3, R4
; [DEBUG peephole-copies] mov R2, [R3]
    mov R2, [R4]
  mov [SP], R2
  call R1
```

(Commentaires ajoutés. C'est `-O2` avec les passes de promotion désactivées, et c'est ainsi qu'ont été produits tous les exemples réels de ce chapitre : `-fno-promote-regs -fno-promote-leaf -fno-promote-loops`.) Le troisième `this + 30` reprend le résultat du deuxième. Le premier est dans un bloc précédent, terminé par le `jf`, il n'est donc pas utilisé. `MOV R3, R4` survit, et la raison en est la dernière ligne. `call R1` appelle une fonction dont l'adresse est dans un registre. La question de vivacité ne peut pas la suivre jusque-là, donc `R3` compte comme lu, et la copie reste. Pong en C++ avait cinq cas de ce genre, Pong en Lua trois, et Pong en C (v32cc) aucun.

## `constant-folding` : un registre connu sur tous les chemins

C'est la passe qui utilise le graphe. Elle détermine, pour chaque bloc, quels registres contiennent une constante connue au début du bloc. Un registre n'est connu que si chaque bloc dont une flèche mène à celui-ci le laisse avec la même valeur. Une copie d'un registre connu devient alors un chargement de la constante :

```
__function_fold:        ; R2 vaut 3 sur les deux chemins vers _skip
  mov R2, 3
  jf R0, __function_fold_skip
  mov R0, 0             ; l'autre chemin ne modifie pas R2
__function_fold_skip:
  mov R1, R2            ; R2 vaut 3 sur les deux chemins vers ce bloc
  imul R0, R1
  ret
```

`v32opt wholefn.asm -O0 -fconstant-folding` modifie une ligne :

```
<   mov R1, R2            ; R2 is 3 on both paths into this block
---
>     MOV R1, 3
```

La fonction suivante a le même code, sauf que son second bloc est aussi une fonction que main appelle : `__function_fold_entry_call`. Un appelant peut y arriver avec n'importe quoi dans `R2`, donc la passe n'y touche pas. Le graphe n'a de flèches que pour les sauts et la continuation tout droit. Un bloc qui peut aussi être atteint d'une autre manière commence avec tous les registres inconnus, quoi qu'en disent ses flèches. Cela couvre une entrée de fonction (une cible de `call`), une étiquette dont on prend l'adresse (`mov R0, label`, ou une directive `pointer`), le premier bloc du programme, et un bloc vers lequel ne mène aucune flèche.

Regardez ce que le repliement a fait à la taille : `mov R1, R2` tenait en un mot, et `MOV R1, 3` en prend deux. À lui seul, le repliement de constantes rend un programme **plus gros**. Il ne paie que lorsqu'une passe ultérieure peut utiliser la constante. Dans ce fichier de travaux pratiques, avec `-O1` activé en plus, il n'en a même pas l'occasion : `peephole-copies` a déjà fait lire `R2` directement à `imul`, et il ne reste aucune copie à replier. Les vrais programmes montrent la même chose. Le repliement de constantes n'a rien changé dans Pong en C ni dans Pong en C++. Dans Pong en Lua, il a fait deux changements (`MOV BP, SP` → `MOV BP, 4194303` après `MOV SP, 0x003FFFFF`, et un autre du même genre), et la cartouche a grossi de deux mots.

La passe existe pour `-O3`. Une boucle dont le compteur commence par une copie d'un registre connu (`mov R4, R2` / … / `ilt R4, 16`) ne peut pas être déroulée ; la même boucle commençant par `mov R4, 0` le peut. C'est pourquoi elle tourne juste avant les passes de boucles ([chapitre 13](13-inlining-and-loops.fr.md)).

## `dce` : les fonctions que personne n'appelle

L'**élimination du code mort** (*dead code elimination*) supprime les fonctions que le programme n'appelle jamais. Elle part des **racines**, le code qui s'exécute quoi qu'il arrive :

- le code avant la première fonction (le code de démarrage) ;
- `__function_main` (ou `main`, `_start`, `start`, `__start`) ;
- les initialiseurs globaux (`__init_globals`, `__function_init`, le code global de v32lua) ;
- les étiquettes qui contiennent `ISR` ou `interrupt` ;
- les étiquettes de données ;
- toute fonction nommée dans une directive `pointer`.

Ensuite, elle suit chaque nom utilisé par le code qu'elle a atteint : un `call __function_x`, et aussi un `mov R0, __function_x` qui prend l'adresse d'une fonction pour l'appeler plus tard. Une fonction (une étiquette de la forme `__function_NAME`) qui n'est jamais atteinte est supprimée. Dans le fichier de travaux pratiques :

```
<   __function_unused:      ; nothing calls it and nothing takes its address
<     mov R0, 7
<     ret
<
```

`__function_callback` n'est jamais appelée par son nom non plus, mais main prend son adresse (`mov R0, __function_callback`), elle reste donc.

Dans Pong en C++, `dce` a supprimé 23 fonctions. Certaines sont des méthodes C++ que la bibliothèque de Pong définit et que Pong n'utilise jamais (`SpriteSheet::define`, `SpriteSheet::defineCentered`, `Vec2::length`). Les autres sont des fonctions du SDK arrivées avec ses en-têtes et que rien n'appelle : `memcpy`, `memset`, `strcat`, `sqrt`, `srand`, `print_at`, `islower`, `isupper`, et d'autres. Le compilateur d'origine compile chaque fonction qu'on lui donne. La sortie de v32cc pour Pong en C ne contient aucune fonction inutilisée, donc `dce` n'y a rien trouvé à supprimer.

`dce` supprime aussi les **étiquettes** vers lesquelles plus rien ne saute, et cela a un effet propre. Dans Pong en Lua, elle a supprimé 26 étiquettes, toutes les étiquettes `__NAME_skip` que v32lua place après chaque fonction : une fois que `peephole-jmp-chain` a envoyé les sauts ailleurs, elles n'ont plus d'utilisateurs. Moins d'étiquettes, c'est des blocs plus longs. Une fois celles-ci parties, `peephole-copies` a trouvé 157 copies à supprimer au lieu de 147 (`-O1` comparé à `-O1 -fdce`).

## `omit-frame-pointers` : les cadres que personne n'utilise

Une fonction de style d'origine commence par mettre en place un **cadre** (*frame*) : `push BP` / `mov BP, SP` à l'entrée, et `mov SP, BP` / `pop BP` avant `ret`. `BP` pointe alors vers les arguments de la fonction (`[BP+2]`, `[BP+3]`, …) et ses variables locales (`[BP-1]`, …). Une fonction qui n'utilise jamais `BP` n'a pas besoin du cadre :

```
__function_frame:       ; met en place un cadre, et ne l'utilise jamais
; [DEBUG omit-frame-pointers] push BP
; [DEBUG omit-frame-pointers] mov BP, SP
  in R0, RNG_CurrentValue
; [DEBUG omit-frame-pointers] mov SP, BP
; [DEBUG omit-frame-pointers] pop BP
  ret
```

Cela fait quatre instructions de moins à chaque appel, et donc quatre cycles. La fonction suivante, `__function_frame_used`, lit son argument en `[BP+2]` et garde son cadre. Le SDK a les deux sortes, côte à côte, dans chaque cartouche de Pong en C++ :

```
__function_rand:                          __function_select_texture:
; [DEBUG omit-frame-pointers] push BP       push BP
; [DEBUG omit-frame-pointers] mov BP, SP    mov BP, SP
  in R0, RNG_CurrentValue                   mov R0, [BP+2]
__function_rand_return:                     out GPU_SelectedTexture, R0
; [DEBUG omit-frame-pointers] mov SP, BP  __function_select_texture_return:
; [DEBUG omit-frame-pointers] pop BP        mov SP, BP
  ret                                       pop BP
                                            ret
```

`rand()` ne fait que lire un port. `select_texture(id)` lit son argument par `BP`. (`-t` compte quatre par fonction : `omit-frame-pointers:72` dans Pong en C++ et dans Pong en C, ce sont dix-huit fonctions chacun.)

La passe est stricte sur la forme. La fonction doit commencer et finir exactement ainsi, sans saut calculé ni saut hors de la fonction, et rien ne doit prendre l'adresse de `BP` ou de `SP` ni modifier `SP` autrement que par `push`, `pop`, ou l'ajout ou la soustraction d'un nombre. Sinon, elle n'y touche pas.

Avant de chercher `BP`, la passe **réduit aussi les cadres**. Elle supprime un `isub SP, N` qui réserve de la place pour les variables locales une fois qu'aucune variable locale ne reste en mémoire, ainsi que le `push`/`pop` d'un registre que rien n'utilise. Dans du code compilé, les variables locales ne quittent la mémoire que lorsque les passes de promotion les ont déplacées dans des registres. Cette moitié de la passe fait donc son travail après les passes du chapitre 12, et c'est ce chapitre qui le montre.

## Sur de vrais programmes

`-O2` avec les passes de promotion désactivées, entre `-O1` et `-O2` complet, mesuré avec `levels.sh` ([chapitre 5](05-choosing-a-level.fr.md)) et les entrées des chapitres 5 et 8 :

| Jeu | `-O1` | `-O2`, promotion désactivée | `-O2` |
|---|---|---|---|
| Pong en C++, `compile` d'origine | 25268 octets, 3581 / 4165 | 21968, 3459 / 4043 | 21740, 3459 / 4043 |
| Pong en C, v32cc `-O1` | 18320 octets, 2499 / 5322 | 18032, 2398 / 5214 | 17852, 2373 / 5074 |
| Pong en Lua, v32lua | 66400 octets, 4141 / 5135 | 66208, 4124 / 5113 | 66168, 4064 / 5053 |

(Cycles par trame, moyenne / max. Pong en C++ : `A@10-12,Down@20-40`, trames 261 à 2000. Pong en C : la démo, `Up@50-50,Start@60-60`, trames 261 à 10655. Pong en Lua : `Start@20-21`, trames 261 à 2025, et la version sans promotion avait aussi `-fno-lua-loop-var`. Chaque version avait la signature de son jeu.)

Les quatre passes de ce chapitre, par jeu :

| Jeu | `cse` | `constant-folding` | `dce` | `omit-frame-pointers` |
|---|---|---|---|---|
| Pong en C++ | 5 | | 23 (fonctions) | 72 (18 fonctions) |
| Pong en C | | | | 72 (18 fonctions) |
| Pong en Lua | 3 | 2 | 26 (étiquettes) | 25 |

Ce que disent les chiffres :

- **La taille** vient surtout de `dce`, là où il y a du code mort à supprimer. Pong en C++ via le compilateur d'origine a perdu 3300 octets entre `-O1` et `-O2` sans promotion, et `-O1 -fdce` seul en explique 2952 (738 mots) : surtout des fonctions inutilisées du SDK. `omit-frame-pointers` seul en économise 304.
- **Le temps** vient de `omit-frame-pointers` : quatre cycles de moins à chaque appel d'une petite fonction. La moyenne de Pong en C a baissé de 101 cycles par trame (4 %), et cette passe est la seule des quatre à y avoir fait quelque chose.
- **Les passes de promotion** ajoutent peu à `-O2` : 228 octets et aucun cycle dans Pong en C++, 180 octets et 25 cycles (1 %) dans Pong en C. Pong en Lua est l'exception, avec 60 cycles venant de `lua-loop-var` et de la promotion. Pourtant, c'est dans la mémoire que le code compilé dépense la plupart de ses instructions : chaque `[BP-1]` de `calculation` est un chargement ou un stockage dont un registre n'aurait pas besoin. Le [chapitre 12](12-registers-instead-of-memory.fr.md) explique pourquoi les passes de promotion peuvent si souvent ne pas agir, et ce qui le leur permet.

## Résumé

- `-O2` se déroule en trois phases : les tours (avec `cse`, `dce`, `omit-frame-pointers` et les passes de promotion), le graphe (`constant-folding`, et à `-O3` les passes de boucles), et un tour de nettoyage.
- Un **bloc de base** est une suite en ligne droite où l'on entre par le haut et d'où l'on sort par le bas ; le **graphe de flot de contrôle** relie les blocs par les sauts et la continuation tout droit ; un `call` termine un bloc mais n'a pas de flèche vers la fonction appelée.
- `--dot FILE` écrit le graphe de la sortie ; `fngraph.sh` n'en garde qu'une fonction.
- **`cse`** : la même opération sur les mêmes valeurs, deux fois dans un bloc ; économise l'immédiat, et les passes à lucarne suppriment le reste.
- **`constant-folding`** : la valeur d'un registre connue sur tous les chemins qui mènent à un bloc ; grossit le code à elle seule, et sert à donner des départs constants aux passes de boucles de `-O3`.
- **`dce`** : les fonctions inaccessibles depuis les racines (les appels et les adresses prises comptent), et les étiquettes sans utilisateurs.
- **`omit-frame-pointers`** : quatre instructions par appel d'une fonction qui n'utilise jamais `BP` ; et des cadres réduits une fois que les variables locales ont quitté la mémoire.

| Vous voulez | Faites |
|---|---|
| le graphe d'une fonction | `sh fngraph.sh IN.asm NAME [OPTIONS]`, puis `dot -Tpng NAME.dot -o NAME.png` |
| le graphe du programme entier | `v32opt IN.asm -O0 --dot all.dot -o /dev/null` |
| `-O2` sans promotion | `-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| ce qu'ont fait `constant-folding` ou `dce` | un `diff` de la sortie avec et sans la passe (`-fno-constant-folding`, `-fno-dce`) |
| les phases, et le tour de nettoyage | `v32opt IN.asm -O2 -v -o /dev/null` |

Précédent : [Les passes à lucarne](10-the-peephole-passes.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Des registres au lieu de la mémoire](12-registers-instead-of-memory.fr.md)

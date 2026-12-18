[English](12-registers-instead-of-memory.md) | [Español](12-registers-instead-of-memory.es.md) | **Français**

# 12. Des registres au lieu de la mémoire

> **Parcours :** connaisseurs de l'assembleur (et les lecteurs étudiants et expérimentés qui suivent). Lisez d'abord les [chapitres 10](10-the-peephole-passes.fr.md) et [11](11-whole-function-analysis.fr.md). Il vous faut v32cc, le `compile` d'origine, v32opt, v32as, `packrom` et v32sim.

Un compilateur C pour Vircon32, celui d'origine comme v32cc, donne à chaque variable locale un mot en mémoire, dans le cadre de la fonction (`[BP-1]`, `[BP-2]`, …), et passe par un registre à chaque utilisation : charger, travailler, stocker. La machine a seize registres et une fonction compilée en utilise rarement plus de trois. Les passes de **promotion** de `-O2` déplacent une variable de son mot en mémoire vers un registre libre aussi longtemps que c'est sûr. Ce chapitre montre ce que cela fait à une boucle, quels registres une passe peut prendre (cela dépend de la convention d'appel), ce qui garde une variable en mémoire, et ce que vaut la promotion sur les jeux.

## Sommaire

- [L'exemple](#lexemple)
- [Ce que fait la promotion](#ce-que-fait-la-promotion)
- [Les trois passes](#les-trois-passes)
- [À qui sont ces registres ?](#à-qui-sont-ces-registres-)
- [Ce qui garde une variable en mémoire](#ce-qui-garde-une-variable-en-mémoire)
- [La promotion et `-O3`](#la-promotion-et--o3)
- [Vos variables dans le débogueur : `;@home`](#vos-variables-dans-le-débogueur--home)
- [Sur de vrais programmes](#sur-de-vrais-programmes)
- [Résumé](#résumé)

## L'exemple

[`examples/ch12-registers/regs.c`](examples/ch12-registers/regs.c) additionne 64 nombres trois fois, dans trois fonctions qui ne diffèrent que par ce qu'elles font d'autre :

```c
int sum( int n )                    // rien d'autre : aucun appel
{
    int i;
    int s;
    s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ];
    return s;
}

int sum_twice( int n )              // un appel dans la boucle
...
        s += twice( data[ i ] );

int escapes( int n )                // après la boucle, l'adresse de s sort de la fonction
...
    bump( &s );
```

`main` en lance une par trame, à tour de rôle, avec une trame inactive entre les tours. [`build.sh`](examples/ch12-registers/build.sh) le compile de l'une de trois façons (`stock` : le `compile` d'origine ; `v32cc` ; `v32cc1` : v32cc avec `-O1`, qui écrit les indications du [chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur)), l'optimise et emballe une cartouche. [`cycles.sh`](examples/ch12-registers/cycles.sh) lance les cartouches dans v32sim et affiche ce que chaque fonction ajoute à la trame inactive, en cycles par appel :

```sh
cd examples/ch12-registers
sh build.sh v32cc1                  # sans options : pas de v32opt     -> bin/regs-v32cc1.v32
sh build.sh v32cc1 -O2              #                                  -> bin/regs-v32cc1-O2.v32
TAG=v32cc1-O2np sh build.sh v32cc1 -O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops
sh cycles.sh bin/*.v32
```

Les résultats, pour les trois compilateurs :

| Version | `sum` | `sum_twice` | `escapes` | octets du `.vbin` |
|---|---|---|---|---|
| d'origine, brut | 1049 | 1759 | 1064 | 1828 |
| d'origine, `-O1` | 1047 | 1629 | 1062 | 1772 |
| d'origine, `-O2`, promotion désactivée | 1047 | 1629 | 1062 | 1120 |
| d'origine, `-O2` | **663** | 1629 | 1062 | 1060 |
| v32cc, brut | 1043 | 1811 | 1056 | 1052 |
| v32cc, `-O2`, promotion désactivée | 1042 | 1810 | 1055 | 1000 |
| v32cc, `-O2` | **660** | 1810 | 1055 | 948 |
| v32cc `-O1`, brut | 1043 | 1811 | 1056 | 1052 |
| v32cc `-O1`, `-O2`, promotion désactivée | 1042 | 1810 | 1054 | 996 |
| v32cc `-O1`, `-O2` | **656** | **1493** | **798** | 840 |

(La version d'origine est tellement plus grosse sans optimisation, et tellement plus petite à `-O2`, parce que le compilateur d'origine compile chaque fonction du SDK qu'amènent les en-têtes, et que `dce` les supprime : [chapitre 11](11-whole-function-analysis.fr.md#dce--les-fonctions-que-personne-nappelle).)

Trois choses à voir. La promotion fait passer `sum` d'environ 1045 cycles à environ 660, avec chaque compilateur, et rien d'autre dans `-O2` n'y change quoi que ce soit. Elle n'aide `sum_twice`, qui appelle une fonction dans sa boucle, et `escapes` qu'avec les indications de v32cc. La suite du chapitre explique chacune de ces choses.

## Ce que fait la promotion

`sum` telle que v32cc l'a écrite (la version `-O1` : le code est le même que sans `-O1`, plus les lignes d'indications) :

```
__function_sum:
  push BP
  mov BP, SP
  isub SP, 2                ; i est [BP-1], s est [BP-2]
  mov R0, 0
  mov [BP-2], R0            ; s = 0
  mov R0, 0
  mov [BP-1], R0            ; i = 0
.for_9_start:
  mov R0, [BP-1]            ; i < n ?
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
  mov R0, [BP-2]            ; s += data[ i ]
  mov R1, global_data
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
.for_9_continue:
  mov R0, [BP-1]            ; i++
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
  mov R0, [BP-2]            ; return s
.return:
  mov SP, BP
  pop BP
  ret
```

(Commentaires ajoutés.) Seize instructions par tour, dont six chargements et stockages de `i` et `s`. Et `v32opt -O2 -d` :

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R3 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
    mov R3, 0
; [DEBUG peephole-movs] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R4, R0
    mov R4, 0
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
; [DEBUG promote-regs] mov R0, [BP-2]
; [DEBUG peephole-copies] mov R0, R3
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R4
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R4
  mov R1, [R1]
; [DEBUG peephole-copies] iadd R0, R1
    iadd R3, R1
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R4
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R4
; [DEBUG peephole-copies] iadd R1, 1
    iadd R4, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R4, R1
  jmp .for_9_start
.for_9_end:
; [DEBUG promote-regs] mov R0, [BP-2]
    mov R0, R3
.return:
  mov SP, BP
  pop BP
  ret
```

Lisez l'histoire de chaque ligne, comme au [chapitre 9](09-reading-the-output.fr.md#-d--chaque-changement-et-qui-la-fait) :

1. **La promotion.** `promote-regs` a choisi `R4` pour `i` et `R3` pour `s`. Elle a ensuite réécrit chaque utilisation de `[BP-1]` et `[BP-2]` vers le registre : `mov R0, [BP-1]` est devenu `mov R0, R4`, `mov [BP-2], R0` est devenu `mov R3, R0`, et ainsi de suite. Un chargement au début n'était pas nécessaire : les deux variables sont écrites avant d'être lues (« always written before read: no load »). Pas de stockage à la fin non plus : quand la fonction retourne, son cadre a disparu.
2. **Le nettoyage.** À elle seule, la promotion n'a rien économisé : `mov R0, R4` prend un cycle, comme `mov R0, [BP-1]`. Ce qu'elle a fait, c'est transformer le trafic mémoire en copies de registres, et c'est exactement la forme que suppriment `peephole-copies` et `peephole-dead-regs` du [chapitre 10](10-the-peephole-passes.fr.md#registres-morts-et-copies). `s += data[i]` travaille maintenant directement sur `R3` (`iadd R3, R1`), et `i++` tient en une instruction (`iadd R4, 1`).
3. **Le cadre.** Comme plus aucune variable locale n'est en mémoire, `isub SP, 2` réserve de la place que personne n'utilise, et `omit-frame-pointers` le supprime ([chapitre 11](11-whole-function-analysis.fr.md#omit-frame-pointers--les-cadres-que-personne-nutilise)). Le cadre lui-même reste : `n` est toujours lu en `[BP+2]`.

Dix instructions par tour au lieu de seize. Sur 64 tours, cela fait 384 cycles, et `cycles.sh` a mesuré 1042 → 656 (386). `n` est resté en mémoire : les passes de promotion ne touchent jamais aux paramètres (`[BP+N]`), car un paramètre est déjà en mémoire quand la fonction commence, et une copie coûterait un chargement pour en économiser un.

## Les trois passes

Toutes les trois font ce qui vient d'être montré : choisir des variables assez utilisées sur une portion de code, les réécrire vers des registres libres, et ajouter un chargement et un stockage aux bords de la portion là où il en faut. Elles diffèrent par la portion.

| Passe | La portion | Chargement | Stockage |
|---|---|---|---|
| `promote-regs` | chaque **portion sans CALL** d'une fonction : avant le premier `call`, entre deux appels, après le dernier, si le contrôle n'y entre que par le haut et n'en sort que par le bas | en haut | avant le `call` qui la termine, si la variable est lue après l'appel |
| `promote-leaf` | une **fonction feuille** entière (aucun `call`) | après le prologue | aucun |
| `promote-loops` | une **boucle sans `call`**, dans une fonction qui contient des appels | avant la première étiquette de la boucle (exécuté une fois) | après la sortie de la boucle (seulement si quelque chose la lit ensuite) |

Elles tournent dans cet ordre, à chaque tour ([chapitre 11](11-whole-function-analysis.fr.md#comment-se-déroule--o2)), et la première qui prend une variable la garde. Une fonction feuille est une seule portion sans CALL, donc `promote-regs` y arrive généralement en premier. Dans cet exemple, `-t` indique `promote-regs:14` et `promote-loops:5`. `promote-loops` a pris la boucle `for` de `main` qui remplit `data[]`, parce que `main` contient des appels. `promote-leaf` ne prend `sum` que lorsque `promote-regs` est désactivée (`-fno-promote-regs` : `promote-leaf:9`).

`-d` nomme la passe et le registre pour chaque variable, et `--trigger-max` compte un par variable promue, donc une promotion suspecte peut être retrouvée avec la recherche par dichotomie du [chapitre 7](07-when-something-breaks.fr.md).

## À qui sont ces registres ?

Un registre n'est libre que si personne d'autre n'a besoin de ce qu'il contient. À l'intérieur de la fonction, la passe le vérifie elle-même : le registre ne doit pas apparaître dans la portion, et la question de vivacité du chapitre 10 doit montrer que rien ne le lit avant de l'écrire. (`R11` à `R13` ne sont jamais choisis : les instructions de chaînes les utilisent sans les nommer.) En dehors de la fonction, il y a l'appelant. L'appelant s'attend-il à ce que le registre contienne la même valeur après l'appel ? C'est la **convention d'appel** du [chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur), et elle a deux réponses :

- **Sauvegarde par l'appelé** (*callee-save*, le compilateur d'origine) : une fonction doit rendre chaque registre qu'elle modifie. Les fonctions du compilateur d'origine empilent les registres qu'elles utilisent à l'entrée et les dépilent avant de retourner, parce que leurs appelants gardent des valeurs dans `R1`, `R2`, … à travers les appels. Un registre promu doit être sauvegardé de la même façon.
- **Sauvegarde par l'appelant** (*caller-save*, v32cc, v32lua) : un appel peut modifier n'importe quel registre, et l'appelant ne garde rien dans un registre à travers un appel. Un registre promu n'a pas besoin d'être sauvegardé.

v32opt sait laquelle s'applique grâce à l'en-tête `;@hints`. Sans en-tête, il suppose la sauvegarde par l'appelé, le choix sûr : vrai pour le compilateur d'origine, et seulement coûteux (jamais faux) pour un compilateur qui sauvegarde en réalité par l'appelant. Voici `sum` du compilateur d'origine à `-O2` :

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
  push R1
; [DEBUG omit-frame-pointers] push R2
    PUSH R4
    PUSH R5
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R5 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R5 is promoted below, so the function now saves it (callee-save ABI)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R4 is promoted below, so the function now saves it (callee-save ABI)
...
__function_sum_return:
    POP R5
    POP R4
; [DEBUG omit-frame-pointers] pop R2
  pop R1
  mov SP, BP
  pop BP
  ret
```

Le compilateur d'origine a sauvegardé `R1` et `R2`, les deux registres qu'il utilisait. La passe a ajouté `push R4` / `push R5` et les dépilements correspondants : quatre instructions de plus par appel. Ensuite, le nettoyage du cadre de `omit-frame-pointers` a vu que `R2` n'est plus utilisé nulle part dans la fonction et a supprimé son empilement et son dépilement, ainsi que l'`isub`. La version d'origine de `sum` coûte donc 663 cycles, celle de v32cc sans indications 660 (elle aussi reçoit des sauvegardes dont elle n'a pas besoin), et v32cc avec indications 656.

La passe n'ajoute une sauvegarde que lorsque la variable est assez utilisée pour payer les deux instructions de plus par appel, et seulement dans `R4` à `R10`. Elle n'en ajoute aucune quand les sorties de la fonction ne sont pas le simple `mov SP, BP` / `pop BP` / `ret`, ou quand quelque chose saute hors de la fonction. Et elle n'en ajoute aucune quand un `[SP+k]` de la fonction peut atteindre le mot qu'utiliserait le nouveau `push` ([plus bas](#spk-et-la-nouvelle-sauvegarde)).

## Ce qui garde une variable en mémoire

### Un appel

`sum_twice`, c'est `sum` avec un appel dans la boucle, et sans indications aucune passe de promotion n'y touche : 1810 cycles à `-O2` comme sans, avec le compilateur d'origine et avec v32cc seul. La boucle n'est pas sans CALL, donc `promote-loops` ne la prend pas. `promote-regs` devrait la couper en deux portions à l'appel, mais on ne doit entrer dans une portion que par le haut, et l'arc arrière de la boucle rentre à nouveau dans la partie haute par le bas. Les variables restent donc en mémoire.

C'est à cela que ressemblent la plupart des boucles d'un jeu, parce que les boucles d'un jeu appellent le SDK (dessine ceci, joue cela). C'est aussi pourquoi `calculation` au [chapitre 11](11-whole-function-analysis.fr.md#--dot--dessiner-le-graphe) n'a pas changé à `-O2`.

Il y a un passage, si l'on dit à v32opt **quels registres l'appel modifie**. Une ligne `;@fn F clobbers=R0,R1` dit que la fonction `F` ne modifie que ces registres, y compris par les fonctions qu'elle appelle. Une variable promue dans n'importe quel autre registre survit alors à l'appel, sans sauvegarde ni rechargement. v32lua écrit de telles lignes pour ses routines d'exécution, et v32cc avec `-O1` en écrit une pour chaque fonction qu'il peut (il les calcule au moment de lier le programme, à partir du code de chaque fonction et de tout ce qu'elle appelle) :

```
;@fn __function_twice leaf escapes=none clobbers=R0
;@fn __function_sum_twice escapes=none clobbers=R0-R2
```

`twice` ne modifie que `R0` (elle sauvegarde et restaure `BP` elle-même). La version `-O2` du tableau ci-dessus donne donc :

```
__function_sum_twice:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov [BP-1], R0
    MOV R3, 0
    MOV R5, 0
.for_10_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_10_end
    mov R4, R5
  mov R1, global_data
    iadd R1, R3
  mov R1, [R1]
  mov [SP], R1
  call __function_twice
  mov R1, R0
    mov R0, R4
  iadd R0, R1
    mov R5, R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
.for_10_end:
    MOV [BP-2], R5
    MOV R0, R5
.return:
  mov SP, BP
  pop BP
  ret
```

`promote-loops` (13 occurrences) a mis `i` dans `R3`, `s` dans `R5`, et le temporaire du compilateur `[BP-3]` dans `R4`, tous des registres que `twice` laisse intacts. La fonction est passée de 1810 à 1493 cycles par appel. Il reste deux stockages avant la boucle et un après, que plus rien ne lit. Ils coûtent trois cycles par appel, pas par tour, et aucune passe ne les supprime.

`sum_twice` elle-même modifie maintenant aussi `R3` à `R5`, ce que sa propre liste ne disait pas. v32opt le vérifie à la fin de chaque exécution : il compare ce que chaque fonction et les fonctions qu'elle appelle modifient dans la sortie avec l'entrée, et élargit les listes qu'il écrit (la sortie dit `;@fn __function_sum_twice escapes=none clobbers=R0-R5`). Si un appelant avait gardé l'une de ses propres valeurs dans `R3` à travers un appel de `sum_twice`, en se fiant à l'ancienne liste, cette valeur serait maintenant détruite. v32opt le signale alors et se relance sans cette liste (`-v` le montre : `optimizing again with --clobbers-ignore=__function_sum_twice`). Personne n'appelle `sum_twice` de cette façon ici, il n'y a donc pas de seconde exécution. Sur Pong en C à `-O3`, il y en a une, qui abandonne les listes de 20 fonctions. Le jeu reste plus rapide que sans listes (voir plus bas).

> [!NOTE]
> Une liste `clobbers=` est une promesse, comme toute indication. Une liste fausse rend la cartouche optimisée fausse. Les listes de v32cc sont vérifiées par ses tests. Si vous en écrivez une à la main, pour une routine en assembleur, ne l'écrivez que pour du code que vous avez lu, et relisez-la quand ce code change. Le [chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#écrire-des-indications-à-la-main) porte sur l'écriture d'indications à la main.

### Une adresse qui sort de la fonction

`escapes` se termine par `bump( &s )`. v32cc l'écrit sous la forme `lea R0, [BP-2]` et passe `R0`. À partir de là, une autre fonction peut lire et écrire `s` par un pointeur, donc `s` doit être en mémoire chaque fois que cela peut arriver. En général, v32opt ne peut pas savoir où va un tel pointeur. Quand l'adresse d'un mot quelconque du cadre est prise (`lea R, [BP-N]`, `mov R, BP`, `iadd R, BP`, ou la même chose avec `SP`), il garde **toutes** les variables de la fonction en mémoire. C'est pourquoi `escapes` n'a pas changé dans les versions d'origine et v32cc seul.

Les indications de v32cc sont plus précises. Avec `-O1`, il écrit quels mots s'échappent :

```
;@fn __function_escapes escapes=-2 clobbers=R0-R2
```

Seulement `[BP-2]`, c'est-à-dire `s`. `i` peut donc être promue, dans la portion sans CALL avant l'appel :

```
.for_11_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_11_end
  mov R0, [BP-2]
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R3
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R3
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
```

`s` est toujours chargée et stockée à chaque tour ; `i` ne l'est plus. 1054 → 798 cycles par appel. (Les versions `-O1` d'`escapes` coûtent un cycle de moins que les autres, avec ou sans promotion : v32cc indique que `bump` ne renvoie rien, `returns=0`, donc la copie du résultat dans `R0` à sa fin est supprimée comme morte.)

### `[SP+k]` et la nouvelle sauvegarde

Quand le compilateur d'origine passe des arguments, il réserve leur place avec un second `isub SP, N` juste avant l'appel, et les écrit en `[SP]`, `[SP+1]`. v32cc réserve les variables locales et les arguments sortants avec un seul `isub` au début. Son `[SP]` est le mot le plus bas de ce bloc, qui est aussi exactement l'endroit où un `push` ajouté après l'`isub` placerait son registre sauvegardé. Et le `pop` final donnerait à l'appelant l'argument au lieu de la valeur sauvegardée. Donc, en mode sauvegarde par l'appelé, une fonction contenant un `[SP+k]` qui peut atteindre ce mot ne reçoit aucune nouvelle sauvegarde, et une variable qui en aurait besoin reste en mémoire.

Cette combinaison, la sortie de v32cc sans l'en-tête, lue comme sauvegarde par l'appelé, est celle qui perd le plus. `sum_twice` à `-O3`, où `twice` est collée dans la boucle et où l'appel a disparu ([plus bas](#la-promotion-et--o3)), coûtait 550 cycles avec le compilateur d'origine, 471 avec v32cc et ses indications, et **1234** avec v32cc sans. La boucle intégrée écrit toujours son argument en `[SP]`, donc aucune sauvegarde n'a pu être ajoutée, et rien n'a été promu. Avec l'en-tête, il n'y a rien à sauvegarder, et cette limite ne s'applique jamais. C'est la meilleure raison de compiler avec le `-O1` de v32cc chaque fois que vous utilisez v32opt.

### Le reste

- **Pas de cadre.** Une fonction sans `mov BP, SP` (écrite à la main, ou `naked`) n'a pas de mots de cadre à promouvoir.
- **Des sauts qui entrent dans la portion ou en sortent.** Un `goto` dans une boucle, ou un saut depuis l'intérieur de la portion au-delà de l'endroit où irait le stockage, rend la portion dangereuse, et elle est ignorée. Une boucle qui ne peut pas être promue n'empêche pas d'essayer les boucles qu'elle contient.
- **Pas de registre libre.** Chaque variable promue a besoin de son propre registre pendant toute la portion. Quand il y a plus de candidates que de registres, les variables des boucles internes l'emportent, parce que leurs utilisations sont pondérées par l'imbrication.
- **Les paramètres.** Jamais : voir [plus haut](#ce-que-fait-la-promotion).

## La promotion et `-O3`

`-O3` ajoute l'intégration en ligne, qui colle une petite fonction dans son appelant ([chapitre 13](13-inlining-and-loops.fr.md)). Une boucle dont le seul appel visait une petite fonction est alors sans CALL, et les passes de promotion, qui tournent à nouveau à chaque tour, peuvent la prendre :

| Version | `sum` | `sum_twice` | `escapes` |
|---|---|---|---|
| d'origine, `-O3` | 338 | 550 | 992 |
| v32cc, `-O3` | 335 | **1234** | 983 |
| v32cc `-O1`, `-O3` | 327 | 471 | 665 |

Les passes de boucles de `-O3` expliquent le reste du gain sur `sum` et `escapes` : c'est le [chapitre 13](13-inlining-and-loops.fr.md). Ce qui compte ici, c'est la colonne du milieu. L'intégration en ligne a supprimé l'appel de `sum_twice` dans les trois versions. La promotion a ensuite fonctionné là où elle avait le droit d'ajouter des sauvegardes, ou n'en avait pas besoin : d'origine 550, v32cc avec indications 471. Elle n'a pas fonctionné dans la seule version où elle ne pouvait pas en ajouter : 1234.

## Vos variables dans le débogueur : `;@home`

Quand v32cc compile avec `-g`, il enregistre où vit chaque variable (`;@var i loc=BP-1 type=int`), pour que le débogueur de v32sim puisse l'afficher. Une promotion déplace la variable, et v32opt garde l'enregistrement exact : il écrit une ligne `;@home FROM TO` là où la variable se déplace, et réécrit les lignes `;@var` entre les deux :

```sh
v32cc -S -O1 -g regs.c -o g.asm
v32opt g.asm -O2 -o gO2.asm
```

```
__function_sum:
  push BP
  mov BP, SP
;@home BP-1 R4
;@home BP-2 R3
;@var n loc=BP+2 type=int
;@var i loc=R4 type=int
;@var s loc=R3 type=int
```

(Les lignes `;@src` sont omises ici.) `v32as` les transforme en plages d'adresses que lit le débogueur. Une variable qui retourne en mémoire avant un appel y reçoit un `;@home R4 BP-1`, et une variable qui disparaît complètement (le compteur d'une boucle entièrement déroulée) est notée `optimized-out`. Le débogage d'une version optimisée est le sujet du [chapitre 19](19-debugging-optimized-code.fr.md) ; `--check-vars` vérifie que les enregistrements correspondent toujours au code.

## Sur de vrais programmes

Les jeux des chapitres précédents, à `-O3` avec et sans les passes de promotion (`levels.sh`, les mêmes entrées qu'au [chapitre 11](11-whole-function-analysis.fr.md#sur-de-vrais-programmes)) :

| Jeu | `-O3`, promotion désactivée | `-O3` |
|---|---|---|
| Pong en C, v32cc `-O1` | 17456 octets, 1738 / 3826 | 17156, 1724 / **3575** |
| Pong en C++, `compile` d'origine | 21528 octets, 2402 / 2980 | 21264, 2402 / 2979 |
| Pong en Lua, v32lua | 67432 octets, 4094 / 5048 | 67376, 4049 / 5003 |

(Cycles par trame, moyenne / max ; la version Lua sans promotion avait aussi `-fno-lua-loop-var`. Chaque version avait la signature de son jeu.)

En moyenne, la promotion rapporte peu dans ces jeux : 14 cycles par trame dans Pong en C, aucun dans Pong en C++, 45 (1 %) dans Pong en Lua. Une trame de Pong, ce sont surtout des appels : pour dessiner, pour lire la manette, pour jouer un son. Les boucles qui font de nombreux tours sans appel, là où la promotion paie comme pour `sum`, sont rares. L'exception est la **pire trame** de Pong en C, plus rapide de 251 cycles (7 %). Comparez avec le [chapitre 8](08-your-language.fr.md#le-c-avec-v32cc-et-son--o1) : Pong en C sans les indications de v32cc avait une pire trame de 3827 à `-O3`, à un cycle du chiffre obtenu ici sans promotion. Sans l'en-tête, la promotion qui fait la différence dans cette trame n'a pas lieu.

La promotion est donc la passe à laquelle penser quand votre jeu a une boucle à lui qui tourne de nombreuses fois par trame (un système de particules, un test de collision sur de nombreux objets, une carte de tuiles). Gardez les appels hors de cette boucle, ou laissez `-O3` intégrer les petits. Compilez-la avec le `-O1` de v32cc. Puis vérifiez avec `-d` que ses variables sont parties dans des registres.

## Résumé

- Une variable locale vit dans un mot du cadre. La promotion lui donne un registre pour une portion de code. Le nettoyage de `-O1` supprime ensuite les copies, et c'est de là que viennent les cycles : `sum` est passée de 16 à 10 instructions par tour.
- `promote-regs` travaille sur les portions sans CALL, `promote-leaf` sur des fonctions feuilles entières, `promote-loops` sur les boucles sans CALL. Les paramètres ne sont jamais promus.
- **Sauvegarde par l'appelé** (d'origine, et toute entrée sans en-tête) : un registre promu est sauvegardé et restauré, si les utilisations le justifient, dans `R4`–`R10`, et pas là où un `[SP+k]` peut atteindre la sauvegarde. **Sauvegarde par l'appelant** (v32cc `-O1`, v32lua) : rien à sauvegarder.
- Ce qui garde une variable en mémoire : un **appel** dans la boucle (sauf si `;@fn F clobbers=` dit quels registres survivent ; v32cc `-O1` écrit ces listes, et v32opt les garde exactes), une **adresse** d'un mot du cadre qui s'échappe (tout le cadre, ou seulement les mots que nomme `escapes=`), l'absence de registre libre, des sauts qui entrent dans la portion ou en sortent.
- L'intégration en ligne de `-O3` supprime des appels, et les passes de promotion ont une nouvelle chance.
- Avec `-g`, `;@home` et les lignes `;@var` réécrites gardent juste la vue qu'a le débogueur de vos variables.

| Vous voulez | Faites |
|---|---|
| voir ce qui a été promu, et où | `v32opt IN.asm -O2 -d -o OUT.asm`, puis `grep PROMOTE OUT.asm` |
| `-O2` sans promotion | `-fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| garder en mémoire les boucles avec appels, même avec `clobbers=` | `-fno-promote-loops-calls` |
| la promotion sans sauvegardes, depuis v32cc | compilez avec `v32cc -O1` (l'en-tête `;@hints`) |
| le coût par appel d'une fonction | une trame qui l'appelle moins une trame qui ne l'appelle pas (`cycles.sh`) |

Précédent : [Analyse de la fonction entière](11-whole-function-analysis.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Intégration en ligne et boucles](13-inlining-and-loops.fr.md)

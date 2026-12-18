[English](10-the-peephole-passes.md) | [Español](10-the-peephole-passes.es.md) | **Français**

# 10. Les passes à lucarne

> **Parcours :** lecteur qui connaît l'assembleur (et les lecteurs étudiants et expérimentés qui suivent). Lisez d'abord le [chapitre 9](09-reading-the-output.fr.md) : ce chapitre utilise ses outils (`-t`, `-d` et le modèle de coût) à chaque page. Il vous faut v32opt et v32as ; les mesures de la fin utilisent aussi v32c++, les outils Vircon32 d'origine et v32sim.

`-O1`, ce sont dix-sept passes, et toutes fonctionnent de la même façon. Chacune regarde quelques instructions à la fois, par une petite « lucarne » (*peephole*), et réécrit une forme qu'elle reconnaît en une forme plus courte qui fait la même chose. Aucune n'a besoin de comprendre la fonction entière. Ce chapitre les répartit en cinq familles et montre chacune à l'œuvre : seule, sur un petit fichier conçu pour elle ; ensemble, sur le même fichier ; et sur de vrais programmes. Il se termine par ce au-delà de quoi une lucarne ne peut pas voir, là où commencent les chapitres 11 et 12.

## Sommaire

- [Comment s'exécute `-O1`](#comment-sexécute--o1)
- [Le fichier de travaux pratiques](#le-fichier-de-travaux-pratiques)
- [Paires et déplacements](#paires-et-déplacements)
- [Transfert et rechargements](#transfert-et-rechargements)
- [Algèbre et réduction de force](#algèbre-et-réduction-de-force)
- [Sauts](#sauts)
- [Registres morts et copies](#registres-morts-et-copies)
- [Les passes ensemble](#les-passes-ensemble)
- [Ce au-delà de quoi une lucarne ne voit pas](#ce-quune-passe-à-lucarne-ne-peut-pas-voir)
- [Sur de vrais programmes](#sur-de-vrais-programmes)
- [Résumé](#résumé)

## Comment s'exécute `-O1`

Une passe à lucarne parcourt le programme de haut en bas et teste chaque position contre ses formes. Une forme, c'est quelques instructions voisines (`ieq` puis `cib` sur le même registre), et généralement aussi une condition que la passe doit vérifier : que rien entre-temps ne change la valeur, ou qu'un registre n'est plus jamais lu. La passe réécrit les formes dont la condition est remplie et laisse les autres telles quelles.

`-O1` exécute ses dix-sept passes en un **tour**, toujours dans cet ordre :

| # | passe | # | passe |
|---|---|---|---|
| 1 | `peephole-compiler-myopia` | 10 | `peephole-immediate-prop` |
| 2 | `peephole-forwarding` | 11 | `peephole-jmp-chain` |
| 3 | `peephole-immediates` | 12 | `peephole-shifts` |
| 4 | `peephole-reduce` | 13 | `peephole-zero-test` |
| 5 | `peephole-algebra` | 14 | `peephole-copies` |
| 6 | `peephole-pairs` | 15 | `peephole-dead-regs` |
| 7 | `peephole-movs` | 16 | `peephole-abs` |
| 8 | `peephole-dead-stores` | 17 | `peephole-jumps` |
| 9 | `peephole-loads` | | |

Il répète ensuite le tour jusqu'à ce qu'un tour ne change plus rien (ou que `-fmax-passes=N` tours se soient exécutés). Le travail d'une passe crée souvent une forme pour une passe ultérieure : une copie que `peephole-copies` cesse d'utiliser devient une écriture morte pour `peephole-dead-regs`, qui vient après elle dans le même tour. `-v` affiche chaque tour qui a fait quelque chose. Le Pong en C a pris deux tours (119 changements, puis 1) ; le Pong en Lua en a pris quatre (1737, 47, 8, 1). (L'ordre se trouve dans le `main.c` de v32opt, et les programmes Lua reçoivent une dix-huitième passe, `peephole-lua-checks`, avant les autres : [chapitre 8](08-your-language.fr.md#lua-avec-v32lua).)

## Le fichier de travaux pratiques

[`examples/ch10-peephole/peephole.asm`](examples/ch10-peephole/peephole.asm) contient une petite fonction par passe, qui renferme la forme que cherche cette passe, et un `main` qui les appelle l'une après l'autre. Il s'assemble (`v32as peephole.asm`), mais ne fait rien d'utile quand on l'exécute. [`onepass.sh`](examples/ch10-peephole/onepass.sh) exécute une seule passe sur lui, par-dessus `-O0`, et affiche le décompte de `-t` et chaque fonction que la passe a modifiée, telle que `-d` l'a écrite :

```sh
cd examples/ch10-peephole
sh onepass.sh peephole-pairs        # une passe : v32opt peephole.asm -O0 -fpeephole-pairs -d
sh onepass.sh -O1                   # un niveau : v32opt peephole.asm -O1 -d
```

La lecture de `-d` se fait comme au [chapitre 9](09-reading-the-output.fr.md#-d--chaque-changement-et-qui-la-fait) : `; [DEBUG pass] old` est une ligne que la passe a supprimée ou remplacée, une ligne indentée de quatre espaces est une ligne qu'une passe a écrite, et le reste n'a pas été touché. `-d` supprime les commentaires en fin des lignes qu'il réécrit, donc les commentaires du fichier de travaux pratiques n'apparaissent que sur les lignes non touchées.

Chaque sortie de ce chapitre est ce qu'a affiché v32opt `20261207-release`. Deux choses méritent d'être connues avant de les lire :

- **Une passe peut trouver des formes dans d'autres fonctions.** Plusieurs passes se recoupent : `peephole-algebra`, exécutée seule, fait aussi le travail de `peephole-reduce`. La sortie montre chaque fonction qu'une passe a modifiée, pas seulement celle qui porte son nom.
- **Les fonctions partagent les registres.** v32opt suit les appels ([plus bas](#registres-morts-et-copies)), et `main` appelle les fonctions à la suite, donc un registre qu'une fonction laisse derrière elle peut être lu par la suivante. Cela conserve quelques instructions qui sinon disparaîtraient, et les sorties indiquent où.

## Paires et déplacements

Deux passes cherchent des instructions qui annulent, ou répètent, celle d'avant.

**`peephole-pairs`** supprime une instruction qu'une voisine rend inutile :

```
_pairs:                  ; peephole-pairs
  ieq R0, R1
; [DEBUG peephole-pairs] cib R0
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] bnot R2
; [DEBUG peephole-pairs] push R3
; [DEBUG peephole-pairs] pop R3
  ret
```

`cib` transforme une valeur en 0 ou 1, et `ieq` a déjà laissé 0 ou 1. Un `bnot` annule le `bnot` qui le précède. Un `push` suivi d'un `pop` du même registre laisse le registre comme la pile là où ils étaient. Le décompte a été `peephole-pairs:5` : `-t` compte des instructions, pas des formes.

La paire `push`/`pop` n'a pas besoin d'être contiguë. v32lua sauvegarde une valeur sur la pile autour d'un code susceptible d'appeler une fonction, et quand ce code se révèle n'être qu'un seul `MOV`, la paire n'a plus rien à protéger. Voici un extrait du Pong en Lua en `-O1` :

```
    MOV   R1, [BP + 2] ; load 'player'
; [DEBUG peephole-pairs] PUSH R1
    MOV   R2, 0x3F800000 ; 1
; [DEBUG peephole-pairs] POP R1
```

Le `MOV` entre les deux ne change ni `R1` ni la pile, donc la paire disparaît. Dans le Pong en Lua, cette passe a supprimé 422 instructions, presque toutes des paires de ce genre.

**`peephole-movs`** supprime un déplacement dont la destination contient déjà le résultat :

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
  mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
  mov R0, R2
  ret
```

Le second `mov R1, 100` répète le premier. Après `mov R2, R3`, les deux registres sont égaux, donc `mov R3, R2` (le déplacement « miroir ») ne change rien. La répétition n'a pas non plus besoin d'être contiguë, tant que rien entre-temps n'écrit le registre. Voici un extrait d'`itoa`, la fonction du SDK qui convertit un nombre en texte, telle que le compilateur d'origine l'a compilée dans le Pong en C++ :

```
  mov R0, 1073741824
  mov [BP-52], R0
; [DEBUG peephole-movs] mov R0, 1073741824
  mov R1, [BP+4]
```

Le C était `int half_complement = 0x40000000; int half_complement_mod = 0x40000000 % base;`. Le compilateur a chargé la constante une fois pour chaque instruction C. Le rangement entre les deux lit `R0` mais ne le modifie pas, donc le second chargement disparaît.

## Transfert et rechargements

Quatre passes travaillent sur la mémoire. Un compilateur qui garde chaque variable en mémoire écrit une valeur et la relit, souvent à la ligne suivante. La lecture est inutile tant que la valeur est encore dans un registre.

**`peephole-forwarding`** remplace le chargement d'un mot qui vient d'être rangé par une copie du registre qui l'a rangé :

```
_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
    MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret
```

La passe ne conserve ce qu'elle sait à travers un rangement vers un autre mot que si elle peut établir que les deux ne peuvent pas être le même : deux décalages par rapport à un même registre inchangé, ou deux adresses constantes différentes (`mov [global_x], R1` / `mov [global_y], R2` / `mov R3, [global_x]` lit toujours `R1`).

`mov R2, R1` a ici la même taille que `mov R2, [BP-1]`, mais ne lit pas la mémoire. La passe est aussi allée un pas plus loin : le `mov R0, R2` suivant lit désormais `R1` directement. À lui seul, cela ne change aucune taille. Avec les autres passes (plus bas), la copie dans `R2` disparaît.

**`peephole-compiler-myopia`** applique la même idée quand le chargement revient dans le registre qui a rangé le mot :

```
_myopia:                 ; peephole-compiler-myopia
  mov [BP-2], R0
; [DEBUG peephole-compiler-myopia] mov R0, [BP-2]
  ret
```

`R0` contient toujours le mot, donc le rechargement disparaît, avec son immédiat : deux mots et un cycle. Son nom (« myopie du compilateur ») vient de la façon dont travaille un compilateur simple : il compile chaque instruction C comme s'il ne pouvait pas voir la précédente. C'est la passe la plus fréquente dans le Pong en C++ compilé avec le compilateur d'origine (35 occurrences).

**`peephole-loads`** traite deux chargements du même mot :

```
_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
  iadd R1, R2
  mov R0, R1
  ret
```

Le second chargement devient une copie du premier, plus court d'un mot (pas d'immédiat).

**`peephole-dead-stores`** supprime une écriture écrasée avant que quoi que ce soit ne la lise :

```
_dead_stores:            ; peephole-dead-stores
; [DEBUG peephole-dead-stores] mov [BP-3], R1
  mov [BP-3], R2
  ret
```

Le manuel de v32opt la décrit pour la mémoire, mais elle le fait aussi pour les registres. Exécutée seule sur le fichier de travaux pratiques, elle a aussi modifié deux autres fonctions :

```
_movs:                   ; peephole-movs
; [DEBUG peephole-dead-stores] mov R1, 100
  mov R1, 100           ; R1 contient déjà 100
...
_dead_regs:              ; peephole-dead-regs
  mov R1, R0            ; R1 n'est jamais lu
; [DEBUG peephole-dead-stores] mov R2, 7
  mov R2, R0
```

Le `mov R1, 100` répété a perdu cette fois sa première copie, et non la seconde. Dans les deux cas, il reste une instruction. Dans le Pong en Lua, cette passe a supprimé 55 instructions, par exemple le `MOV R0, BOXED_NIL` de v32lua, la valeur de retour par défaut d'une fonction, quand la fonction fixe sa propre valeur avant que quoi que ce soit ne lise `R0`.

Les quatre passes s'arrêtent aux mêmes choses : une instruction qui pourrait écrire le mot entre-temps (un rangement via un autre registre, qui pourrait pointer vers lui, ou un `CALL`), et une étiquette, où un saut venu d'ailleurs pourrait arriver avec d'autres valeurs ([plus bas](#ce-quune-passe-à-lucarne-ne-peut-pas-voir)).

## Algèbre et réduction de force

Six passes simplifient l'arithmétique sur un seul registre.

**`peephole-algebra`** supprime les instructions qui ne font rien, et transforme une multiplication par 2 en addition :

```
_algebra:                ; peephole-algebra
; [DEBUG peephole-algebra] mov R1, R1
; [DEBUG peephole-algebra] iadd R0, 0
; [DEBUG peephole-algebra] imul R0, 2
    IADD R0, R0
  ret


_reduce:                 ; peephole-reduce
; [DEBUG peephole-algebra] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-algebra] imul R2, 1
; [DEBUG peephole-algebra] idiv R3, 1
  iadd R0, R1
  ret
```

Sur Vircon32, chaque instruction prend un cycle, donc `iadd R0, R0` n'est pas plus rapide que `imul R0, 2` ; il est plus petit, car il n'a pas d'immédiat. Comme le montre la seconde fonction, `peephole-algebra` seule fait aussi tout le travail de `peephole-reduce`.

**`peephole-reduce`** est la passe de « réduction de force » : multiplications et divisions par 0, 1 et 2.

```
_reduce:                 ; peephole-reduce
; [DEBUG peephole-reduce] imul R1, 0
    MOV R1, 0
; [DEBUG peephole-reduce] imul R2, 1
; [DEBUG peephole-reduce] idiv R3, 1
  iadd R0, R1
  ret
```

(Elle a aussi changé le `imul R0, 2` de `_algebra` en `IADD R0, R0`.) Les versions flottantes n'ont droit qu'aux règles exactes : `FMUL R, 1.0` disparaît, `FMUL R, 0.0` reste, car l'infini multiplié par zéro n'est pas zéro. Dans le Pong en C++, elle s'est déclenchée deux fois, toutes deux dans `itoa` : `2 * half_complement_mod` et `2 * (half_complement / base)`.

**`peephole-shifts`** fait de même pour les décalages :

```
_shifts:                 ; peephole-shifts
; [DEBUG peephole-shifts] shl R0, 0
; [DEBUG peephole-shifts] shl R1, 1
    IADD R1, R1
  iadd R0, R1
  ret
```

**`peephole-immediates`** combine les additions et soustractions de constantes sur un même registre :

```
_immediates:             ; peephole-immediates
; [DEBUG peephole-immediates] iadd R0, 5
    IADD R0, 2
; [DEBUG peephole-immediates] isub R0, 3
; [DEBUG peephole-immediates] iadd R1, 10
; [DEBUG peephole-immediates] isub R1, 10
  ret
```

+5 −3 donne +2, et +10 −10 ne donne rien, donc les deux instructions disparaissent.

**`peephole-immediate-prop`** replie un `MOV` de constante dans l'arithmétique qui suit :

```
_immediate_prop:         ; peephole-immediate-prop
; [DEBUG peephole-immediate-prop] mov R0, 10
    MOV R0, 15
; [DEBUG peephole-immediate-prop] iadd R0, 5
  ret
```

Exécutée seule, elle a aussi fait le travail de `peephole-immediates` et supprimé `iadd R0, 0`, `imul R2, 1` et `idiv R3, 1` (`peephole-immediate-prop:7`). Elle n'agrandit jamais une instruction. Un repli dont le résultat ne tiendrait pas sur 32 bits est laissé tel quel, et `mov R1, 42` / `iadd R2, R1` n'est pas transformé en `iadd R2, 42`, car cela ajoute un immédiat à l'`iadd` et n'économise rien si le `mov` ne peut pas disparaître. Ce cas revient à `peephole-copies` ([plus bas](#registres-morts-et-copies)), qui vérifie qu'il le peut.

**`peephole-abs`** reconnaît une valeur absolue écrite de la manière longue, sous forme de comparaison, de branchement et de négation, et remplace les trois par `iabs` :

```
_abs:                    ; peephole-abs
  mov R0, R1
; [DEBUG peephole-abs] ilt R0, 0
; [DEBUG peephole-abs] jf R0, _abs_done
; [DEBUG peephole-abs] isgn R1
    IABS R1
  mov R0, R1
  ret
```

C'est ce que devient `if (x < 0) x = -x;`. En plus de deux instructions, cela supprime un branchement et l'étiquette, si bien que les passes qui s'arrêtent aux étiquettes peuvent désormais voir à travers cet endroit. Le 0 ou 1 de la comparaison dans `R0` n'est plus produit, donc la passe prouve d'abord que `R0` n'est pas lu ensuite. La même forme sur une variable encore en mémoire (chargement, comparaison, branchement, chargement, négation, rangement) est également reconnue. Deux formes ne le sont pas : un `if`/`else` qui calcule séparément les deux cas, et la version flottante, car la négation diffère de `fabs` pour −0,0 et pour les NaN.

## Sauts

Trois passes travaillent sur les sauts. Deux n'ont besoin que des étiquettes ; la troisième doit savoir quels registres sont lus plus tard.

**`peephole-jumps`** fait quatre nettoyages, dont trois ici :

```
_jumps:                  ; peephole-jumps
; [DEBUG peephole-jumps] jt R0, _jumps_test
    JF R0, _jumps_end
; [DEBUG peephole-jumps] jmp _jumps_end
_jumps_test:
  mov R0, 1
; [DEBUG peephole-jumps] jmp _jumps_end
; [DEBUG peephole-jumps] DEAD CODE ELIMINATED
; [DEBUG peephole-jumps] mov R0, 2
_jumps_end:
  ret
```

- **Un saut conditionnel par-dessus un saut** (`jt R0, A` / `jmp B` / `A:`) devient un seul saut conditionnel inversé (`jf R0, B`). C'est la forme que prend chaque `if` dans la sortie du compilateur d'origine.
- **Un saut vers la ligne suivante** : le second `jmp _jumps_end` atterrit là où l'exécution irait de toute façon. Il en va de même quand seuls des étiquettes, des commentaires ou des lignes vides séparent le saut de sa cible.
- **Le code inaccessible** : après un `jmp` inconditionnel, rien n'atteint `mov R0, 2` avant l'étiquette suivante, donc il disparaît. `-d` marque la séquence par `DEAD CODE ELIMINATED`.

Le quatrième nettoyage concerne un `jt`/`jf` vers la ligne suivante. Dans la sortie `-O1` du Pong en C++, le `if (!value) goto digits_stored;` d'`itoa` illustre exactement la première règle :

```
  bnot R0
; [DEBUG peephole-jumps] jf R0, __if_1647_end
    JT R0, __label_1667_digits_stored
; [DEBUG peephole-jumps] jmp __label_1667_digits_stored
__if_1647_end:
```

**`peephole-jmp-chain`** envoie un saut directement au bout d'une chaîne de sauts :

```
_jmp_chain:              ; peephole-jmp-chain
; [DEBUG peephole-jmp-chain] jt R0, _chain_1
    JT R0, _chain_end
  mov R0, 0
  ret
_chain_1:
; [DEBUG peephole-jmp-chain] jmp _chain_2
_chain_2:
; [DEBUG peephole-jmp-chain] jmp _chain_end
_chain_end:
  mov R0, 1
  ret
```

`jt R0, _chain_1` arrivait à `_chain_1` uniquement pour sauter encore deux fois, donc il va maintenant à `_chain_end`. Cela économise deux cycles chaque fois que le saut est pris. Les deux sauts du milieu peuvent alors disparaître, car aucun autre code ne saute vers `_chain_1` ou `_chain_2`, et l'instruction qui précède chacun d'eux ne continue jamais en séquence (un `ret`, puis le saut en cours de suppression). Un saut qui pourrait encore être atteint reste, et v32opt le garde fonctionnel. Une chaîne qui reboucle sur elle-même (`L: jmp L`) est laissée telle quelle.

La chaîne du fichier de travaux pratiques est assez courte pour que `peephole-jumps` seule supprime aussi ces deux sauts : chacun va à la ligne suivante. Une vraie chaîne est généralement plus étalée, comme dans la sortie de v32lua, où chaque fonction est contournée par un saut vers son étiquette `_skip` et où les contournements se suivent (`peephole-jmp-chain:4` dans le Pong en Lua).

**`peephole-zero-test`** sait que `jt` et `jf` testent déjà un registre par rapport à zéro :

```
_zero_test:              ; peephole-zero-test
; [DEBUG peephole-zero-test] mov R1, R0
; [DEBUG peephole-zero-test] ieq R1, 0
; [DEBUG peephole-zero-test] jt R1, _zero_test_is_zero
    JF    R0, _zero_test_is_zero
  mov R0, 1
  ret
_zero_test_is_zero:
  mov R0, 2
  ret
```

« Copier `R0`, demander si la copie vaut zéro, sauter si oui », c'est « sauter si `R0` est faux ». L'original laissait 0 ou 1 dans `R1` et le nouveau code non, donc la passe prouve d'abord que `R1` n'est plus jamais lu, d'un côté comme de l'autre du saut. Pour cela, elle suit les sauts et regarde dans les fonctions appelées, et tout ce qu'elle ne peut pas suivre compte comme une lecture. Comparaisons entières uniquement : `FEQ` traite −0,0 comme zéro, alors que `jf` teste les bits.

La même forme dans le Pong en C (le même `itoa`, venant de la copie de `string.h` fournie avec v32cc) est `value == 0x80000000`, réalisé par un `xor` et un test à zéro :

```
  xor R0, 0x80000000
; [DEBUG peephole-zero-test] ieq R0, 0
; [DEBUG peephole-zero-test] jf R0, .if_73_end
    JT    R0, .if_73_end
```

v32lua écrit souvent cette forme (le manuel de v32opt cite ses recherches de table en ligne), et c'est la quatrième passe la plus fréquente du Pong en Lua (111).

## Registres morts et copies

Les deux dernières passes nettoient derrière les autres, et derrière la promotion en registres de `-O2` ([chapitre 12](12-registers-instead-of-memory.fr.md)). Ce sont les seules passes de `-O1` qui regardent au-delà de quelques lignes : pour décider si un registre est relu un jour, elles suivent chaque chemin à partir de ce point, à travers les sauts et jusque dans les fonctions appelées. Tout ce qu'elles ne peuvent pas suivre (un saut vers une adresse contenue dans un registre, les registres `R11` à `R15`) compte comme une lecture. `R0` compte comme lu à chaque `ret`, car c'est la valeur de retour, sauf si les indications disent que la fonction ne renvoie rien (v32cc écrit `;@fn F returns=0` sur une fonction `void`). Un registre que l'appelant lit après l'appel compte aussi.

**`peephole-dead-regs`** supprime une instruction dont le seul effet est d'écrire un registre qui n'est jamais lu :

```
_dead_regs:              ; peephole-dead-regs
; [DEBUG peephole-dead-regs] mov R1, R0
; [DEBUG peephole-dead-regs] mov R2, 7
  mov R2, R0
  iadd R0, R2
  ret
```

`R1` n'est relu nulle part, et `R2` est réécrit avant d'être lu. Lancée seule sur le fichier de travaux pratiques, la passe a aussi retiré les deux `bnot R2` de `_pairs`, le premier `mov R1, 100` de `_movs` et `imul R2, 1` de `_reduce`. Ce qu'elle n'a pas retiré est tout aussi instructif :

```
_reduce:                 ; peephole-reduce
  imul R1, 0            ; x * 0 vaut 0
; [DEBUG peephole-dead-regs] imul R2, 1
  idiv R3, 1            ; x / 1 vaut x
  iadd R0, R1
  ret
```

`imul R1, 0` reste parce que `iadd R0, R1` le lit. `idiv R3, 1` reste parce qu'une division n'est jamais candidate : une division par un registre qui pourrait valoir zéro lève une erreur, et la passe ne retire que des instructions qui ne le peuvent pas. Et dans `_movs`, le second `mov R1, 100` reste parce que main appelle ensuite `_algebra`, dont le `mov R1, R1` lit `R1`. C'est la remarque « les registres sont partagés » du [fichier de travaux pratiques](#le-fichier-de-travaux-pratiques) en action.

**`peephole-copies`** supprime les copies qui restent après qu'une valeur a été placée dans un registre pour y être travaillée :

```
_copies:                 ; peephole-copies
; [DEBUG peephole-copies] mov R1, R0
; [DEBUG peephole-copies] iadd R1, 1
    iadd R0, 1
; [DEBUG peephole-copies] mov R0, R1
; [DEBUG peephole-copies] mov R2, 5
; [DEBUG peephole-copies] imul R0, R2
    imul R0, 5
  ret
```

Trois réécritures, sur du code en ligne droite (aucune étiquette, aucun saut ni appel entre les deux) :

- **Copier, travailler, recopier** (`mov R1, R0` / `iadd R1, 1` / `mov R0, R1`) : le travail se fait directement sur `R0` et les deux copies disparaissent, à condition que `R1` ne soit pas lu ensuite.
- **Une copie lue à la place de l'original :** après `mov Rt, Rs`, les lectures suivantes de `Rt` lisent `Rs`, et la copie disparaît si `Rt` est alors mort. Dans `_dead_regs`, `mov R2, R0` / `iadd R0, R2` est devenu `iadd R0, R0`. Dans `_movs`, le déplacement en miroir est devenu `mov R3, R3`, que `peephole-algebra` supprime quand les deux passes tournent.
- **Une constante lue à la place de son registre :** `mov R2, 5` / `imul R0, R2` est devenu `imul R0, 5`. Cela coûte un immédiat à `imul` et économise le `mov` entier, donc cela ne se fait que si le `mov` disparaît. Cela suppose au plus deux lectures, toutes sous des formes qui acceptent un immédiat, et le registre mort après la dernière. Les constantes flottantes sont aussi traitées, avec une vérification que le nombre a le même sens dans l'instruction flottante que dans le registre.

`peephole-copies` est la passe la plus fréquente dans chaque programme compilé mesuré dans ce chapitre : 40 occurrences dans Pong en C, 89 dans Pong en C++, 147 dans Pong en Lua.

## Les passes ensemble

`sh onepass.sh -O1` lance les dix-sept. Le fichier de travaux pratiques passe de 111 instructions et 65 immédiats à 75 et 41 (décomptes de `v32as -c -T`, comme au [chapitre 9](09-reading-the-output.fr.md#le-modèle-de-coût)), avec `total:43` : 42 changements au premier tour, et un au second, où `peephole-dead-stores` supprime un `mov` que `peephole-abs` avait laissé écrasé. Trois fonctions montrent les passes qui se passent le travail :

```
_movs:                   ; peephole-movs
  mov R1, 100
; [DEBUG peephole-movs] mov R1, 100
; [DEBUG peephole-copies] mov R2, R3
; [DEBUG peephole-movs] mov R3, R2
; [DEBUG peephole-copies] mov R0, R2
    mov R0, R3
  ret

_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
; [DEBUG peephole-forwarding] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] MOV R2, R1
; [DEBUG peephole-forwarding] mov R0, R2
    mov R0, R1
  ret

_loads:                  ; peephole-loads
  mov R1, [BP+2]
; [DEBUG peephole-loads] mov R2, [BP+2]
    MOV R2, R1
; [DEBUG peephole-copies] iadd R1, R2
    iadd R1, R1
  mov R0, R1
  ret
```

Dans `_forwarding`, le chargement est devenu une copie (`peephole-forwarding`), le `mov R0` a été redirigé au-delà, puis `peephole-dead-regs` a supprimé la copie que personne ne lisait : trois instructions et deux immédiats ramenés à deux et un. Dans `_loads`, `MOV R2, R1` survit, parce que la fonction suivante appelée par main, `_dead_stores`, stocke `R2`.

La même chaîne se produit dans du vrai code. Voici quelques lignes d'`itoa` dans Pong en C++, telles que le compilateur d'origine les a écrites et telles que `-O1` les a laissées :

```
  mov [BP-54], R0                       mov [BP-54], R0
  mov R0, [BP-54]                     ; [DEBUG peephole-compiler-myopia] mov R0, [BP-54]
  mov R1, [BP+4]                      ; [DEBUG peephole-loads] mov R1, [BP+4]
  imod R0, R1                         ; [DEBUG peephole-copies] MOV R1, R2
  mov [BP-55], R0                     ; [DEBUG peephole-copies] imod R0, R1
                                          imod R0, R2
                                        mov [BP-55], R0
```

Le C est `digit_value = sum_remainders % base`. `R0` contenait encore `sum_remainders` (`peephole-compiler-myopia`). `R2` contenait encore `base`, chargé quelques lignes plus haut pour `value % base`, donc le chargement est devenu `MOV R1, R2` (`peephole-loads`). Ensuite `peephole-copies` a fait lire `R2` à `imod` et a supprimé la copie. Cinq instructions et quatre immédiats sont devenus trois et deux.

## Ce qu'une passe à lucarne ne peut pas voir

Une étiquette est un mur. Le code peut arriver à une étiquette depuis n'importe quel saut qui la nomme, avec n'importe quelles valeurs dans les registres. Une passe à lucarne ne voit que les lignes devant elle, pas les autres endroits d'où vient le programme, donc elle ne fait passer aucun fait au-delà d'une étiquette. La dernière fonction du fichier de travaux pratiques est `_myopia` avec une étiquette entre le stockage et le chargement, et une boucle qui y revient :

```
_label_between:         ; la forme de _myopia, avec une étiquette au milieu
  mov [BP-2], R0
_label_between_again:   ; un saut venu de n'importe où peut arriver ici
  mov R0, [BP-2]        ; donc ce rechargement reste
  isub R0, 1
  mov [BP-2], R0
  jt R0, _label_between_again
  ret
```

`-O1` n'y touche pas. Ici, le rechargement est en fait redondant sur les deux chemins qui mènent à l'étiquette : la première arrivée vient de stocker `R0`, et le saut de la boucle vient aussi de stocker `R0`. Pour le voir, il faut regarder tous les chemins vers l'étiquette à la fois, ce qui demande le graphe de flot de contrôle de la fonction ([chapitre 11](11-whole-function-analysis.fr.md)). Mieux encore, le mot `[BP-2]` pourrait vivre dans un registre pendant toute la boucle, de sorte qu'il n'y ait plus rien à stocker ni à recharger. C'est ce que font les passes de promotion du [chapitre 12](12-registers-instead-of-memory.fr.md), pour les fonctions organisées comme un compilateur les organise.

`CALL` est l'autre mur. Une fonction appelée peut modifier n'importe quelle mémoire, donc les passes mémoire oublient ce qu'elles savaient. Les registres qu'un appel peut modifier dépendent de la convention d'appel ([chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur)). Les deux passes de vivacité, elles, regardent dans la fonction appelée.

## Sur de vrais programmes

`-t` pour les trois Pong du chapitre 8, chacun compilé sans l'optimiseur puis donné à `v32opt -O1` (Pong en C via v32cc `-O1`, Pong en C++ via le compilateur d'origine, Pong en Lua via v32lua avec `-L lua`) :

| passe | Pong en C | Pong en C++ | Pong en Lua |
|---|---|---|---|
| `peephole-pairs` | | | 422 |
| `peephole-movs` | 20 | 43 | 40 |
| `peephole-compiler-myopia` | 20 | 35 | 7 |
| `peephole-forwarding` | | 11 | 38 |
| `peephole-loads` | 6 | 14 | |
| `peephole-dead-stores` | 4 | 5 | 55 |
| `peephole-algebra` | 9 | | |
| `peephole-reduce` | | 2 | |
| `peephole-shifts` | | | 12 |
| `peephole-immediates` | | 20 | 1 |
| `peephole-immediate-prop` | | | 2 |
| `peephole-jumps` | 5 | 10 | 816 |
| `peephole-jmp-chain` | 3 | 3 | 4 |
| `peephole-zero-test` | 10 | 2 | 111 |
| `peephole-dead-regs` | 3 | 7 | 71 |
| `peephole-copies` | 40 | 89 | 147 |
| `peephole-lua-checks` | | | 67 |
| **total** | **120** | **241** | **1793** |
| instructions | 2667 → 2575 | 4148 → 3978 | 11121 → 10187 |
| immédiats | 1806 → 1735 | 2340 → 2229 | 5896 → 5585 |

Chaque compilateur laisse son propre genre de gaspillage. Le compilateur d'origine écrit les rechargements et les chargements répétés d'un compilateur qui voit une instruction à la fois. v32cc évite déjà la plupart de ceux-là (on lui a demandé des indications ici, sa sortie est donc celle que recommande le chapitre 8), et ce qui reste pour `-O1`, ce sont surtout des copies. v32lua écrit des paires de débordement (*spill*), des tests à zéro et des sauts autour de chaque fonction, et ce sont les passes Lua qui ont le plus à faire.

(`peephole-abs` n'a rien trouvé dans ces trois jeux.) Les décomptes ne sont pas des instructions supprimées. Une réécriture compte sans rien supprimer (`imul R0, 2` → `iadd R0, R0`), et une même ligne peut être comptée par plusieurs passes. Pong en C++ a perdu 170 instructions pour 241 occurrences. Pong en Lua en a perdu 934 pour 1793 : son décompte de 816 pour `peephole-jumps` dépasse de loin les sauts que montre `-d` (92 lignes), donc lisez le décompte de cette passe comme du travail effectué, pas comme des lignes économisées.

Ce que vaut `-O1` en temps, pour Pong en C++ via le compilateur d'origine (`levels.sh` du [chapitre 5](05-choosing-a-level.fr.md), entrée `A@10-12,Down@20-40`, trames 261 à 2000) :

| Pong en C++, `compile` d'origine | taille | cycles par trame, moyenne / max | signature |
|---|---|---|---|
| brut | 26400 octets | 3706 / 4303 | 1100798144 |
| `-O1` | 25268 octets | 3581 / 4165 | 1100798144 |
| `-O3` ([chapitre 8](08-your-language.fr.md#le-c-avec-v32c)) | 21264 octets | 2402 / 2979 | 1100798144 |

`-O1` économise 4 % de la taille et 3 % du temps, pour le même jeu trame pour trame. C'est typique : les passes à lucarne sont sûres et peu coûteuses, mais elles ne peuvent pas supprimer le coût principal du code compilé, à savoir que chaque variable vit en mémoire. Les chapitres 11 à 13 portent sur les passes qui le peuvent.

## Résumé

- `-O1`, ce sont dix-sept passes locales lancées en un tour, dans un ordre fixe, répété jusqu'à ce qu'un tour ne change plus rien.
- **Paires et déplacements** (`pairs`, `movs`) : des instructions qui défont ou répètent leur voisine, même avec du code sans rapport entre elles.
- **Transmission et rechargements** (`forwarding`, `compiler-myopia`, `loads`, `dead-stores`) : de la mémoire relue alors que la valeur est encore dans un registre, et des écritures que personne ne lit. Arrêtées par les étiquettes et les appels.
- **Algèbre et réduction de force** (`algebra`, `reduce`, `shifts`, `immediates`, `immediate-prop`, `abs`) : de l'arithmétique qui ne fait rien ou peut se faire avec moins de mots. Seulement des règles exactes pour les flottants.
- **Sauts** (`jumps`, `jmp-chain`, `zero-test`) : des branchements par-dessus des branchements, des sauts vers la ligne suivante, du code inaccessible, des chaînes, et des comparaisons à zéro que `jt`/`jf` font déjà.
- **Registres morts et copies** (`dead-regs`, `copies`) : des écritures que personne ne lit et des copies dont personne n'a besoin, prouvées en suivant chaque chemin et chaque appel.
- Les passes s'alimentent les unes les autres, et `-t` compte le travail, pas les instructions économisées.

| Vous voulez | Faites |
|---|---|
| une passe seule | `v32opt IN.asm -O0 -fpeephole-NAME -d -o OUT.asm` (ou `sh onepass.sh peephole-NAME IN.asm`) |
| `-O1` sans une passe | `v32opt IN.asm -O1 -fno-peephole-NAME` |
| les tours et leurs décomptes | `v32opt IN.asm -O1 -v -o /dev/null` |
| un seul tour | `-fmax-passes=1` |
| ce qu'a fait chaque passe, en totaux | `v32opt IN.asm -O1 -t -o /dev/null` |

Précédent : [Lire la sortie](09-reading-the-output.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Analyse de la fonction entière](11-whole-function-analysis.fr.md)

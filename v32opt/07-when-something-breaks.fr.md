[English](07-when-something-breaks.md) | [Español](07-when-something-breaks.es.md) | **Français**

# 7. Quand quelque chose casse

> **Parcours :** créateur de jeux. Il vous faut les outils du [chapitre 4](04-the-optimized-twin.fr.md), v32sim, et `compare.sh` du [chapitre 6](06-is-it-still-my-game.fr.md). Une étape montre quelques lignes d'assembleur ; le chapitre dit ce qu'il faut y chercher, et vous pouvez suivre le reste sans les lire.

Le [chapitre 6](06-is-it-still-my-game.fr.md#une-vraie-différence) s'est terminé sur un jumeau qui ne fait pas ce que fait la cartouche simple. Ce chapitre explique que faire ensuite. Il resserre la recherche trois fois, chaque fois avec un interrupteur dont v32opt dispose déjà : du symptôme au **niveau** qui le cause, du niveau à la **passe** (`-fno-NAME`), et de la passe à l'**unique changement** (`--trigger-max`, `-d`). Il pose ensuite la question qui décide de la suite : est-ce l'optimiseur, ou est-ce mon code ? Il se termine par la façon de garder une passe désactivée dans votre compilation, et par un rapport de bogue sur lequel le projet v32opt peut agir.

L'exemple est une vraie panne, construite exprès pour que chaque étape puisse être montrée. C'est aussi celle que vous avez le plus de chances de rencontrer en pratique.

## Sommaire

- [D'abord : gardez la compilation simple](#dabord--gardez-la-compilation-simple)
- [L'exemple : Bounce](#lexemple--bounce)
- [Un test qui répond oui ou non](#un-test-qui-répond-oui-ou-non)
- [Du symptôme au niveau](#du-symptôme-au-niveau)
- [Du niveau à la passe](#du-niveau-à-la-passe)
- [De la passe à l'unique changement](#de-la-passe-à-lunique-changement)
- [Mon code, ou l'optimiseur ?](#mon-code-ou-loptimiseur-)
- [Garder une passe désactivée dans votre compilation](#garder-une-passe-désactivée-dans-votre-compilation)
- [Écrire un rapport de bogue](#écrire-un-rapport-de-bogue)
- [Résumé](#résumé)

## D'abord : gardez la compilation simple

Avant de chercher quoi que ce soit, assurez-vous de pouvoir continuer à travailler : livrez ou jouez `bin/NAME.v32`, la cartouche simple, et compilez avec `NO_OPT=1 ./Make.sh` si vous ne voulez pas d'un jumeau cassé dans `bin/` pendant que vous cherchez. Rien de ce qui suit n'est urgent. La cartouche simple est le programme que vous avez écrit, et l'optimiseur n'est jamais qu'un supplément.

## L'exemple : Bounce

[`examples/ch07-breaks/bounce.c`](examples/ch07-breaks/bounce.c) déplace la lettre O à travers l'écran et la fait lentement descendre, d'un pas par trame. Le pas est un petit morceau d'assembleur écrit à la main à l'intérieur du programme C, le genre de chose qu'on copie d'un message de forum ou qu'on reçoit d'un ami qui l'a « rendu plus rapide » :

```c
// la colonne, ramenée dans les 640 pixels de l'écran
int wrap( int x )
{
    int limit = 640;
    int r = x;
    while( r >= limit )
        r -= limit;
    return r;
}

void main( void )
{
    while( 1 )
    {
        clear_screen( color_black );
        print_at( ball_x, ball_y, "O" );

        asm
        {
            "mov R2, {ball_y}"              // la ligne, gardée dans R2 pour plus tard
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R0"
            "call {&wrap}"                  // la nouvelle colonne revient dans R0
            "iadd SP, 1"
            "mov {ball_x}, R0"
            "iadd R2, 1"                    // la ligne, un pixel plus bas...
            "and R2, 255"                   // ...et retour en haut après 255
            "mov {ball_y}, R2"
        }

        end_frame();
    }
}
```

Vous n'avez pas besoin de suivre l'assembleur. Ses commentaires disent ce qui compte : il place la ligne dans un registre, R2, appelle la fonction C `wrap()`, et s'attend à ce que la ligne soit toujours dans R2 ensuite.

Il est compilé avec v32cc et `-O1`, ce qui (comme l'explique le [chapitre 8](08-your-language.fr.md)) en dit davantage à l'optimiseur sur le programme :

```sh
$ cd examples/ch07-breaks
$ v32cc -O1 bounce.c -o obj/bounce.asm --rom-xml obj/bounce.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
```

La comparaison du [chapitre 6](06-is-it-still-my-game.fr.md) ne trouve rien :

```sh
$ sh ../ch06-compare/compare.sh bin/bounce.v32 bin/bounceOpt.v32 400
a: bin/bounce.v32: 400 frames, 0 out of cycles
b: bin/bounceOpt.v32: 400 frames, 0 out of cycles
frame by frame: the same in all 400 frames
```

Les deux compilations dessinent une lettre à chaque trame. Les décomptes ne peuvent pas dire *où* elle est dessinée, comme le chapitre 6 l'avait [prévenu](06-is-it-still-my-game.fr.md#comparer-des-captures-décran). Des captures de la trame 300, si. Dans la cartouche simple, le O est à la colonne 221, ligne 49 : il est descendu de 49 pixels. Dans le jumeau, il est à la colonne 221, ligne **226**. Jouez au jumeau et le O saute à travers l'écran, sa ligne suivant sa colonne, au lieu de descendre doucement. Voilà le symptôme : un sprite au mauvais endroit.

(Pour lancer les scripts de ce chapitre, définissez `V32BIOS` vers un `StandardBios.v32` si votre v32sim en a besoin, comme pour `compare.sh`. Ce sont des scripts `sh` : sous Windows, lancez-les dans le shell MSYS2.)

## Un test qui répond oui ou non

Chaque étape ci-dessous reconstruit le jumeau avec d'autres options et pose une seule question : est-il toujours différent ? Le faire à la main est lent, donc le dossier du chapitre contient un script pour cela, [`try.sh`](examples/ch07-breaks/try.sh). Donnez-lui le nom du jeu et les options de v32opt à essayer. Il lance `./Make.sh` avec `V32OPT_FLAGS` réglé sur ces options, exécute les deux cartouches dans v32sim avec les mêmes entrées, la même graine et la même horloge, et compare les captures des trames 100, 200 et 300 :

```sh
$ sh try.sh bounce -O3
-O3: DIFFERENT (first at frame 100)
```

Le code de sortie vaut 0 pour identique et 1 pour différent, pour que les autres scripts puissent s'en servir. Pour votre propre jeu, choisissez les trames avec `AT=...` (par exemple, un moment dans chaque niveau) et les boutons avec `INPUT='...'` (le script `--input` de v32sim, comme au chapitre 6). Un test ne vaut que ce qu'il regarde : si le problème est un son, ou un score qui n'est faux qu'au bout d'une minute, comparez à une trame où il se voit.

## Du symptôme au niveau

Chaque niveau ajoute des passes à celui du dessous ([chapitre 5](05-choosing-a-level.fr.md#les-niveaux-en-un-tableau)). Le niveau le plus bas auquel le jumeau se trompe vous dit quel groupe de passes soupçonner :

```sh
$ for l in -O1 -O2 -O3 -Os; do sh try.sh bounce $l; done
-O1: same
-O2: DIFFERENT (first at frame 100)
-O3: DIFFERENT (first at frame 100)
-Os: DIFFERENT (first at frame 100)
```

`-O1` est correct et `-O2` ne l'est pas, donc la cause se trouve parmi les passes qu'ajoute `-O2` : l'analyse de fonctions entières (sous-expressions communes, fonctions mortes, repli des constantes), la suppression du pointeur de cadre, et le maintien des variables dans des registres au lieu de la mémoire. Ce n'est ni l'une des passes sur les boucles ni l'intégration en ligne (celles-ci commencent à `-O3`). À partir d'ici, cherchez en `-O2`, le plus petit niveau qui montre le problème : moins de passes s'exécutent, donc il y a moins à chercher.

C'est déjà une issue : `V32OPT_FLAGS=-O1 ./Make.sh` vous donne un jumeau qui fonctionne. Ici il ne gagne rien (864 octets, la taille du programme simple : les passes de `-O1` n'ont rien trouvé à améliorer dans un jeu aussi petit), et dans un jeu plus gros `-O1` laisse filer l'essentiel du gain ([chapitre 5](05-choosing-a-level.fr.md)). Les deux étapes suivantes déterminent combien vous pouvez en garder.

## Du niveau à la passe

`-fno-NAME` désactive une passe et laisse le reste du niveau actif. Désactivez-les une par une : celle dont le `-fno-` rend le jumeau à nouveau identique est la passe coupable. [`findpass.sh`](examples/ch07-breaks/findpass.sh) le fait. Il demande à v32opt les passes du niveau (`-v` les liste), puis lance `try.sh` une fois par passe :

```sh
$ sh findpass.sh bounce -O2
-O2 -fno-peephole-algebra: DIFFERENT (first at frame 100)
-O2 -fno-peephole-compiler-myopia: DIFFERENT (first at frame 100)
...
-O2 -fno-promote-leaf: DIFFERENT (first at frame 100)
-O2 -fno-promote-loops: DIFFERENT (first at frame 100)
-O2 -fno-promote-regs: DIFFERENT (first at frame 100)
-O2 -fno-peephole-abs: DIFFERENT (first at frame 100)
no single pass; the families of passes that can stand in for each other:
-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops: same
-O2 -fno-peephole-dead-regs -fno-peephole-copies: DIFFERENT (first at frame 100)
```

(Les 24 passes de `-O2` ont pris moins de deux secondes pour ce petit jeu. Un gros jeu demande une compilation par passe.)

Aucune passe isolée n'est coupable, et c'est une leçon en soi. Certaines passes font des travaux qui se recoupent. `promote-regs`, `promote-leaf` et `promote-loops` déplacent toutes une variable de la mémoire vers un registre, chacune pour un type différent de fonction ou de boucle. Quand l'une est désactivée, une autre fait le même déplacement. Ce n'est qu'avec les trois désactivées que le jumeau redevient correct. Donc, quand aucune passe isolée n'apparaît, le script essaie les familles qui se recoupent, les mêmes groupes que suggère le guide de v32opt lui-même. Ici, c'est la famille **promote** : les passes qui gardent les variables dans des registres.

## De la passe à l'unique changement

Connaître la famille suffit pour contourner le problème. Pour comprendre *pourquoi*, il vous faut l'unique changement qui casse le jeu. `--trigger-max=N` ne laisse v32opt faire que ses N premiers changements, comptés dans l'ordre où il les fait (passe après passe, tour après tour), et laisse tout le reste intact. Avec N = 0, le jumeau est le programme simple, traduit sans changement ; avec N aussi grand que le nombre de changements, c'est le jumeau complet. Quelque part entre les deux se trouve le premier N qui est faux. [`findstep.sh`](examples/ch07-breaks/findstep.sh) le trouve en coupant l'intervalle en deux à chaque fois, puis montre ce changement-là. Il lance v32opt deux fois avec `-d`, qui écrit un commentaire `[DEBUG pass]` à chaque changement, une fois avec N−1 changements et une fois avec N, et affiche la différence :

```sh
$ sh findstep.sh bounce -O2
-O2 makes 12 change(s)
-O2 --trigger-max=6: DIFFERENT (first at frame 100)
-O2 --trigger-max=3: DIFFERENT (first at frame 100)
-O2 --trigger-max=1: DIFFERENT (first at frame 100)
change 1 of 12 is the first that makes a difference:
in __function_wrap:
138a139
> ; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R2 (always written before read: no load)
142c143,144
<   mov [BP-2], R0
---
> ; [DEBUG promote-regs] mov [BP-2], R0
>     mov R2, R0
144c146,147
<   mov R0, [BP-2]
---
> ; [DEBUG promote-regs] mov R0, [BP-2]
>     mov R0, R2
...
(the twin in bin/ was built with --trigger-max: run ./Make.sh again)
```

(Trois autres paires de lignes du même genre sont omises ici.) La recherche a pris trois compilations pour douze changements. Sur un gros jeu avec des milliers de changements, il en faut une douzaine environ, puisque chaque compilation divise l'intervalle par deux.

Voici ce qu'il faut lire dans la sortie, sans connaître l'assembleur :

- **Où :** dans `__function_wrap`, la fonction C `wrap()`. (v32cc nomme une fonction `f` `__function_f` dans l'assembleur.)
- **Quelle passe :** `promote-regs`, la première de la famille. Le changement 1 est le premier que v32opt fait dans tout le programme.
- **Quoi :** son propre commentaire le dit : `[BP-2] lives in R2`. Une variable locale de `wrap()`, le `r` qui décompte, que le programme simple garde en mémoire (`[BP-2]`), vit désormais dans le registre **R2**. Les lignes avec `<` sont les lectures et écritures en mémoire qu'il a remplacées ; les lignes avec `>` sont les déplacements entre registres qui les ont remplacées.

R2 est le registre dans lequel le bloc d'assembleur garde la ligne. Avant le changement, `wrap()` ne touchait jamais à R2, donc la ligne survivait à l'appel. Après, `wrap()` utilise R2 pour sa propre variable, et au retour de l'appel R2 contient la nouvelle colonne, pas la ligne. C'est exactement le symptôme : une ligne qui suit la colonne.

> [!TIP]
> v32opt peut lui-même désigner ce genre de panne. La ligne `;@fn` que v32cc écrit pour `wrap()` liste les registres qu'un appel à cette fonction modifie (`clobbers=R0-R1`), et après optimisation, v32opt vérifie chaque appelant par rapport à ce que chaque fonction écrit désormais. Avec `-v`, il dit ce qu'il a trouvé :
>
> ```text
> clobbers: R2 is live across a call of __function_wrap (input line 181), which may now change it
> ```
>
> Il réoptimise alors sans se fier à la liste de `wrap()` ([chapitre 12](12-registers-instead-of-memory.fr.md)). Cela garde correcte l'utilisation que v32opt fait *lui-même* des registres, mais pas le bloc d'assembleur, qui compte sur R2 contre la convention quoi que dise la liste : le jumeau reste faux. Lisez cette ligne comme une indication de l'endroit où regarder.

> [!NOTE]
> Un « changement » au sens de `--trigger-max` n'est pas toujours une ligne. Ici, c'est une variable déplacée dans un registre, ce qui réécrit chaque ligne qui l'utilise. Chaque passe a sa propre unité (une instruction supprimée, une variable promue, une boucle réécrite ; le fichier `ISSUES` de v32opt les liste). Cela n'a pas d'importance pour la recherche : le premier N qui est faux désigne toujours une décision d'une passe.

## Mon code, ou l'optimiseur ?

Un optimiseur a le droit de changer n'importe quoi dans le programme *sauf ce que fait le programme*, et « ce que fait le programme » obéit à des règles. Ici, les règles sont une **convention d'appel** : l'accord sur les registres qu'une fonction peut modifier. La convention de v32cc est qu'un appel peut modifier n'importe quel registre (seul ce qui est renvoyé dans R0 est garanti). Le code compilé avec `-O1` le dit sur la première ligne de son assembleur (`;@hints 1 abi=caller-save`), et v32opt le croit : une fonction peut utiliser R2 sans le sauvegarder, car aucun appelant n'a le droit de compter sur R2.

Le bloc d'assembleur y compte pourtant. Il ne fonctionnait dans la compilation simple que parce que le code que v32cc a écrit pour `wrap()` se trouve ne pas utiliser R2. Rien ne le garantissait, et l'optimiseur a raison. La liste des limites connues de v32opt dit la même chose à sa façon : un appelant qui garde une valeur dans un registre à travers un appel, contre la convention, n'est pas protégé.

La correction appartient donc à l'assembleur : sauvegarder le registre autour de l'appel, ce que la convention demande à l'appelant :

```c
            "mov R2, {ball_y}"              // la ligne, gardée dans R2 pour plus tard
            "mov R0, {ball_x}"
            "iadd R0, 5"
            "push R2"                       // sauvegarder la ligne : wrap() peut utiliser R2
            "push R0"
            "call {&wrap}"                  // la nouvelle colonne revient dans R0
            "iadd SP, 1"
            "pop R2"                        // la ligne, de retour
```

Avec ces deux lignes, le jumeau a concordé avec la cartouche simple à chaque niveau (`try.sh` a répondu `same` pour `-O1`, `-O2`, `-O3` et `-Os`). Voici ce que coûte chaque issue, en octets du `.vbin` (le programme ; le [chapitre 4](04-the-optimized-twin.fr.md#pong-de-trois-façons) explique pourquoi c'est le nombre à comparer) :

| Compilation | Simple | Jumeau | Jumeau correct ? |
|---|---|---|---|
| tel qu'écrit, `-O3` | 864 | 604 | non |
| tel qu'écrit, `-O1` | 864 | 864 | oui (la correction par le niveau) |
| tel qu'écrit, `-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` | 864 | 696 | oui |
| tel qu'écrit, compilé sans `-O1` (pas d'en-tête `;@hints`), `-O3` | 864 | 640 | oui |
| assembleur corrigé (`push R2` / `pop R2`), `-O3` | 872 | 620 | oui |

Corriger le code coûte deux instructions à la cartouche simple et garde presque tout ce que donne l'optimiseur. Désactiver la famille promote rend un tiers du gain, pour tout le jeu, à cause d'un seul bloc. Compiler sans `-O1` fonctionne aussi ici, mais pour une raison qui mérite d'être connue : sans l'en-tête, v32opt suppose la convention du compilateur d'origine, dans laquelle une fonction sauvegarde chaque registre qu'elle modifie, et il sauvegarde donc tout registre qu'il commence à utiliser. Cela protège le bloc de l'*optimiseur*. Cela ne rend pas le bloc correct : il dépend toujours du fait que le code de v32cc pour `wrap()` laisse R2 tranquille.

La plupart des pannes que vous rencontrerez sont de ce genre : le programme comptait sur quelque chose que personne n'avait promis, et la compilation simple fonctionnait par chance. Avant de signaler un bogue, vérifiez si votre programme fait l'une de ces choses :

- **De l'assembleur écrit à la main** (un bloc `asm`, un fichier `.asm` lié) qui garde une valeur dans un registre à travers un appel, écrit un registre que la convention dit qu'une fonction doit préserver, ou saute au milieu d'une fonction C. La recherche aboutit dans ce code ou juste à côté, comme ici.
- **Lit une variable avant de l'écrire.** Une variable locale jamais initialisée contient ce que la mémoire contenait auparavant. L'optimiseur peut garder cette variable dans un registre à la place, qui contient autre chose, si bien que la « valeur » change.
- **Dépend du temps que prend quelque chose.** Une boucle d'attente (`for( i = 0; i < 100000; i++ );` pour patienter), ou un jeu qui lit le compteur de cycles pour décider de quelque chose. Le jumeau est plus rapide : c'est sa raison d'être. Attendez des trames (`end_frame()`) à la place.
- **Lit la mémoire hors d'un tableau**, ou par un pointeur vers une variable qui n'existe plus. Ce qui s'y trouve dépend de la disposition du programme et de ses cadres de pile, et l'optimiseur change les deux.
- **Est une cartouche désassemblée.** L'optimiseur ne peut pas travailler dessus (le chapitre 8 explique pourquoi).

Si votre code ne fait rien de tout cela, et que la recherche aboutit dans du code que le compilateur a écrit, vous avez peut-être trouvé un vrai bogue dans v32opt. Gardez la famille désactivée ([section suivante](#garder-une-passe-désactivée-dans-votre-compilation)), et [signalez-le](#écrire-un-rapport-de-bogue).

## Garder une passe désactivée dans votre compilation

Les scripts générés lisent `V32OPT_FLAGS` à chaque exécution, et la valeur *remplace* le `-O3` par défaut, donc donnez aussi le niveau ([chapitre 4](04-the-optimized-twin.fr.md#les-trois-interrupteurs)) :

```sh
$ V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" ./Make.sh
```

Cela vaut pour une seule commande, et les scripts sont réécrits à chaque compilation, donc ne les modifiez pas. Deux façons de rendre le réglage durable :

- **Un script de deux lignes à vous**, à côté de `Make.sh`, que vous lancez à sa place. Appelez-le `build.sh`, par exemple :

  ```sh
  #!/bin/sh
  # promote-* désactivées jusqu'à ce que le bloc asm de main() soit corrigé (voir le chapitre 7)
  V32OPT_FLAGS="-O3 -fno-promote-regs -fno-promote-leaf -fno-promote-loops" exec ./Make.sh "$@"
  ```

  Sous Windows, un `build.bat` avec `set V32OPT_FLAGS=...` puis `call Make.bat` fait la même chose.
- **Dans un Makefile**, définissez-la sur la ligne de commande (`make V32OPT_FLAGS="-O3 -fno-..."`, après un `make clean` : make ne remarque pas que seules les options ont changé) ou, dans votre propre Makefile, comme valeur par défaut : `V32OPT_FLAGS ?= -O3 -fno-promote-regs ...` ([chapitre 4](04-the-optimized-twin.fr.md#dans-un-makefile)).

Notez *pourquoi* la passe est désactivée, comme le fait le commentaire ci-dessus. Un réglage sans raison a tendance à rester pour toujours, longtemps après que le code qui en avait besoin a été corrigé. Quand la cause est dans votre code, corrigez le code et retirez le réglage.

Quand la passe coupable est `inline` et qu'une seule fonction est concernée, il existe un interrupteur plus ciblé : `-finline-exclude=NAMES` empêche l'intégration en ligne des fonctions listées (leurs étiquettes d'assembleur, séparées par des virgules), et laisse l'intégration active pour le reste.

Rappelez-vous aussi que `findpass.sh` et `findstep.sh` laissent dans `bin/` le dernier jumeau qu'ils ont essayé. Relancez `./Make.sh` (ou votre `build.sh`) quand vous avez terminé.

## Écrire un rapport de bogue

Si la recherche aboutit dans du code que le compilateur a écrit, et que votre programme ne fait aucune des choses de la liste ci-dessus, signalez-le dans le [dépôt de v32opt](https://github.com/wedge1020/v32opt). Consultez d'abord son fichier `ISSUES` : une limite connue y est listée, avec ce qu'il faut faire. Un rapport sur lequel le projet peut agir contient :

1. **Les versions** : `v32opt --version`, et celle du compilateur (`v32cc --version`, ou quel `compile`).
2. **L'entrée** : l'assembleur simple, `obj/NAME.asm`, qui est ce que v32opt a lu. Joignez le fichier. La source C est utile aussi, mais v32opt ne la voit jamais.
3. **La commande** : les options exactes (`-O2`, `-O3 -fno-...`). Avec les scripts, c'est `V32OPT_FLAGS` ; `-O3` si vous ne l'avez pas définie.
4. **Ce qui ne va pas**, et comment le voir : « à la trame 300, le O est à la ligne 226 au lieu de 49 », avec la commande v32sim (entrées, graine, horloge) qui le montre. Une capture d'écran de chaque compilation aide.
5. **Ce que vous avez trouvé** : le niveau le plus bas, la passe ou la famille dont le `-fno-` corrige le problème, et le nombre `--trigger-max` avec les lignes qu'a affichées `findstep.sh`.

Plus c'est petit, mieux c'est. Si vous pouvez réduire le programme, en ne gardant que ce qui est nécessaire pour que le jumeau se trompe, les mainteneurs peuvent le lire en entier. `findstep.sh` vous dit déjà quelle fonction garder.

## Résumé

- Continuez à livrer la cartouche simple jusqu'à en savoir plus ; `NO_OPT=1` tient un jumeau cassé hors de `bin/`.
- Un test qui répond par oui ou non facilite chaque étape : `try.sh NAME 'OPTIONS'` reconstruit le jumeau et compare des captures d'écran. Comparez là où le problème se voit (`AT`, `INPUT`).
- **Niveau :** le niveau le plus bas qui se trompe désigne un groupe de passes, et le niveau du dessous est déjà un jumeau qui fonctionne.
- **Passe :** `-fno-NAME` une par une (`findpass.sh`). Les passes qui se recoupent (la famille promote, la paire de déroulage) devront peut-être être désactivées ensemble.
- **Changement :** `--trigger-max=N` avec `-d` (`findstep.sh`) trouve le premier changement qui casse le jeu, et son commentaire `[DEBUG pass]` dit ce qui a été changé, et où.
- **Décidez** à qui la faute. De l'assembleur écrit à la main qui enfreint la convention d'appel, des variables lues avant d'être écrites, des boucles d'attente et des lectures hors limites font fonctionner une compilation simple par chance : corrigez le code. Un problème dans du code écrit par le compilateur est un bogue : signalez-le.
- Gardez une passe désactivée avec un réglage `V32OPT_FLAGS` dans un script ou un Makefile à vous, avec un commentaire qui dit pourquoi.

| Vous voulez | Faites |
|---|---|
| un jumeau qui fonctionne, tout de suite | `V32OPT_FLAGS=-O1 ./Make.sh` (le niveau le plus élevé qui fonctionne) |
| le niveau | `for l in -O1 -O2 -O3 -Os; do sh try.sh NAME $l; done` |
| la passe | `sh findpass.sh NAME LEVEL` |
| l'unique changement | `sh findstep.sh NAME LEVEL`, ou à la main : `v32opt obj/NAME.asm LEVEL --trigger-max=N -d` |
| une passe désactivée pour de bon | `V32OPT_FLAGS="-O3 -fno-NAME" exec ./Make.sh` dans un `build.sh` à vous |
| une fonction non intégrée en ligne | `-finline-exclude=__function_NAME` |
| le signaler | `obj/NAME.asm`, les options, les versions, le symptôme, la sortie de `findstep.sh` |

Précédent : [Est-ce encore mon jeu ?](06-is-it-still-my-game.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Votre langage et v32opt](08-your-language.fr.md)

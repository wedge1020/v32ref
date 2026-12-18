[English](18-tuning-profiles-and-benchmarks.md) | [Español](18-tuning-profiles-and-benchmarks.es.md) | **Français**

# 18. Réglages, profils et bancs d'essai

> **Parcours :** lecteurs expérimentés. Lisez d'abord le [chapitre 13](13-inlining-and-loops.fr.md), et le [chapitre 16](16-what-compilers-tell-the-optimizer.fr.md) pour les indications. Il vous faut v32cc, v32opt, v32as, `packrom`, v32sim et Python 3.

`-O3` est un ensemble de choix fixes : jusqu'où dérouler, quelle longueur peut avoir un corps, quelles boucles valent les mots. Ils sont raisonnables pour un programme dont v32opt ne sait rien. Ce chapitre explique comment faire mieux pour un programme que vous pouvez mesurer : déplacer les limites, dire à v32opt où passe le temps, et laisser un script chercher pour vous.

## Sommaire

- [Le travail](#le-travail)
- [Où en sont les niveaux](#où-en-sont-les-niveaux)
- [Les limites des boucles](#les-limites-des-boucles)
- [Une passe à la fois](#une-passe-à-la-fois)
- [Un profil](#un-profil)
- [bench.py](#benchpy)
- [Comparer compilateurs et langages](#comparer-compilateurs-et-langages)
- [Une méthode](#une-méthode)

## Le travail

[`job.c`](examples/ch18-tuning/job.c) a la forme de nombreux programmes de jeu : une boucle fait presque tout le travail, et le reste ne tourne qu'une fois ou presque jamais.

```c
// exécutée 200 fois : c'est là que vont les cycles
int mix( int start, int count )
{
    int i;
    int sum = 0;
    for( i = 0; i < count; i++ )
        sum += samples[ start + i ] * 3;
    return clip( sum % 4096 );
}
```

Autour, il y a `setup()`, qui remplit deux tableaux une fois, et `verify()`, qui en vérifie un une fois. Le programme se termine en stockant sa réponse là où [`lab.sh`](examples/ch14-partner/lab.sh) la cherche, donc chaque version est vérifiée en plus d'être mesurée.

Il est compilé avec `-O1`, pour que v32cc écrive les [indications](08-your-language.fr.md#le-c-avec-v32cc-et-son--o1) :

```sh
v32cc -O1 job.c -o var/raw.asm --no-build-scripts
{ echo '; expect: 175163'; cat var/raw.asm; } > var/job.asm
```

[`check.sh`](examples/ch18-tuning/check.sh) fait cela, produit le profil utilisé plus bas, et compare chaque chiffre de travaux pratiques du chapitre avec [`expected.txt`](examples/ch18-tuning/expected.txt). Les commandes qui suivent sont lancées dans `var/` :

```sh
$ sh ../../ch14-partner/lab.sh job.asm -O3
job, -O3: results ok, 243556 cycles, 474 words
```

## Où en sont les niveaux

| Version | cycles | par rapport au code tel qu'écrit | mots |
|---|---:|---:|---:|
| tel qu'écrit | 514287 | | 291 |
| `-O1` | 514022 | −0,1 % | 285 |
| `-O2` | 355053 | −31 % | 221 |
| `-O3` | 243556 | −53 % | 474 |
| `-Os` | 355053 | −31 % | 221 |

`-O1` ne fait presque rien ici : le coût est dans les variables locales gardées en mémoire, et leur passage dans des registres commence à `-O2`. `-O3` gagne encore un tiers pour plus de deux fois plus de mots. `-Os`, qui laisse de côté les passes qui font grossir le code, finit au même endroit que `-O2`.

Les indications comptent plus que n'importe quel réglage de ce chapitre. Compilé sans `-O1`, le même programme n'a pas d'en-tête `;@hints`, v32opt doit supposer qu'un appel peut modifier n'importe quel registre, et `-O3` n'atteint que 484361 cycles. Dire quelle convention suit le code ramène le résultat :

| Compilé sans `-O1`, puis | cycles | mots |
|---|---:|---:|
| `v32opt -O3` | 484361 | 392 |
| `v32opt -O3 --abi=caller-save` | 243697 | 428 |

> [!IMPORTANT]
> `--abi=caller-save` est une promesse sur tout le code du fichier. C'est vrai pour ce qu'écrit v32cc ; de l'assembleur écrit à la main ou un bloc `asm` qui compte sur un registre pour survivre à un appel la rend fausse ([chapitre 7](07-when-something-breaks.fr.md)). Avec v32cc, préférez `-O1` : il écrit la convention noir sur blanc, et bien plus encore.

## Les limites des boucles

L'essentiel de ce qu'ajoute `-O3` sur ce programme est le déroulage partiel : copier le corps d'une boucle pour que le test et le saut s'exécutent moins souvent. Ses limites sont des réglages, `-f<name>=N` ([aide-mémoire](21-quick-reference.fr.md#options)).

| `-O3` avec | copies par tour | cycles | mots |
|---|---|---:|---:|
| `-fno-loop-unroll-partial` | 1 | 301509 | 234 |
| `-floop-unroll-partial-factor=2` | 2 | 262866 | 376 |
| rien de plus | 4 | 243556 | 474 |
| `-floop-unroll-partial-factor=8` | 8 | 234904 | 670 |

Chaque doublement économise à peu près moitié moins que le précédent : 38643 cycles de 1 copie à 2 (pour 142 mots), 19310 de 2 à 4 (98 mots), 8652 de 4 à 8 (196 mots).

Les limites du déroulage complet font bouger l'autre genre de boucle. `setup()` et `verify()` ont des boucles de 64 tours, au-dessus de la valeur par défaut de 16 :

```text
job, -O3 -floop-unroll-max-trips=64 -floop-unroll-max-size=512: results ok, 243308 cycles, 789 words
```

315 mots pour 248 cycles, dans du code qui ne tourne qu'une fois. Une limite globale ne peut pas distinguer les deux genres de boucles. `#pragma unroll` le peut, boucle par boucle, si vous pouvez modifier le source ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#demandes--les-boucles)), et un profil le peut sans cela.

## Une passe à la fois

Désactiver une passe montre ce qu'elle vaut *ici*, avec toutes les autres en place :

| `-O3` et | cycles | différence | mots |
|---|---:|---:|---:|
| (rien) | 243556 | | 474 |
| `-fno-loop-invert` | 250594 | +7038 | 446 |
| `-fno-loop-hoist` | 249840 | +6284 | 476 |
| `-fno-loop-strength` | 243872 | +316 | 478 |
| `-fno-loop-index` | 243622 | +66 | 487 |
| `-fno-inline` | 243556 | 0 | 474 |

Les différences ne s'additionnent pas pour donner le gain total, parce que les passes se préparent le code les unes aux autres. `inline` n'a rien trouvé à faire dans ce programme. Dans un autre, c'est la passe la plus précieuse qui soit ([chapitre 13](13-inlining-and-loops.fr.md#sur-de-vrais-programmes)).

## Un profil

Un profil est le décompte du nombre de fois où chaque ligne de l'assembleur s'est exécutée. `v32prof.py`, un script fourni avec v32opt, en produit un : il assemble le programme avec une sortie de débogage, le lance sans affichage dans v32sim jusqu'à ce qu'il s'arrête ou pendant `--frames` trames (60 par défaut), et écrit les décomptes.

```sh
$ v32prof.py job.asm -o job.prof
v32prof: 514287 instructions executed, 165 lines covered -> job.prof
$ sh ../../ch14-partner/lab.sh job.asm -O3 --profile job.prof
job, -O3 --profile job.prof: results ok, 235048 cycles, 522 words
```

> [!IMPORTANT]
> Donnez à v32opt le même fichier non optimisé que celui qui a été profilé. Le profil est indexé par numéro de ligne : après une modification du source ou du compilateur, refaites-le.

Avec un profil, les passes de boucles jugent chaque boucle d'après sa part de toutes les instructions exécutées. Une boucle **chaude** (2 % ou plus) est déroulée plus fort : les limites doublent et le facteur partiel passe à 8. Une boucle **froide** (moins de 0,1 %) n'est ni inversée ni déroulée. Les autres sont traitées comme d'habitude. Ici, `mix()` exécute 97 % de toutes les instructions, `setup()` 1 % et `verify()` 0,25 %. La boucle de `mix()` est donc déroulée huit fois, ce qui obtient presque tout ce qu'apportait le facteur 8 (235048 contre 234904) avec 148 mots de moins, puisque les autres boucles gardent leurs quatre copies.

Les deux seuils sont des pourcentages, `-fprofile-hot=N` et `-fprofile-cold=N`. La valeur par défaut pour le froid est prudente. Portée à 5, elle couvre `setup()` et `verify()` :

| `-O3` avec | cycles | mots |
|---|---:|---:|
| (pas de profil) | 243556 | 474 |
| `--profile job.prof` | 235048 | 522 |
| `--profile job.prof -fprofile-cold=5` | 236803 | 327 |

La dernière version est plus rapide que `-O3` seul *et* plus petite de 147 mots. Elle cède 1755 cycles par rapport au profil avec les seuils par défaut, 0,7 %, pour économiser 195 mots.

`-Os --profile job.prof` donne les mêmes 355053 cycles et 221 mots que `-Os` : un profil oriente les passes de boucles, et celles qu'il oriente ne tournent pas à `-Os`.

> [!TIP]
> Un profil décrit une exécution, et `v32prof.py` lance le programme sans entrée. Un programme qui attend un bouton ne profile que son attente : pour la version de profilage, faites-lui faire son travail tout seul (un mode démo). Une boucle dont les lignes ne se sont pas exécutées du tout n'est pas considérée comme froide pour autant : elle est traitée comme s'il n'y avait pas de profil.

## bench.py

`testing/bench/bench.py`, dans le projet v32opt, automatise les tableaux ci-dessus pour un répertoire entier, la *suite* : il construit chaque programme qu'elle contient avec chaque chaîne d'outils qui s'applique, à chaque niveau, lance chaque version dans v32sim, et vérifie que chacune calcule toujours la réponse de `expect.txt`. Un programme destiné à bench.py laisse sa réponse dans une variable globale nommée `result` et s'arrête ; [`suite/`](examples/ch18-tuning/suite/) contient `job.c` sous cette forme.

```sh
python3 testing/bench/bench.py path/to/suite --profile --tune
```

Les variables d'environnement `V32CC`, `V32OPT`, `V32AS`, `V32SIM` (et ainsi de suite) désignent les outils s'ils ne sont pas trouvés tout seuls. `--profile` ajoute une ligne `+prof` à côté de chaque niveau. `--tune` part de `-O3`, essaie de désactiver chaque passe et de déplacer chaque limite de boucle, garde le changement unique qui aide le plus, et recommence jusqu'à ce que plus rien n'aide. Pour la version v32cc de `job.c` :

```text
== job / v32cc
scenario  words  cycles  size vs -O0  cycles vs -O0  note
--------  -----  ------  -----------  -------------  ----
-O0         288  514282        +0.0%          +0.0%      
-O1         282  514017        -2.1%          -0.1%      
-O2         218  355048       -24.3%         -31.0%      
-O3         425  243692       +47.6%         -52.6%      
-Os         218  355048       -24.3%         -31.0%      
-O1+prof    282  514017        -2.1%          -0.1%      
-O2+prof    218  355048       -24.3%         -31.0%      
-O3+prof    473  235184       +64.2%         -54.3%      
-Os+prof    218  355048       -24.3%         -31.0%      
tuned       585  235064      +103.1%         -54.3%      
```

et ce que représente `tuned` :

```text
job / v32cc: -O3 -floop-unroll-partial-factor=8
    -O3: 243692 cycles, 425 words  ->  tuned: 235064 cycles (-1.7%), 585 words (+37.6%)
      + -floop-unroll-partial-factor=8           235064 cycles, 585 words
```

Ici, `-O0` signifie pas de v32opt du tout. Les chiffres diffèrent un peu de ceux des travaux pratiques parce que bench.py compile à sa façon (`v32cc --standard`, puis `v32opt --abi=caller-save`, puisque cette sortie n'a pas d'indications) et ajoute quelques instructions à lui pour lire l'horloge.

Par défaut, `--tune` ne cherche qu'à réduire les cycles. `--tune-metric product` pondère les cycles multipliés par les mots, `--tune-metric size` cherche le plus petit, et `--tune-growth 25` refuse une version plus de 25 % plus grosse que `-O0`. La ligne d'options qu'il affiche est ce qui va dans votre compilation : pour un jeu v32cc, dans [`V32OPT_FLAGS`](04-the-optimized-twin.fr.md).

> [!NOTE]
> La recherche est gloutonne : un changement à la fois. Deux réglages qui n'aident qu'ensemble ne sont pas trouvés. Et elle règle pour *cette* exécution de *ce* programme : mesurez à nouveau quand le programme change beaucoup.

## Comparer compilateurs et langages

La suite fournie avec bench.py, `testing/bench/primes/`, est un seul programme (compter les nombres premiers jusqu'à 512 de huit façons) écrit deux fois en assembleur, en C, en C++ et en Lua. Voici chaque version à son réglage le plus rapide, tiré de l'exécution avec `--profile --tune` :

```text
== all builds, each at its fastest scenario (against the baseline)
build               scenario  words   cycles  speed vs base  size vs base
------------------  --------  -----  -------  -------------  ------------
primes / v32cc      -O3+prof   1026   987179          1.74x       +172.9%
primes / stock      -O3+prof   1098   987265          1.74x       +192.0%
primes / v32c++     -O3+prof   1165   987298          1.74x       +209.8%
primes / asm             -O3    428  1505425          1.14x        +13.8%
primes_tuned / asm     tuned    428  1505425          1.14x        +13.8%
primes / v32lua        tuned  13264  2600873          0.66x      +3427.7%
```

et chacune sans v32opt :

```text
== all builds unoptimized (-O0)
build               words   cycles  speed vs base  size vs base
------------------  -----  -------  -------------  ------------
primes_tuned / asm    392  1508573          1.14x         +4.3%
primes / asm          376  1716670          1.00x         +0.0%
primes / v32cc        826  2961477          0.58x       +119.7%
primes / stock        821  2961486          0.58x       +118.4%
primes / v32c++       907  2961529          0.58x       +141.2%
primes / v32lua     14123  4962318          0.35x      +3656.1%
```

La référence est l'assembleur simple. Lisez un tel tableau de façon étroite :

- Le C compilé part d'environ 1,7 fois les cycles du programme simple écrit à la main et finit bien en dessous. v32opt transforme la sortie simple d'un compilateur en boucles déroulées ; il laisse une bonne partie du programme écrit à la main tel qu'il l'a trouvé ([chapitre 17](17-writing-assembly-for-the-optimizer.fr.md)). Cela ne dit rien de ce que *pourrait* être l'assembleur si son auteur le déroulait aussi.
- Les trois versions C et C++ finissent à moins de 120 cycles les unes des autres : pour ce programme, c'est le même programme une fois que v32opt a fini.
- La taille de la version Lua est surtout sa bibliothèque d'exécution, qui se paie une fois, pas par ligne de votre programme.
- C'est un seul programme de boucles arithmétiques serrées, sans dessin. Un jeu qui passe sa trame en appels à la console se comporte autrement ([chapitre 5](05-choosing-a-level.fr.md#quatre-jeux-cinq-compilations-chacun)).

## Une méthode

1. **Mesurez d'abord**, avec une vérification que la réponse est juste : `lab.sh` pour un programme qui s'arrête, [`levels.sh`](05-choosing-a-level.fr.md#un-script-qui-mesure-chaque-niveau) pour un jeu.
2. **Donnez à v32opt ce que sait le compilateur** : avec v32cc, `-O1`.
3. **Essayez les niveaux.** Si `-O2` ou `-Os` est presque aussi rapide que `-O3`, les mots supplémentaires rapportent peu.
4. **Profilez**, et regardez la part de la boucle chaude. Essayez `--profile` avec les seuils par défaut, puis avec un `-fprofile-cold` plus élevé si la taille compte.
5. **Cherchez**, avec `bench.py --tune`, si le programme peut être lancé comme une suite.
6. **Ne gardez que ce qui paie**, écrivez les options dans la compilation, et lancez les vérifications du [chapitre 6](06-is-it-still-my-game.fr.md) sur le résultat.

Et sachez quand vous arrêter. Sur ce programme, `-O3` avec les indications valait 270 000 cycles, presque tous perdus sans elles, et tout le reste de ce chapitre moins de 9 000. Une meilleure boucle dans le source vaut souvent plus que n'importe quelle option.

---

Précédent : [Écrire de l'assembleur pour l'optimiseur](17-writing-assembly-for-the-optimizer.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Déboguer du code optimisé](19-debugging-optimized-code.fr.md)

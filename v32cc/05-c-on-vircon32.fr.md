[English](05-c-on-vircon32.md) | [Español](05-c-on-vircon32.es.md) | **Français**

# 5. Le C sur Vircon32

Les quatre premiers chapitres ont fait tourner un programme et l'ont compilé correctement. Celui-ci porte sur le **langage** dans lequel vous l'écrivez : le C qu'accepte v32cc, ce qu'une **machine à mots de 32 bits** lui fait subir, en quoi il diffère du C que vous connaissez sur d'autres plateformes, et en quoi il va au-delà du dialecte du `compile` d'origine que v32cc remplace. Ce n'est pas un cours de C : il suppose que vous savez lire du C, et consacre ses pages aux endroits où la machine fait se comporter le C autrement, aux choses qu'un jeu utilise sans arrêt (structures, tableaux de structures, tables, `enum` et `switch`), et aux en-têtes propres à la console, qui sont votre API.

Il vous faut une chaîne d'outils qui fonctionne ([chapitre 2](02-installing.fr.md)) et les étapes de compilation du [chapitre 3](03-hello-world.fr.md) et du [chapitre 4](04-the-build-pipeline.fr.md). Les programmes se trouvent dans [`examples/ch05-language/`](examples/ch05-language/README.fr.md). La plupart affichent leurs résultats sous forme de lignes de texte grâce à un petit en-tête, `show.h`, de sorte qu'**une seule capture d'écran constitue toute la sortie**, et chaque nombre de ce chapitre est une vraie sortie d'une exécution de la cartouche.

## Sommaire

- [Comment lire les exemples](#comment-lire-les-exemples)
- [La machine à mots](#la-machine-à-mots)
- [char et les types étroits](#char-et-les-types-étroits)
- [Les entiers](#les-entiers)
- [Les flottants et math.h](#les-flottants-et-mathh)
  - [Ce que fait le matériel, et ce que cela coûte](#ce-que-fait-le-matériel-et-ce-que-cela-coûte)
  - [Les fonctions de math.h](#les-fonctions-de-mathh)
- [Quand le CPU vous arrête](#quand-le-cpu-vous-arrête)
- [NULL et les pointeurs](#null-et-les-pointeurs)
- [Structures et tableaux](#structures-et-tableaux)
- [const, la ROM et l'emplacement des données](#const-la-rom-et-lemplacement-des-données)
- [Énumérations, switch, ?:, static et inline](#énumérations-switch--static-et-inline)
- [Le dialecte d'origine et le C](#le-dialecte-dorigine-et-le-c)
  - [Ce que v32cc accepte en plus du compilateur d'origine](#ce-que-v32cc-accepte-en-plus-du-compilateur-dorigine)
  - [Ce que v32cc conserve du compilateur d'origine](#ce-que-v32cc-conserve-du-compilateur-dorigine)
  - [Là où les deux diffèrent](#là-où-les-deux-diffèrent)
- [Les avertissements](#les-avertissements)
- [Les en-têtes d'origine comme API de la console](#les-en-têtes-dorigine-comme-api-de-la-console)
- [Résumé](#résumé)

## Comment lire les exemples

Chaque exemple se compile de la même façon (voir le [chapitre 4](04-the-build-pipeline.fr.md)) :

```sh
$ cd examples/ch05-language
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/sizes.v32            # ou n'importe quel émulateur Vircon32
```

`./Make.sh` est le script qu'a écrit `--rom-xml` (il relance le compilateur, assemble et empaquette `bin/sizes.v32`). Si vous donnez au compilateur des options comme `-Wall`, le script généré s'en souvient. Les programmes commencent par `#title "..."` ([chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche)) et incluent les en-têtes d'origine qu'ils utilisent. La plupart incluent aussi `show.h`, une trentaine de lignes de « console texte » que vous pouvez lire en entier :

```c
#define SHOW_LINES 20
#define SHOW_WIDTH 64

char show_buffer[ SHOW_LINES * SHOW_WIDTH ];
int  show_count = 0;

// la prochaine ligne libre, vidée
char* show_slot( void )
{
    char* line = &show_buffer[ show_count * SHOW_WIDTH ];
    line[ 0 ] = 0;
    show_count++;
    return line;
}

// "label" suivi d'un nombre décimal
void show_int( char* label, int value )
{
    char* line = show_slot();
    char number[ 16 ];
    strcpy( line, label );
    itoa( value, number, 10 );
    strcat( line, number );
}
```

`show_int( "label = ", value )` ajoute une ligne ; `show_hex`, `show_float`, `show_word` et `show_line` font de même pour d'autres sortes de valeurs, et `show_forever()` dessine toutes les lignes à chaque trame. Deux choses dans ce listing sont le sujet de ce chapitre : le texte est un tableau de `char`, et `strcpy`/`strcat`/`itoa` sont les fonctions d'origine de `string.h`, qui prennent des `int*`. Elles s'accordent parce qu'un `char` et un `int` font tous deux un mot.

> [!NOTE]
> Les captures d'écran font 640 x 360, l'écran entier de la console. Le logo du BIOS s'affiche pendant les 250 premières trames, les programmes sont donc capturés un peu après.

## La machine à mots

Le CPU de Vircon32 n'a pas d'octets. La mémoire est une suite de **mots de 32 bits**, une adresse désigne un mot, et chaque registre, chaque case mémoire et chaque valeur que manipule le CPU fait un mot. Le compilateur C n'a aucun moyen de créer un type plus petit, il n'essaie donc pas : **chaque type scalaire occupe exactement un mot**.

[`sizes.c`](examples/ch05-language/sizes.c) demande `sizeof` pour chaque type et affiche la réponse :

```c
show_int( "sizeof( char )      = ", sizeof( char ) );
show_int( "sizeof( short )     = ", sizeof( short ) );
show_int( "sizeof( int )       = ", sizeof( int ) );
show_int( "sizeof( long )      = ", sizeof( long ) );
show_int( "sizeof( float )     = ", sizeof( float ) );
show_int( "sizeof( double )    = ", sizeof( double ) );
show_int( "sizeof( int* )      = ", sizeof( int* ) );
show_int( "sizeof( Particle )  = ", sizeof( struct Particle ) );
show_int( "sizeof( numbers )   = ", sizeof( numbers ) );
show_int( "sizeof( \"Vircon32\" ) = ", sizeof( "Vircon32" ) );
show_int( "strlen( name )      = ", strlen( name ) );
```

![L'écran de sizes.c : chaque type scalaire a une taille de 1, une structure de quatre membres a une taille de 4, un tableau de dix int a une taille de 10, la chaîne « Vircon32 » a une taille de 9 et un strlen de 8](images/ch05-sizes.png)

| Type | Taille en mots | Remarques |
|---|---|---|
| `char`, `signed char`, `unsigned char` | 1 | `char` ne reboucle jamais ; les deux autres si ([section suivante](#char-et-les-types-étroits)) |
| `short`, `unsigned short` | 1 | reboucle à 16 bits |
| `int`, `unsigned`, `long`, `long long` | 1 | tous sur 32 bits ; `long long` provoque un avertissement |
| `float`, `double`, `long double` | 1 | tous le même flottant de 32 bits |
| n'importe quel pointeur | 1 | l'adresse d'un mot |
| une structure | la somme de ses membres | pas de remplissage : rien n'a besoin d'être aligné |
| un tableau | le nombre d'éléments multiplié par la taille d'un élément | |

`sizeof` compte des **mots**, pas des octets, et `CHAR_BIT` vaut 32. Trois conséquences en découlent, et c'est d'elles que viennent la plupart des surprises.

**Les adresses comptent des mots.** `&numbers[9] - &numbers[0]` vaut 9, tout comme la différence des deux adresses converties en entiers :

```c
int* first = &numbers[ 0 ];
int* last  = &numbers[ 9 ];
show_int( "last - first        = ", last - first );             // 9
show_int( "(int)last - (int)first = ", (int)last - (int)first );   // 9 : pas 9 fois quoi que ce soit
```

Il n'existe pas d'« adresse du deuxième octet de cet int ». L'arithmétique des pointeurs, `sizeof` et l'indexation concordent toutes parce que l'unité est partout la même. Du code porté depuis une machine adressée à l'octet qui fait `ptr + sizeof(int)` ou `malloc( n * sizeof(int) )` fonctionne toujours, puisque `sizeof(int)` vaut 1, mais du code qui code en dur 4 pour la taille d'un int ne fonctionne pas.

**Une chaîne est un tableau de mots, un par caractère.** `"Vircon32"` compte huit caractères et un terminateur, donc `sizeof` répond 9, et elle occupe 9 mots de la ROM de la cartouche (la directive `string` de l'assembleur écrit un mot par caractère). C'est pourquoi les en-têtes d'origine prennent des `int*` pour le texte : `print_at( int x, int y, int* text )`. Un `char*` est la même chose, et v32cc convertit de l'un à l'autre sans avertissement :

```c
char name[] = "Vircon32";      // 9 mots, en RAM, remplis au démarrage
print_at( 10, 10, name );      // char* passé là où int* est déclaré
```

Comme un `char` est un mot entier, il peut contenir n'importe quelle valeur, pas seulement de 0 à 255 : `print_at` dessine le glyphe de la police du BIOS dont le numéro est le mot qu'il lit, quel que soit ce mot.

**`memcpy` et `memset` comptent des mots.** Ce sont des fonctions de `misc.h` (pas de la bibliothèque C), chacune une instruction du groupe de chaînes du CPU :

```c
void memset( void* destination, int value, int size )
{
    asm
    {
        "mov CR, {size}"
        "mov DR, {destination}"
        "mov SR, {value}"
        "sets"
    }
}
```

`memset( numbers, 7, 10 )` remplit dix mots, `memcpy( copy, numbers, 10 )` en copie dix, `memcmp` en compare dix. L'instruction s'exécute à un cycle par mot ([`MOVS`, `SETS` et `CMPS`](../asmref.fr.md#opérations-sur-les-chaînes)), donc copier une table de 1 000 mots coûte environ 1 000 cycles : c'est rapide, mais pas gratuit. Passez `sizeof( thing )` (en mots) et vous obtenez toujours le bon nombre.

> [!WARNING]
> Les instructions de chaîne traitent un nombre de 0 comme un nombre de 1 : elles déplacent toujours un mot. `memcpy( dest, src, n )` avec `n == 0` écrit `dest[ 0 ]`. Si `n` peut valoir zéro, protégez l'appel (`if( n > 0 )`), sinon vous écraserez un mot que vous ne vouliez pas toucher.

## char et les types étroits

Un `char` simple est un **mot entier qui ne reboucle pas**. `signed char`, `unsigned char`, `short` et `unsigned short` rebouclent, eux, à 8 ou 16 bits, mais occupent tout de même chacun un mot entier. [`chars.c`](examples/ch05-language/chars.c) montre les deux moitiés :

```c
char          plain   = 250;
signed char   schar   = 127;
unsigned char uchar   = 250;
short         sshort  = 32767;
unsigned short ushort = 65535;

plain  += 100;     // 350 : pas de rebouclage
schar  += 1;       // -128
uchar  += 10;      // 4
sshort += 1;       // -32768
ushort += 1;       // 0
```

![L'écran de chars.c : char 350, signed char -128, uchar 4, short -32768, ushort 0, short s = 70000 donne 4464, sizeof de « ABC » vaut 4, un char contenant 0x12345 le garde en entier](images/ch05-chars.png)

Le rebouclage est réel : le compilateur rétrécit la valeur chaque fois qu'elle est stockée dans l'un de ces types (`short too_big = 70000` donne 4464, soit 70000 modulo 65536). Le `char` simple est l'exception, volontairement, et la raison en est le compilateur d'origine : il lit `char`, `short` et `long` tous comme `int`, si bien que les programmes d'origine stockent sans arrêt des mots entiers dans des tableaux de `char` (texte avec des caractères au-delà de 255, valeurs compactées, etc.). v32cc conserve cela, et donne aux types explicitement étroits leur sens en C. Les règles pratiques :

- Utilisez **`char`** pour le texte et pour les petites valeurs que vous n'avez pas besoin de faire reboucler. Utilisez **`int`** pour tout le reste. Il n'y a aucune place à gagner en choisissant un type plus petit : un tableau de `short` prend autant de RAM qu'un tableau d'`int`.
- Ne choisissez **`unsigned char`** ou **`unsigned short`** que lorsque vous *voulez* le comportement modulo (un compteur qui doit reboucler à 256, un hachage), et attendez-vous à une instruction de plus pour rétrécir la valeur.
- `int8_t`, `uint8_t`, `int16_t` et `uint16_t` sont les types étroits sous d'autres noms et rebouclent de la même façon. `int32_t`, `uint32_t` et les autres sont le mot simple.

> [!IMPORTANT]
> `limits.h` décrit cette séparation. `CHAR_BIT` vaut 32, puisque chaque type occupe un mot, et `CHAR_MIN`/`CHAR_MAX` sont la plage d'`int`, puisque le `char` simple ne reboucle jamais. Les types étroits reçoivent les limites auxquelles ils rebouclent réellement : `SCHAR_MIN`/`SCHAR_MAX` valent -128/127, `UCHAR_MAX` 255, `SHRT_MIN`/`SHRT_MAX` -32768/32767 et `USHRT_MAX` 65535, comme `INT8_MAX`, `UINT8_MAX` et les autres dans `stdint.h`. Ainsi `x & UCHAR_MAX` masque sur 8 bits et `int table[UCHAR_MAX + 1]` a 256 entrées, comme s'y attendent les programmeurs C. Le prix est un écart par rapport à l'ISO C, qui sur une machine à octets lie `UCHAR_MAX` à `2^CHAR_BIT - 1` ([CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md)).

Le `math.h` d'origine définit lui-même `INT_MIN` et `INT_MAX`, avec les mêmes valeurs ; inclure aussi `limits.h` est sans danger.

## Les entiers

Un `int` fait 32 bits, en complément à deux, et reboucle en cas de dépassement, comme on s'y attend : `INT_MAX + 1` vaut `-2147483648`. `long` et `long long` sont le même mot, et `unsigned` est le même mot lu autrement. [`ints.c`](examples/ch05-language/ints.c) en affiche un tour d'horizon :

![L'écran de ints.c : INT_MAX + 1 vaut -2147483648 ; 0u - 1 vaut 0xFFFFFFFF ; u > 1 vaut 1 ; -1 > 1 vaut 0 ; 4000000000u / 2 et >> 1 valent tous deux 2000000000 ; sizeof long long vaut 1 ; -7 / 2 vaut -3 ; -7 % 2 vaut -1 ; -8 >> 1 vaut -4 ; 1 << 31 vaut -2147483648 ; 010 vaut 8 ; '\0' vaut 0](images/ch05-ints.png)

**`unsigned`.** Les comparaisons, divisions, restes, décalages à droite et conversions en flottant d'une valeur `unsigned` sont des opérations non signées : `0u - 1` vaut `0xFFFFFFFF`, `u > 1` est vrai pour elle, et `4000000000u / 2` vaut 2000000000, là où l'arithmétique signée donnerait un nombre négatif. Le compilateur d'origine n'a pas du tout d'`unsigned` ; voir [la section sur le dialecte](#le-dialecte-dorigine-et-le-c). L'affichage est le piège : `itoa( value, text, 10 )` de `string.h` traite la valeur comme **signée** en base 10, affichez donc un nombre non signé supérieur à 2147483647 en base 16, comme le fait l'exemple.

**`long long` fait 32 bits.** C99 en demande au moins 64, et cette machine n'a pas de registre de 64 bits, donc `long long` est le même mot qu'`int`. v32cc le dit, à chaque fois que vous utilisez le type :

```text
ints.c:24:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
```

C'est un avertissement, pas une erreur, donc du code qui mentionne `long long` sans jamais avoir besoin de la plage supplémentaire compile toujours. L'avertissement est là pour ça : un programme qui compte vraiment au-delà de deux milliards a besoin de deux mots et de sa propre arithmétique. `int64_t`, `uint64_t` et `intmax_t` de `<stdint.h>` sont des typedefs silencieux de 32 bits. Pour transformer l'avertissement en erreur pour tout un projet : `--warn-error=long-long` ([avertissements](#les-avertissements)).

**La division et le reste tronquent vers zéro**, comme en C99 : `-7 / 2` vaut `-3` et `-7 % 2` vaut `-1`. Une division entière par zéro n'est pas un comportement indéfini que l'on peut ignorer ; elle arrête le programme ([section suivante](#quand-le-cpu-vous-arrête)).

**Le décalage à droite.** `-8 >> 1` vaut `-4` avec v32cc : `>>` sur un `int` signé est un décalage **arithmétique**, le bit de signe est recopié, ce que font les compilateurs C. Le compilateur d'origine fait aussi un décalage **logique** pour `int`, et donne 2147483644. Le même programme compilé des deux façons, avec `v32cc` et avec `v32cc --stock-mode`, montre la liste complète des différences qui comptent pour les entiers :

| Expression | v32cc (C) | `--stock-mode` (comme le compilateur d'origine) |
|---|---|---|
| `-8 >> 1` | `-4` | `2147483644` |
| `(unsigned)-8 >> 1` | `0x7FFFFFFC` | `0x7FFFFFFC` |
| `010` | `8` (octal) | `10` (décimal, avec un avertissement) |
| `'\0'` | `0` | `48`, le caractère `'0'` (avertissement `stock-escape`) |
| `1 << 31`, `0x80000000` | `-2147483648` | `-2147483648` |

Si vous écrivez des programmes pour v32cc seul, la colonne C est ce que vous obtenez et vous pouvez oublier la colonne de droite. Si un programme compilé pour le `compile` d'origine dépend de son `>>` logique (certains codes de hachage et de manipulation de bits le font), compilez-le avec `--stock-mode` ou écrivez `(unsigned)x >> n`, qui a le même sens dans les deux cas. Le [chapitre 16](16-replacing-the-stock-compiler.fr.md) traite du portage.

> [!TIP]
> Diviser par une constante qui n'est pas une puissance de deux est un vrai `IDIV`, une instruction comme une autre ici ([le tableau des coûts ci-dessous](#les-flottants-et-mathh)), vous n'avez donc pas besoin de décalages pour la vitesse comme sur les petits CPU. Utilisez `/ 2` et `% 10`, et gardez `>>` pour les champs de bits et les données compactées.

## Les flottants et math.h

`float`, `double` et `long double` sont **le même flottant IEEE de 32 bits**. Il n'y a qu'un seul type à virgule flottante, donc un `double` n'a pas plus de précision qu'un `float` et il n'y a rien à y gagner : `16777216.0 + 1.0` vaut `16777216` dans les deux cas, parce qu'un flottant de 32 bits a une mantisse de 24 bits. `DBL_DIG` vaut 6. Utilisez `float` et écrivez les constantes sous la forme `1.5`.

[`floats.c`](examples/ch05-language/floats.c) montre les conversions et les fonctions de `math.h` :

![L'écran de floats.c : sizeof(float) = sizeof(double) = 1 ; (int)3.99 vaut 3 ; (int)-3.99 vaut -3 ; 7 / 2 vaut 3 ; 7 / 2.0 vaut 3.5 ; sqrt(2.0) vaut 1.41421 ; sin(pi/2) vaut 1 ; pow(2,10) vaut 1024 ; floor(-2.5) vaut -3 ; ceil(-2.5) vaut -2 ; fmod(7.5,2) vaut 1.5 ; dix fois 0.1 n'est pas égal à 1.0](images/ch05-floats.png)

- **Les conversions sont celles du C.** La conversion de `float` en `int` tronque vers zéro (`(int)-3.99` vaut `-3` ; appelez d'abord `round()` pour arrondir). Un `int` mélangé à un `float` est d'abord converti en `float`. `7 / 2` est une division entière même quand le résultat est stocké dans un flottant (3), et `7 / 2.0` vaut `3.5`. Au-delà de 2^24, un `int` ne tient plus exactement dans un `float`.
- **Le piège des comparaisons est le piège habituel** : dix additions de 0.1 ne donnent pas exactement 1.0. Comparez avec une tolérance (`fabs( a - b ) < 0.001`) ou gardez l'état du jeu en entiers (pixels, trames) et convertissez pour le dessin.
- **`floor`, `ceil` et `round` renvoient un `float`**, pas un `int`. Convertissez le résultat : `(int)floor( x )`.
- **Les angles sont en radians** (`pi` est une macro de `math.h` : 3.1415926), et l'axe y de l'écran pointe vers le bas, ce qui compte quand vous transformez un angle en direction : `y = sin( angle )` va *vers le bas* de l'écran.

### Ce que fait le matériel, et ce que cela coûte

Le CPU dispose d'instructions flottantes : `FADD`, `FSUB`, `FMUL`, `FDIV`, les conversions `CIF` (entier vers flottant) et `CFI` (flottant vers entier), et même `SIN`, `ACOS`, `ATAN2`, `LOG` et `POW`. Le `math.h` d'origine enveloppe chacune dans une fonction dont le corps fait quelques lignes d'assembleur. Chaque instruction prend **un cycle**, quoi qu'elle fasse ([comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame)) : `FDIV` coûte autant que `IADD`.

Le coût du code C est donc facile à lire : c'est le nombre d'instructions qu'écrit v32cc. [`cost.c`](examples/ch05-language/cost.c) chronomètre des opérations avec le compteur de cycles (`get_cycle_counter()`, [chapitre 6](06-game-loop-and-timing.fr.md)) sur 100 répétitions, déduction faite de la boucle vide :

![L'écran de cost.c : la boucle vide fait 8 cycles par itération ; l'addition, la multiplication et la division d'int et de float font toutes 4 ; les conversions 3 ; sqrt 14, sin 11, atan2 16, abs 11](images/ch05-cost.png)

| Instruction C | Cycles | Pourquoi |
|---|---|---|
| `r = a + b`, `a * b`, `a / b` | 4 | chargement, chargement, une opération, stockage |
| `s = f + g`, `f * g`, `f / g` | 4 | pareil, avec l'instruction flottante |
| `s = (float)a`, `r = (int)f` | 3 | chargement, `CIF` ou `CFI`, stockage |
| `s = f + a` (mixte) | 5 | la conversion ajoute une instruction |
| `s = sqrt( f )` | 14 | un appel : argument sur la pile, `POW`, retour |
| `s = sin( f )` | 11 | un appel et un `SIN` |
| `s = atan2( f, g )` | 16 | un appel et `ATAN2` |
| `r = abs( a )` | 11 | `abs` est aussi une fonction, pas une macro |

Deux leçons. D'abord, une expression mixte n'est pas chère, mais chaque conversion est une instruction que vous pouvez éviter en gardant un calcul dans un seul type. Ensuite, **le vrai coût, ce sont les accès mémoire et les appels** : v32cc ne fait aucune optimisation, donc chaque variable locale vit en mémoire et chaque instruction C charge et stocke. Les fonctions de `math.h` paient chacune un appel (sept cycles supplémentaires ou plus), sortez donc `sin( angle )` d'une boucle quand l'angle ne change pas. Supprimer les chargements et les stockages, c'est ce que fait `v32opt` ([chapitre 18](18-advanced-features.fr.md)).

### Les fonctions de math.h

| Fonction | Remarque |
|---|---|
| `min( a, b )`, `max( a, b )`, `abs( a )` | sur des `int` |
| `fmin`, `fmax`, `fabs`, `fmod( x, y )` | sur des `float` |
| `floor`, `ceil`, `round` | renvoient un `float` |
| `sin`, `cos`, `tan`, `asin`, `acos`, `atan2( y, x )` | radians ; `cos` est `sin( x + pi/2 )` |
| `sqrt`, `pow( x, y )`, `exp`, `log` | `sqrt( x )` est `pow( x, 0.5 )` ; `log` est le logarithme népérien |

Chacune des fonctions matérielles a un domaine, et **en sortir est une erreur du CPU, pas un NaN** : `sqrt` d'un nombre négatif, `pow` d'une base négative avec un exposant fractionnaire, `log` de zéro ou moins, `acos` et `asin` hors de -1 à 1, `atan2( 0, 0 )` et `tan` là où le cosinus est nul. Rien dans le système ne produit d'infini ni de NaN ([codes d'erreur du CPU](../asmref.fr.md#codes-derreur-du-cpu)).

## Quand le CPU vous arrête

Une erreur que le CPU peut détecter n'est pas un comportement indéfini, et ce n'est pas quelque chose que votre programme peut intercepter. Le CPU enregistre un code, saute au **gestionnaire d'erreurs du BIOS**, qui affiche l'erreur à l'écran et s'arrête. Deux d'entre elles, que vous rencontrerez en écrivant du C, sont la **division par zéro** (entière comme flottante) et l'**accès mémoire invalide**, ce que provoque le déréférencement de `NULL`. [`traps.c`](examples/ch05-language/traps.c) déclenche l'une ou l'autre à la demande (le bouton A divise par zéro, le bouton B lit à travers `NULL`) :

```c
int divisor = 0;           // un zéro à l'exécution (le compilateur ne peut pas le voir)
int* nothing = NULL;

if( gamepad_button_a() > 0 )
{
    int boom = 100 / divisor;
    show_int( "not reached: ", boom );
}

if( gamepad_button_b() > 0 )
{
    int boom = *nothing;
    show_int( "not reached: ", boom );
}
```

| Bouton A | Bouton B |
|---|---|
| ![L'écran d'erreur du BIOS : ERROR: DIVISION BY ZERO, avec le pointeur d'instruction 0x20000310](images/ch05-trap-divzero.png) | ![L'écran d'erreur du BIOS : ERROR: INVALID MEMORY READ, avec le pointeur d'instruction 0x20000324](images/ch05-trap-null.png) |

L'écran montre le **pointeur d'instruction** de l'instruction fautive (une adresse dans la cartouche, `0x2...`), l'instruction et son immédiat. Avec `-g` et v32sim ([chapitre 17](17-debugging.fr.md)), l'adresse vous mène à la ligne de C. La liste complète des codes, et les registres que reçoit le gestionnaire, se trouvent dans la [référence de l'assembleur](../asmref.fr.md#codes-derreur-du-cpu). Protégez les diviseurs (`if( count > 0 )`) plutôt que d'espérer.

## NULL et les pointeurs

Sur Vircon32, `NULL` vaut **-1**, pas 0. C'est le choix du compilateur d'origine et v32cc le conserve, avec la règle qui l'accompagne : **un pointeur est vrai quand il n'est pas `NULL`**.

Pourquoi -1 ? Parce que **l'adresse 0 est de la RAM tout à fait valable**. La RAM est la première page de l'espace d'adressage, et son premier mot a l'adresse 0 ([carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)). Sur une machine où 0 est une adresse réelle et utilisable, un pointeur nul doit être une adresse qui n'est jamais valide. La page d'une adresse est choisie par les bits 28 et 29, donc `0xFFFFFFFF` tombe dans la page 3, la carte mémoire, à un décalage (`0x0FFFFFFF`) bien au-delà de ses 256 k mots. La lire ou l'écrire est un **accès mémoire invalide**, si bien qu'un déréférencement égaré de `NULL` arrête le programme aussitôt, comme le montre la capture ci-dessus, au lieu de corrompre silencieusement une variable.

```mermaid
flowchart LR
    subgraph space ["adresse de 32 bits : les bits 28-29 choisissent la page"]
        direction TB
        p0["page 0 : RAM, 0x00000000 - 0x003FFFFF<br/>(4M mots, l'adresse 0 est utilisable)"]
        p1["page 1 : BIOS, 0x10000000 -"]
        p2["page 2 : ROM de la cartouche, 0x20000000 -"]
        p3["page 3 : carte mémoire, 0x30000000 - 0x3003FFFF"]
    end
    null["NULL = -1 = 0xFFFFFFFF<br/>page 3, décalage 0x0FFFFFFF :<br/>au-delà de la fin de la carte"] -.-> p3
```

[`nulls.c`](examples/ch05-language/nulls.c) essaie les cas qui comptent. La première sortie est celle par défaut de v32cc ; la seconde est compilée avec `--null 0` :

![L'écran de nulls.c : (int)NULL vaut -1, un pointeur initialisé avec la constante 0 vaut -1, un pointeur initialisé avec une variable qui vaut 0 vaut 0, un pointeur global jamais initialisé vaut 0 ; un pointeur issu de la constante est faux, from_null == NULL vaut 1, from_variable et never_set sont vrais ; le mot 0 de la RAM vaut 0](images/ch05-nulls.png)

| | par défaut | `--null 0` |
|---|---|---|
| `(int)NULL` | -1 | 0 |
| `int* p = 0;` (la constante 0) | -1 : c'**est** `NULL` | 0 |
| `int* p = (int*)zero;` (une variable qui contient 0) | 0 : l'adresse 0, **pas** `NULL` | 0 |
| un `int* p;` global jamais affecté | 0 : **pas** `NULL`, donc `if( p )` est **vrai** | 0, qui est `NULL` : faux |
| `if( p )` pour `p = NULL` | faux | faux |

Les pièges de ce tableau :

- **Une constante 0 convertie en pointeur est `NULL` ; un 0 à l'exécution ne l'est pas.** Le compilateur reconnaît la *constante* et la remplace par -1. Un pointeur dont la valeur arrive sous la forme de l'entier 0 est l'adresse 0.
- **La mémoire est mise à zéro, ce qui n'est pas nul.** La RAM est effacée au démarrage, donc un pointeur global ou statique commence à 0, et 0 est une adresse valide, donc `if( p )` est **vrai** pour lui. Initialisez chaque pointeur que vous testerez : `int* p = NULL;`. Une structure allouée par calloc qui contient des pointeurs a le même problème.
- **`memset( ..., 0, ... )` ne produit pas de pointeurs `NULL`.**

`--null 0` bascule la convention pour du code écrit selon l'autre, comme les programmes de v32c++ ou de V32DOS ([`--target-compat=v32cxx`](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) est la même option, nommée pour eux), et avec elle un pointeur est vrai quand il diffère de 0. Ne l'utilisez que pour du code écrit pour elle, et donnez la même valeur à tous les fichiers d'un programme : les en-têtes d'origine eux-mêmes, dont le `malloc` de `misc.h`, sont écrits pour -1.

**Ce que change `--hosted`.** `--hosted` sélectionne la bibliothèque C ([chapitre 15](15-the-c-library.fr.md)). En plus de lier `libc.v32a`, il place les en-têtes de la bibliothèque **avant** ceux d'origine dans le chemin d'inclusion, et il fixe `NULL` à 0, puisque la bibliothèque C est écrite pour cela. `-E` montre l'effet de chacun :

```sh
$ printf '#include <stddef.h>\nint x = (int)NULL;\n' > n.c
$ v32cc -E n.c | tail -1
int x = (int)((void *)(-1));
$ v32cc --hosted -E n.c | tail -1
int x = (int)((void *)(0));
```

Les en-têtes qui existent aux deux endroits sont désormais ceux de la bibliothèque. `<string.h>` est le cas le plus net : celui de la bibliothèque n'a ni `itoa` ni `ftoa`, donc un programme qui inclut `show.h` ne compile plus avec `--hosted` :

```text
show.h:40:5: warning: implicit declaration of function 'itoa' [-Wimplicit-function]
show.h:40:5: error: undefined reference to 'itoa'
```

C'est normal : un programme hébergé affiche avec `printf` et n'utilise pas les utilitaires de chaînes d'origine. Un programme pour la console nue n'utilise pas `--hosted` du tout.

## Structures et tableaux

Les structures sont de simples suites de mots, et **ce sont des valeurs** : on peut les affecter avec `=`, les passer par valeur à une fonction, les renvoyer par valeur et les mettre dans des tableaux. Le dialecte propre au compilateur d'origine en permet aussi une partie (il accepte les valeurs de structure, écrites avec l'étiquette seule : `P f( P p )`). v32cc accepte tout cela, dans l'écriture du C standard.

[`structs.c`](examples/ch05-language/structs.c) est une miniature de la façon dont les jeux s'en servent : un vecteur de deux mots, un ennemi fait de vecteurs, et **un tableau d'ennemis comme population entière** :

```c
typedef struct
{
    int x, y;
} Vec2;

typedef struct
{
    Vec2 pos;
    Vec2 speed;
    int  hp;
    int  active;
} Enemy;

#define MAX_ENEMIES 8

// toute la population est un seul tableau en RAM, mis à zéro au démarrage (donc rien n'est actif)
Enemy enemies[ MAX_ENEMIES ];
```

Ce motif est la colonne vertébrale des trois jeux de la série : un tableau fixe de structures, un drapeau `active` au lieu d'une allocation, des boucles sur le tableau pour mettre à jour et dessiner. Pas de `malloc` qui puisse échouer, pas de mémoire à libérer, pas de fragmentation, et la RAM vaut zéro au démarrage, donc chaque emplacement commence inactif. Les tailles découlent de « un mot par scalaire » : `sizeof( Vec2 )` vaut 2, `sizeof( Enemy )` vaut 6, et le tableau fait 48 mots.

**Par valeur.** Passer une structure copie tous ses mots sur la pile, et en renvoyer une les recopie à travers un pointeur caché vers le tampon de l'appelant (la [convention d'appel](../asmref.fr.md#convention-dappel)) :

```c
Vec2 vec_add( Vec2 a, Vec2 b )
{
    Vec2 sum = { a.x + b.x, a.y + b.y };
    return sum;
}

enemies[ i ].pos = vec_add( enemies[ i ].pos, enemies[ i ].speed );
```

C'est propre pour une petite structure comme `Vec2` ; pour une grande, passez un pointeur (`Enemy*`) et le coût est d'un mot. L'**affectation** copie aussi les mots, et la copie est indépendante :

```c
Enemy copy = enemies[ 0 ];
copy.hp = 99;                           // enemies[ 0 ].hp vaut toujours 3
```

**Les initialiseurs désignés et les littéraux composés**, tous deux issus de C99, sont la façon lisible de construire une structure ou une table. Un initialiseur désigné nomme les membres, et les membres omis valent zéro. Un littéral composé, `(Vec2){ 1, 2 }`, est une structure temporaire sans nom écrite là où elle sert :

```c
Enemy e = { .pos = pos, .speed = speed, .hp = hp, .active = 1 };

int a = spawn( spawn_points[ 0 ], (Vec2){ 1, 2 }, 3 );

const Vec2 spawn_points[ 4 ] =
{
    [ 0 ] = { 10, 20 },
    [ 3 ] = { .y = 99, .x = 630 },
};
```

![L'écran de structs.c : sizeof Vec2 vaut 2, Enemy 6, le tableau 48 ; deux ennemis créés dans les emplacements 0 et 1 ; après dix pas, l'ennemi 0 est en x 20, y 40 et l'ennemi 1 en x 610 ; le hp d'une copie est indépendant ; spawn_points[1].x vaut 0 et spawn_points[3].x vaut 630](images/ch05-structs.png)

**Comparer.** Sous son propre nom, v32cc suit le C : `==` sur deux structures est une erreur (`invalid operands to comparison`). Comparez les membres, ou comparez les mots : `memcmp( &a, &b, sizeof( Enemy ) )`, qui compte des mots, comme vu plus haut. Le compilateur d'origine autorise `==` sur les structures, tout comme `--stock-mode` ([la section sur le dialecte](#là-où-les-deux-diffèrent)).

**L'étiquette d'une structure est un nom de type.** Après `struct P { int x; };`, `struct P a;` et `P a;` sont tous deux acceptés, comme dans les en-têtes d'origine (`time.h` déclare `date_info`, et ses fonctions prennent des `date_info*`). Vous pouvez écrire l'un ou l'autre ; la série écrit des noms `typedef` dans son propre code, ce qui est la manière du C.

Les tableaux fonctionnent comme en C, avec deux détails. **Les paramètres tableaux sont des pointeurs** : le `sizeof` de l'un d'eux à l'intérieur de la fonction vaut 1, passez donc le nombre d'éléments. Et **une table constante de plusieurs mots a sa place en ROM** (section suivante), ce qui est la raison pour laquelle `spawn_points` est `const`.

## const, la ROM et l'emplacement des données

La cartouche est une ROM : le programme et ses données vivent dans la **page de la cartouche**, à partir de `0x20000000`, en lecture seule. La RAM est la **page de RAM**, qui commence à 0 et est en lecture/écriture ; la pile commence à son sommet et croît vers le bas. La question de savoir où va chaque sorte de données est la question de ce qu'elle coûte.

```mermaid
flowchart TB
    subgraph rom ["Page de la cartouche 0x20000000 (lecture seule)"]
        code["programme : vos fonctions, les fonctions d'en-tête que vous utilisez"]
        consts["tables const et littéraux de chaîne"]
    end
    subgraph ram ["Page de RAM 0x00000000 (lecture/écriture, 4M mots)"]
        globals["globales, à partir de l'adresse 1 (mises à zéro, ou initialisées par le code de démarrage)"]
        free["libre : le tas de malloc (misc.h d'origine : à partir de 1M mots), si vous l'utilisez"]
        stack["pile, à partir de 0x003FFFFF vers le bas"]
    end
    code --> globals
    rom -.->|"rien n'est copié : les données const sont lues là où elles sont"| ram
```

[`rom.c`](examples/ch05-language/rom.c) en déclare de chaque sorte et affiche leurs adresses :

```c
const int primes[ 5 ]  = { 2, 3, 5, 7, 11 };    // ROM : lecture seule, ne coûte pas de RAM
int       scores[ 5 ]  = { 10, 20, 30 };        // RAM : initialisé, le reste à zéro
int       lives        = 3;                     // RAM, initialisé
int       never_touched;                        // RAM, zéro
const char title[]     = "ROM string";          // ROM
```

![L'écran de rom.c : les tableaux const sont en 0x200003AF et 0x200003B4, dans la page de la cartouche ; les autres globales sont en 0x502, 0x507 et 0x508, en RAM](images/ch05-rom.png)

- **Les globales `const` vont en ROM avec v32cc** : leurs adresses commencent par `0x2`, et elles ne coûtent ni RAM ni temps de démarrage. C'est la bonne place pour les cartes de tuiles, les données de niveaux, les tables d'animation, le texte : tout ce qui ne change pas. Écrire dans la ROM à travers un pointeur converti est une écriture mémoire invalide et arrête le programme. Avec le compilateur d'origine (et avec `--stock-mode`), une globale `const` est une variable ordinaire en RAM ; le même programme compilé ainsi montre les tableaux const en `0x501` et `0x50D`, en RAM.
- **Les globales sont en RAM, et la RAM vaut zéro au démarrage** : la console efface toute la RAM à la mise sous tension et à la réinitialisation ([comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame)). Le BIOS s'exécute avant votre programme et peut y laisser des valeurs ; le code de démarrage de v32cc remet donc à zéro les mots des globales, un cycle par mot (nécessite v32cc `20261218-dev` ou plus récent). Une globale sans initialiseur vaut donc 0 (attention aux pointeurs, [voir plus haut](#null-et-les-pointeurs)). La première globale se trouve à l'adresse **1** avec v32cc, ce qui garde l'adresse 0 libre ; la disposition d'origine commence à 0 (`--data-base 0`, qu'utilise `--stock-mode`).
- **Une globale initialisée qui n'est pas `const` coûte du code.** La RAM est effacée, pas chargée, donc une valeur initiale non nulle doit être *stockée* : v32cc écrit une fonction `__global_scope_initialization` qui s'exécute avant `main` et contient un `mov` et un stockage pour chaque mot non nul :

  ```asm
  __global_scope_initialization:
    push BP
    mov BP, SP
    mov R0, 10
    mov [global_scores], R0
    mov R0, 20
    mov [%eval(global_scores+1)], R0
    mov R0, 30
    mov [%eval(global_scores+2)], R0
    mov R0, 3
    mov [global_lives], R0
    ...
  ```

  Les mots nuls de `scores` sont sautés. Chaque mot non nul coûte deux instructions, `mov R0, value` et un stockage, soit quatre mots de code (un immédiat suit chaque instruction) et deux cycles au démarrage. Une table initialisée de 1 000 entrées coûte environ 4 000 mots de code, 2 000 cycles avant `main` et 1 000 mots de RAM ; en `const`, elle coûte 1 000 mots de ROM et rien d'autre. **Si une table n'est jamais modifiée, rendez-la `const`.**
- **Les locales statiques** vivent en RAM comme les globales (elles reçoivent un nom unique, `calls_0_s0`, dans l'assembleur généré) et gardent leur valeur entre les appels : `static int calls = 0;` dans `counter()` fait que le troisième appel renvoie 3. C'est la façon propre de garder un compteur privé à une fonction.
- **Les locales** vivent sur la pile et ne sont **pas** mises à zéro : une locale `int total;` contient ce que contenait la pile, initialisez-la donc (le `-Wall` de v32cc avertit quand on en lit une non initialisée, voir [avertissements](#les-avertissements)). Un tableau local avec un initialiseur partiel, `int local[ 4 ] = { 1 };`, est rempli de zéros au-delà de l'initialiseur.
- **Les initialiseurs au niveau du fichier doivent être des constantes** en mode C. `int doubled = base * 2;` ou `int x = f( 1 );` au niveau du fichier est une erreur (`not a compile-time constant`), parce que le C n'a pas de code à exécuter à cet endroit. Le compilateur d'origine l'autorisait et exécutait ces initialiseurs au démarrage ; `--stock-mode` aussi. Dans votre propre code, affectez plutôt dans `main` (ou dans une fonction `init()`). Une macro qui se développe en une expression constante, comme `ROW( 0 )` dans `rom.c`, convient : le tableau `table` s'initialise à partir de trois d'entre elles.
- **Les littéraux de chaîne** vivent en ROM, un mot par caractère. Deux façons de garder une chaîne diffèrent par leur coût et par ce que vous pouvez en faire :

  | Déclaration | Où | Pouvez-vous y écrire ? |
  |---|---|---|
  | `const char title[] = "ROM string";` | ROM | non |
  | `char name[] = "Vircon32";` | RAM, remplie par le code de démarrage | oui |
  | `char* p = "text";` | `p` en RAM, les caractères en ROM | non (une écriture provoque une erreur) |

  Utilisez un tableau de `char` en RAM quand vous construisez une chaîne (une ligne de score), et `const` pour du texte fixe.

> [!NOTE]
> v32cc lie le programme entier et **supprime ce que rien n'utilise** : fonctions, données en ROM et globales non référencées. Un en-tête de quarante fonctions ne coûte que celles que vous appelez. `--keep-data` conserve toutes les globales, et `--print-kept` liste ce qui a survécu ([chapitre 14](14-multi-file-projects.fr.md)).

## Énumérations, switch, ?:, static et inline

Ce sont des éléments courants du C ; les parties propres à la machine, c'est ce qu'ils deviennent une fois compilés. [`flow.c`](examples/ch05-language/flow.c) les contient tous :

```c
// un ensemble de constantes nommées : chacune fait un mot, en comptant à partir de 0
enum Direction { DIR_UP, DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_COUNT };

// interne à ce fichier : invisible des autres unités, et supprimée quand rien ne l'appelle
static int clamp( int value, int low, int high )
{
    return value < low ? low : ( value > high ? high : value );
}

static inline int sign( int value )
{
    return ( value > 0 ) - ( value < 0 );
}
```

- **`enum`** vous donne des constantes entières nommées, d'un mot chacune. Un type énuméré est un `int`, et les constantes sont de simples expressions constantes : elles servent de tailles de tableaux (`const int dy_table[ DIR_COUNT ]`), d'étiquettes `case`, et dans du code sans `#if` qui serait sinon un mur de `#define`. Une dernière entrée `..._COUNT` est l'idiome pour le nombre de valeurs.
- **`?:`** est l'opérateur conditionnel, absent du compilateur d'origine, et seule la branche choisie s'exécute : `x > 5 ? x * 2 : x / 0` est sans danger.
- **`static` sur une fonction** la rend privée au fichier et permet à l'édition de liens de l'éliminer si elle n'est pas appelée. `static` sur une globale fait de même pour la variable. Dans un programme d'un seul fichier, `static` ne coûte rien et documente l'intention ; dans un projet de plusieurs fichiers ([chapitre 14](14-multi-file-projects.fr.md)), il évite les conflits de noms.
- **`inline`** est accepté. v32cc lui-même n'intègre jamais en ligne et n'optimise jamais : `inline` et `__attribute__(( always_inline ))` ne font qu'enregistrer une indication pour l'optimiseur séparé v32opt ([chapitre 18](18-advanced-features.fr.md)). Écrire `inline` est donc correct, et gratuit.

**`switch`** se compile de deux façons, selon les cas. Avec peu de cas, ou avec des cas très espacés, c'est une chaîne de comparaisons et de sauts (ce que deviennent les quatre cas de `dx_of`). Avec **cinq cas ou plus, proches les uns des autres** (la plage couvre au plus trois fois le nombre de cas), v32cc écrit une **table de sauts** et l'indexe, ce qui prend les mêmes quelques instructions quel que soit le nombre de cas :

```c
enum Item { ITEM_NONE, ITEM_COIN, ITEM_KEY, ITEM_GEM, ITEM_BOMB, ITEM_HEART };

int points_of( enum Item item )
{
    switch( item )
    {
        case ITEM_NONE:  return 0;
        case ITEM_COIN:  return 10;
        case ITEM_KEY:   return 50;
        case ITEM_GEM:   return 100;
        case ITEM_BOMB:  return -50;
        case ITEM_HEART: return 25;
        default:         return 0;
    }
}
```

```asm
__function_points_of:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0
  jt R1, .case_63            ; sous le premier cas : default
  mov R1, R0
  igt R1, 5
  jt R1, .case_63            ; au-dessus du dernier cas : default
  mov R1, .jtab_5
  iadd R1, R0
  mov R1, [R1]               ; charger l'adresse du cas
  jmp R1                     ; et y sauter
.jtab_5:
  pointer .case_57
  pointer .case_58
  ...
```

Dix instructions pour aiguiller, deux vérifications de plage et le saut par la table, puis le code propre au cas. C'est la forme de la machine à états d'un jeu ([chapitre 6](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)). Quand tous les cas font le même genre de chose, une **table const** est encore plus simple qu'un switch : `dy_table[ DIR_DOWN ]` est un seul chargement, puisque `dy_table` vaut `{ -1, 0, 1, 0 }`. Et v32cc accepte aussi le passage au cas suivant (*fall-through*) et la plage GNU `case 1 ... 3:`, comme le fait `describe()` dans l'exemple.

![L'écran de flow.c : DIR_COUNT 4, DIR_LEFT 3, BLUE 0xFFFF0000, clamp 100, sign -1, dx_of -1, dy_table 1, points_of 100, describe(2) few, describe(5) some, describe(9) many, et le ternaire 14](images/ch05-flow.png)

## Le dialecte d'origine et le C

Le compilateur d'origine, `compile`, lit un **dialecte** : un petit langage semblable au C conçu pour la console, et v32cc le lit tel quel. Il va ensuite bien au-delà. Les trois sous-sections ci-dessous disent ce qui le dépasse, ce qui en est conservé, et où le dialecte et le C tirent dans des directions différentes ; le [chapitre 16](16-replacing-the-stock-compiler.fr.md) mène la troisième partie à sa conclusion avec un portage.

### Ce que v32cc accepte en plus du compilateur d'origine

Le tableau est un sondage : chaque ligne est une construction, donnée au `compile` d'origine et à v32cc. L'erreur d'origine est son propre message, abrégé.

| Construction | Le compilateur d'origine | v32cc |
|---|---|---|
| `static` (fonctions, globales, locales) | `identifier "static" has not been declared` | oui |
| `unsigned` | `identifier "unsigned" has not been declared` | oui, avec une arithmétique non signée |
| l'opérateur conditionnel `a ? b : c` | `character '?' is not a valid identifier start` | oui |
| `inline`, `volatile` | refusés | oui |
| `long long`, `1e3`, `1.5f`, `0b101` | refusés (`bad floating point literal` pour les trois derniers) | oui (`long long` provoque un avertissement) |
| l'opérateur virgule, `int a = ( 1, 2 );` | refusé (`error: at this open parenthesis`) | oui |
| `int main( void )` qui renvoie une valeur | `function "main" cannot return any value` | oui |
| `#if` avec une expression | `unsupported preprocessor directive "if"` | oui, ainsi que `#pragma`, `#embed`, `__has_include` |
| initialiseurs désignés `{ .y = 2 }`, `[ 2 ] = 5` | `expected '{'`, `arrays need to be declared as 'type[n] name'` | oui |
| littéraux composés `(Vec2){ 1, 2 }` | `expected an argument type` | oui |
| déclarateurs de tableaux standard `int t[ 4 ]`, `int m[ 2 ][ 3 ]`, `int a[]` | `in this compiler, arrays need to be declared as 'type[n] name'` | oui |
| `struct P x;` et `union U u;` écrits avec le mot-clé, structures anonymes, champs de bits | `expected '{'`, `expected ';'` | oui (les largeurs des champs de bits ne sont pas respectées : `-Wbitfield`) |
| déclarateurs de pointeurs de fonction `void ( *f )( void )`, `typedef void ( *F )( void )` | `expected a type` | oui, donc une table de fonctions fonctionne |
| fonctions variadiques `f( int n, ... )` | `expected an argument type` | oui |
| `_Static_assert`, `_Generic`, expressions-instructions `({ ... })` | refusés | oui |
| `restrict`, `typeof`, `nullptr`, `constexpr`, attributs `[[...]]` | refusés | oui |

Ce que le compilateur d'origine avait déjà, et que v32cc lit bien sûr : les commentaires `//`, `typedef`, `enum`, `switch`, `goto`, `do`/`while`, une déclaration n'importe où dans un bloc, `for( int i = 0; ... )`, `bool` et `true`/`false`, une structure passée, renvoyée et affectée par valeur (écrite avec son étiquette seule, `P f( P p )`), un tableau de structures `P[ 4 ] g;`, des initialiseurs comme `P a = { 1, 2 };`, et les pointeurs de pointeurs. La liste de ce que couvre le C, édition par édition, avec chaque sondage, se trouve dans [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md) : C89 est complet, C99 n'a pas les tableaux de longueur variable ni `_Complex`, et C11 et C23 sont en grande partie présents.

### Ce que v32cc conserve du compilateur d'origine

Tout ceci est voulu, et c'est pourquoi un programme écrit pour les outils d'origine compile sans modification :

- **Les en-têtes d'origine**, non modifiés, dans le chemin d'inclusion par défaut ([le tour d'horizon ci-dessous](#les-en-têtes-dorigine-comme-api-de-la-console)).
- **La syntaxe de déclarateur d'origine**, `int[ 40 ] table;`, où la taille fait partie du type, en plus de l'écriture du C. L'exemple [`stockstyle.c`](examples/ch05-language/stockstyle.c) l'utilise :

  ```c
  int[ 5 ] table = { 5, 4, 3, 2, 1 };       // le déclarateur d'origine : la taille va avec le type

  void main()                               // et un void main, comme l'exige le compilateur d'origine
  ```

  `sizeof( table )` vaut 5 dans les deux cas. Le déclarateur est aussi ce qu'utilisent les en-têtes d'origine (`int[ 12 ] month_days` dans `time.h`), donc ils continuent de compiler.
- **Les blocs `asm { "..." }`**, avec `{x}` qui désigne une variable (et `{&x}` l'étiquette d'une globale ou d'une fonction). Le résultat d'une fonction dont le corps est un bloc asm est ce qui se trouve dans `R0` à la fin, et c'est ainsi que chaque fonction d'en-tête renvoie sa valeur :

  ```c
  int add_in_asm( int a, int b )
  {
      asm
      {
          "mov R0, {a}"
          "mov R1, {b}"
          "iadd R0, R1"
      }
  }
  ```

  Le [chapitre 18](18-advanced-features.fr.md) traite en détail de l'assembleur en ligne, avec la convention d'appel et les règles sur ce que vous pouvez écraser.
- **`embedded`** : une déclaration qui inclut un fichier de données dans la cartouche au moment de l'édition de liens. Elle a sa place avec les données et la carte mémoire, au [chapitre 13](13-data-tilemaps-and-saves.fr.md).
- **La convention d'appel et le code de démarrage** (`call main`, puis `hlt`), si bien que les fichiers objets et l'assembleur écrit à la main se mélangent librement avec ceux des outils d'origine ([référence de l'assembleur](../asmref.fr.md#convention-dappel)).
- **`NULL` vaut -1 et un pointeur est vrai quand il n'est pas `NULL`**, comme vu plus haut.
- **`void main()`** est accepté, tout comme `int main( void )`.

### Là où les deux diffèrent

Là où le dialecte d'origine et le C sont en désaccord, v32cc sous son propre nom suit le C, et `--stock-mode` (ou v32cc lancé sous le nom `compile`) suit le compilateur d'origine. Le tableau complet des différences se trouve au [chapitre 16](16-replacing-the-stock-compiler.fr.md) ; celles que vous remarquerez en premier :

| | le compilateur d'origine, et `--stock-mode` | v32cc sous son propre nom |
|---|---|---|
| `Texture* a, b;` | deux pointeurs | `a` un pointeur, `b` une `Texture` (comme en C) |
| `a == b` sur des structures | compare mot par mot | une erreur |
| `int c = f( 1 );` au niveau du fichier | s'exécute au démarrage, avant `main` | une erreur : pas une constante |
| `-8 >> 1` | logique | arithmétique |
| `010`, `'\0'` | dix, `'0'` | huit, 0 |
| constantes flottantes | arrondies à six décimales | exactes |
| globales `const` | en RAM, conservées | en ROM, supprimées si inutilisées |
| `(int*)0` | l'adresse 0 | `NULL` |
| l'adresse de la première globale | 0 | 1 |

[`dialect.c`](examples/ch05-language/dialect.c) est un fichier qui en déclenche trois. Il commence par `// v32ref: expect-fail`, le marqueur qu'utilise cette série pour un programme qui est **censé** ne pas compiler :

```c
int base = 5;
int doubled = base * 2;       // 1. un initialiseur au niveau du fichier qui n'est pas une constante

int main( void )
{
    int value = 1;
    int* a, b;                // 2. en C `b` est un int ; le compilateur d'origine fait de chacun un pointeur
    a = &value;
    b = &value;
    int check = *b;

    Point p = { 1, 2 }, q = { 1, 2 };
    int same = ( p == q );    // 3. comparer des structures avec ==
    ...
```

```sh
$ v32cc dialect.c -o obj/dialect.asm
dialect.c:10:15: error: not a compile-time constant
dialect.c:18:17: error: invalid dereference of non-pointer (int)
dialect.c:21:20: error: invalid operands to comparison (struct <anonymous> and struct <anonymous>)
v32cc: error: parser finished with errors
$ v32cc --stock-mode dialect.c -o obj/dialect.asm
$ echo $?
0
```

La deuxième déclaration est le piège classique : en C, `int* a, b;` fait de `a` un pointeur et de `b` un `int` ; dans le dialecte d'origine, le préfixe de type s'applique à chaque nom, donc les deux sont des pointeurs. Si vous écrivez pour v32cc, écrivez `int *a, *b;` ou une déclaration par ligne, et la réponse est la même dans les deux cas.

> [!TIP]
> Si vous ne portez pas de code existant, **ignorez le dialecte d'origine**. Écrivez du C. Là où cette série a besoin du dialecte (les en-têtes, un déclarateur), elle le dit.

## Les avertissements

v32cc signale les erreurs probables par des **avertissements**, chacun avec une **sorte**, qui est le nom entre crochets à la fin de la ligne. Un avertissement n'arrête pas la compilation ; c'est vous qui choisissez ce qui est activé, désactivé ou transformé en erreur :

| Option | Effet |
|---|---|
| `-Wall` (ou `-Wextra`) | active cinq sortes d'analyse désactivées par défaut : `unused-variable`, `unused-function`, `uninitialized`, `missing-return`, `tag-as-type` |
| `-Wkind` / `-Wno-kind` | active ou désactive une sorte, par exemple `-Wint-conversion`, `-Wno-long-long` |
| `-w` | fait taire tous les avertissements |
| `--warn-error` | transforme chaque avertissement en erreur (aussi `-Werror`) |
| `--warn-error=kind,kind` | ne transforme en erreurs que ces sortes ; `-kind` dans la liste en retire une, comme dans `--warn-error=all,-long-long` |
| `--list-warnings` | affiche les sortes et celles qui sont désactivées par défaut |

<details>
<summary><code>v32cc --list-warnings</code></summary>

```text
Warning kinds (-Wkind, -Wno-kind, --warn-error=kind):
  long-long            'long long' is a 32-bit word on Vircon32
  bitfield             bit-fields are stored as whole words, their widths are not enforced
  conflicting-types    a declaration disagrees with an earlier one
  constant-range       an integer constant does not fit in a 32-bit word or in 'int'
  implicit-function    a function is called before it is declared
  excess-initializer   more initializers than the object has elements
  return-type          return with or without a value that does not match the function's type
  extra-token          extra tokens at the end of a preprocessor directive
  warning-directive    a #warning directive
  unknown-attribute    an __attribute__ the compiler does not know (it has no effect)
  implicit-int         (off) a function definition without a return type is taken as 'int'
  unused-variable      (off) a local variable that is never used (on with -Wall)
  unused-function      (off) a static function that is never used (on with -Wall)
  uninitialized        (off) a local variable that is read before it is assigned (on with -Wall)
  missing-return       (off) a non-void function that can end without returning a value (on with -Wall)
  build-script         a build script that could not be written, or that exists and was not generated by v32cc
  stock-escape         an escape the stock compiler does not know, read as the character itself (stock dialect)
  ram-size             the globals leave little RAM for the stack, or overlap the C library's heap
  rom-hint             two units give a different #title or #version (the last one is used)
  int-conversion       (off) an implicit conversion between a pointer and an integer (the stock compiler refuses it)
  unused-argument      (off) a function argument that is never used (off by default, as the stock compiler's note is)
```

</details>

[`warnings.c`](examples/ch05-language/warnings.c) est un programme qui **compile**, et qui récolte un avertissement de la plupart des sortes. Il ne porte pas de marqueur `expect-fail`, parce que les avertissements ne l'arrêtent pas :

```sh
$ v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm
warnings.c:6:29: warning: excess elements in array initializer [-Wexcess-initializer]
warnings.c:8:5: warning: argument "unused" is not used [-Wunused-argument]
warnings.c:11:12: warning: 'result' is used uninitialized [-Wuninitialized]
warnings.c:14:5: warning: control reaches the end of non-void function 'sign_of' [-Wmissing-return]
warnings.c:26:10: warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]
warnings.c:27:16: warning: integer constant '5000000000' is too large for a 32-bit word; truncated [-Wconstant-range]
warnings.c:28:20: warning: initialization makes a pointer (int*) from an integer (int) without a cast [-Wint-conversion]
warnings.c:29:18: warning: initialization makes an integer (int) from a pointer (int*) without a cast [-Wint-conversion]
warnings.c:30:24: warning: implicit declaration of function 'later' [-Wimplicit-function]
warnings.c:25:9: warning: variable 'spare' is set but never used [-Wunused-variable]
```

Chaque ligne a la forme `file:line:column: warning: text [-Wkind]`, et la sorte est ce que vous passez à `-Wno-...` ou à `--warn-error=`. Transformer une sorte en erreur et laisser les autres en avertissements :

```sh
$ v32cc --warn-error=long-long -Wall warnings.c -o obj/w2.asm
...
warnings.c:26:10: error: 'long long' is a 32-bit word on Vircon32 [-Werror=long-long]
...
v32cc: error: parser finished with errors
$ echo $?
1
```

Lesquels utiliser :

- **`-Wall` toujours.** Il ne coûte rien et trouve la locale non initialisée, la fonction qui oublie de renvoyer une valeur, et la variable que vous avez laissée traîner. Un programme pour une machine à mots n'a aucune raison d'économiser de la place pour garder une variable inutilisée.
- **`-Wint-conversion` dans le nouveau code.** v32cc accepte un pointeur stocké dans un `int` et l'inverse (le compilateur d'origine refuse les deux), et sur une machine où les deux font un mot, c'est facile à faire par accident. L'avertissement est désactivé par défaut parce que les programmes d'origine le font.
- **`--warn-error=long-long`** si votre code ne doit jamais compter sur 64 bits, et **`--warn-error=implicit-function`** parce qu'un appel à une fonction non déclarée est presque toujours un `#include` manquant ; sans la déclaration, v32cc ne peut pas vérifier les arguments.
- Traitez `constant-range` et `excess-initializer` comme les bogues qu'ils sont.

Le script de compilation se souvient des options données la première fois, donc `./Make.sh` avertit de la même façon. Le [chapitre 17](17-debugging.fr.md) examine les diagnostics plus en détail.

## Les en-têtes d'origine comme API de la console

Il n'y a pas de système d'exploitation entre votre programme et le matériel, ni de bibliothèque à lier. Les **en-têtes d'origine**, fournis avec v32cc exactement tels que les ont les outils officiels, *sont* l'API de la console. Chacun est un simple fichier `.h` qui **contient le corps des fonctions** ; chaque fonction fait quelques lignes d'assembleur en ligne qui lisent ou écrivent les ports d'E/S de la console ([référence de l'assembleur, ports d'E/S](../asmref.fr.md#disposition-des-ports-des-de-vircon32)). Inclure un en-tête n'ajoute que les fonctions que vous appelez, puisque l'édition de liens élimine le reste.

Deux propriétés valent d'être connues avant le tour d'horizon. Les fonctions ne sont **pas** des fonctions de la bibliothèque C : `rand()` et `abs()` sont ce qu'elles sont ici, et rien de standard n'est garanti. Et **un en-tête n'en inclut pas un autre** : `time.h` n'inclut pas `video.h`, incluez donc ce que vous utilisez. Le début habituel d'un programme est :

```c
#include "video.h"      // écran, textures, dessin
#include "time.h"       // end_frame(), compteurs de trames
#include "input.h"      // manette
```

| En-tête | À quoi il sert | Les fonctions que vous utiliserez en premier | Chapitre |
|---|---|---|---|
| `video.h` | le GPU : taille de l'écran, couleurs, textures, régions, dessin, la police du BIOS | `clear_screen`, `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix`, `set_region_hotspot`, `draw_region_at`, `draw_region_zoomed_at`, `draw_region_rotated_at`, `draw_region_rotozoomed_at`, `set_multiply_color`, `set_blending_mode`, `set_drawing_point`, `set_drawing_scale`, `set_drawing_angle`, `make_color_rgb`, `make_color_rgba`, `make_gray`, `get_color_red`..`get_color_alpha`, `print_at`, `print` ; macros `screen_width`, `screen_height`, `color_*`, `blending_*`, `bios_character_width`, `bios_character_height` | [7](07-graphics.fr.md) |
| `input.h` | les manettes | `select_gamepad`, `gamepad_is_connected`, `gamepad_left`, `gamepad_right`, `gamepad_up`, `gamepad_down`, `gamepad_direction`, `gamepad_direction_normalized`, `gamepad_button_a`, `_b`, `_x`, `_y`, `_l`, `_r`, `_start` | [8](08-input.fr.md) |
| `audio.h` | le SPU : 16 canaux, les sons | `select_sound`, `select_channel`, `play_sound`, `play_sound_in_channel`, `assign_channel_sound`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `resume_all_channels`, `stop_all_channels`, `set_channel_volume`, `set_channel_speed`, `set_channel_loop`, `set_channel_position`, `get_channel_state`, `set_global_volume` ; macros `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing` | [9](09-sound.fr.md) |
| `time.h` | le minuteur : la trame, l'horloge | `end_frame`, `sleep`, `get_frame_counter`, `get_cycle_counter`, `get_date`, `get_time`, `translate_date`, `translate_time` ; macros `frames_per_second`, `frame_time` ; structures `date_info`, `time_info` | [6](06-game-loop-and-timing.fr.md) |
| `memcard.h` | la carte mémoire | `card_is_connected`, `card_is_empty`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_read_data`, `card_write_data` ; le type `game_signature` | [13](13-data-tilemaps-and-saves.fr.md) |
| `misc.h` | les fonctions de mémoire et de nombres aléatoires du CPU, et un tas | `memcpy`, `memset`, `memcmp`, `rand`, `srand`, `malloc`, `free`, `calloc`, `realloc`, `exit` | [6](06-game-loop-and-timing.fr.md) (nombres aléatoires), [13](13-data-tilemaps-and-saves.fr.md) |
| `math.h` | mathématiques flottantes et entières | `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `fmod`, `floor`, `ceil`, `round`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log` ; macro `pi`, `INT_MIN`, `INT_MAX` | ce chapitre |
| `string.h` | du texte sur des tableaux de mots | `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`, `itoa`, `ftoa` ; tests de caractères `isdigit`, `isalpha`, `isupper`, `islower`, `isspace`, `isalphanum`, `isxdigit`, `isascii` ; `tolower`, `toupper` | ce chapitre |

Quelques éléments de ce tableau méritent un commentaire.

- **`itoa` et `ftoa` sont la façon d'afficher des nombres**, comme le fait `show.h` : `itoa( value, buffer, 10 )` écrit les chiffres dans un tampon de mots (jusqu'à la base 16 ; elle ne vérifie pas la longueur du tampon), et `ftoa( value, buffer )` écrit jusqu'à cinq décimales et supprime les zéros finaux (`1.41421` pour la racine carrée de 2). `print_at( x, y, text )` dessine du texte dans la police du BIOS, de dix pixels de large et vingt de haut, et un `'\n'` commence une nouvelle ligne. Il n'y a pas de `printf` sans la bibliothèque C ([chapitre 15](15-the-c-library.fr.md)).
- **`malloc` est présent**, dans `misc.h`, sous forme d'un allocateur *first-fit* sur une zone de RAM qui commence à un méga-mot, mais les jeux de cette série ne l'utilisent pas : les tableaux fixes de structures sont plus simples, ne peuvent pas échouer et ne peuvent pas se fragmenter. Il suppose aussi que `NULL` vaut -1.
- **`sleep( frames )` prend des trames**, pas des secondes comme en C standard, et il est bloquant. **`rand()`** renvoie la valeur courante du générateur, un nombre positif de 31 bits ([chapitre 6](06-game-loop-and-timing.fr.md#les-nombres-aléatoires)).
- Les fonctions qui **sélectionnent** (`select_texture`, `select_region`, `select_gamepad`, `select_sound`, `select_channel`) fixent l'état d'un périphérique sur lequel agissent les appels suivants : le GPU, le port de manette et le SPU fonctionnent tous selon le principe « choisir, puis utiliser ». C'est le modèle du matériel et l'habitude des chapitres suivants.
- **Les en-têtes sont la référence** : ils sont courts, commentés et lisibles. Quand le comportement d'une fonction est incertain, lisez `video.h` ou `input.h`, dans `inc/vircon32/` de l'arborescence de v32cc, avant toute autre chose.

> [!NOTE]
> `v32cc --freestanding` empêche v32cc de chercher ces en-têtes, et `--hosted` place les en-têtes de la bibliothèque C devant eux (voir [plus haut](#null-et-les-pointeurs)). Le comportement par défaut, sans l'un ni l'autre, est celui qu'utilise toute cette série.

## Résumé

- **Tout est un mot de 32 bits** : `char`, `short`, `int`, `long`, `long long`, `float`, `double` et les pointeurs. `sizeof` et les adresses comptent des mots ; les chaînes font un mot par caractère ; `memcpy` et `memset` prennent des nombres de mots (et traitent 0 comme 1).
- **`char` ne reboucle jamais** ; `signed char`, `unsigned char` et `short` rebouclent mais occupent tout de même un mot. `long long` fait 32 bits et provoque un avertissement. `>>` sur un `int` est arithmétique (logique en `--stock-mode`).
- **Un seul type flottant.** Les conversions sont des instructions uniques ; chaque instruction prend un cycle ; le coût du C est son nombre d'instructions, surtout des chargements, des stockages et des appels. **La division par zéro et une erreur de domaine dans `math.h` arrêtent le programme** sur l'écran d'erreur du BIOS.
- **`NULL` vaut -1** parce que l'adresse 0 est de la vraie RAM ; un pointeur est vrai quand il n'est pas `NULL` ; les globales mises à zéro ne sont *pas* `NULL`. `--null 0` et `--hosted` utilisent 0.
- **Les structures sont des valeurs** ; un tableau de structures plus un drapeau `active` est la colonne vertébrale d'un jeu ; les initialiseurs désignés et les littéraux composés rendent les tables lisibles.
- **Les données `const` vont en ROM** ; les autres globales initialisées coûtent du code de démarrage ; la RAM vaut zéro au démarrage ; les initialiseurs au niveau du fichier doivent être des constantes.
- **`switch` est une table de sauts** quand il est dense ; une table const est plus simple encore.
- **Le dialecte d'origine est un sous-ensemble** de ce que lit v32cc ; les bizarreries d'origine sont conservées pour la compatibilité, et `--stock-mode` est l'interrupteur.
- **`-Wall` toujours**, `--warn-error=kind` pour ce qui ne doit pas arriver ; lisez `--list-warnings`.
- **Les en-têtes d'origine sont l'API** : `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h`, `string.h`.

Vient ensuite la trame : ce que fait la console 60 fois par seconde, à quoi ressemble une boucle de jeu autour d'elle, et comment mesurer et tenir le temps.

---

← [4. La chaîne de compilation](04-the-build-pipeline.fr.md) · [Index](README.fr.md) · [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) →

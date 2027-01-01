[English](13-data-tilemaps-and-saves.md) | [Español](13-data-tilemaps-and-saves.es.md) | **Français**

# 13. Données, cartes de tuiles et carte mémoire

Un jeu, c'est du code et des **données**, et sur Vircon32 la différence entre les deux compte davantage que sur un PC : la cartouche est une mémoire en lecture seule qui contient les deux, la RAM est petite et remise à zéro à la mise sous tension, et rien ne survit à un redémarrage sauf ce que vous mettez sur la **carte mémoire**. Ce chapitre traite des données. Il commence par *où* vit chaque type de donnée et comment le savoir (`const`, `embedded`, `static`, une simple variable globale), passe aux **tables** comme manière d'écrire un jeu (animation, courbes, niveaux, texte), explique `embedded` et `#embed` exactement tels que v32cc les définit, construit une **carte de tuiles** dans quatre formats de stockage derrière une seule fonction (avec des attributs, la collision par consultation de table et le dessin des seules colonnes visibles), et se termine par la carte mémoire en profondeur : le matériel, les deux façons de l'utiliser (`memcard.h` et les fichiers de la bibliothèque C), et comment **concevoir un format de sauvegarde** qui survive aux nouvelles versions, aux dégâts, à plusieurs emplacements, à une carte absente et à la carte d'un autre jeu.

Le [chapitre 5](05-c-on-vircon32.fr.md#const-la-rom-et-lemplacement-des-données) a présenté la ROM et la RAM, et le [chapitre 11](11-tutorial-snake.fr.md#étape-4--la-carte-mémoire) a construit une table des meilleurs scores sur la carte avec une signature, une version et une somme de contrôle. Ce chapitre s'appuie sur les deux sans les répéter : si vous n'avez pas lu la [section sur la carte](11-tutorial-snake.fr.md#étape-4--la-carte-mémoire) du chapitre Snake, lisez-la d'abord, car les six états d'une carte et l'ordre des vérifications sont utilisés ici sans être réexpliqués. Le [chapitre 12](12-tutorial-scroller.fr.md) dessine sa carte à partir de simples tableaux de chaînes ; ce chapitre montre ce qu'une carte peut être d'autre et ce que coûte chaque choix. Les programmes se trouvent dans [`examples/ch13-data/`](examples/ch13-data/README.fr.md).

**Ce qui a été exécuté.** Chaque programme de ce chapitre a été compilé avec v32cc `20270101-release`, assemblé avec v32as `20270101-release`, empaqueté avec le `packrom` officiel, et exécuté sans affichage sur v32sim `20270101-release` avec des entrées de manette scriptées (`--input`), un fichier de carte mémoire (`-M`) et des captures d'écran ; les captures et les chiffres ci-dessous proviennent de ces exécutions, et les commandes se trouvent dans [Compilez et lancez](#compilez-et-lancez).

## Sommaire

- [Où vivent les données](#où-vivent-les-données)
  - [Les différents types, côte à côte](#les-différents-types-côte-à-côte)
  - [Une table de pointeurs n'est pas automatiquement en ROM](#une-table-de-pointeurs-nest-pas-automatiquement-en-rom)
  - [Savoir où se trouve un objet](#savoir-où-se-trouve-un-objet)
- [Tables de données](#tables-de-données)
  - [Pourquoi des tables](#pourquoi-des-tables)
  - [Tables de correspondance : et pourquoi pas pour le sinus](#tables-de-correspondance--et-pourquoi-pas-pour-le-sinus)
  - [Animation, courbes et niveaux sous forme de données](#animation-courbes-et-niveaux-sous-forme-de-données)
  - [Concevoir une table](#concevoir-une-table)
- [embedded et #embed](#embedded-et-embed)
  - [embedded : un fichier sous forme de mots](#embedded--un-fichier-sous-forme-de-mots)
  - [#embed : un fichier sous forme de liste d'octets](#embed--un-fichier-sous-forme-de-liste-doctets)
  - [Lequel choisir, et où le fichier est cherché](#lequel-choisir-et-où-le-fichier-est-cherché)
- [Les cartes de tuiles sous forme de données](#les-cartes-de-tuiles-sous-forme-de-données)
  - [Une carte depuis un éditeur : `#tilemap`](#une-carte-depuis-un-éditeur--tilemap)
  - [Quatre formats et ce qu'ils coûtent](#quatre-formats-et-ce-quils-coûtent)
  - [Convertir une carte à la compilation](#convertir-une-carte-à-la-compilation)
  - [Une seule fonction devant tous](#une-seule-fonction-devant-tous)
  - [Attributs de tuiles et collision](#attributs-de-tuiles-et-collision)
  - [Ne dessiner que ce qui est visible](#ne-dessiner-que-ce-qui-est-visible)
  - [La ROM pour la carte, la RAM pour ce qui change](#la-rom-pour-la-carte-la-ram-pour-ce-qui-change)
  - [Les quatre formats, à l'exécution](#les-quatre-formats-à-lexécution)
- [La carte mémoire en profondeur](#la-carte-mémoire-en-profondeur)
  - [Le matériel](#le-matériel)
  - [Deux façons d'utiliser la carte](#deux-façons-dutiliser-la-carte)
  - [Concevoir un format de sauvegarde](#concevoir-un-format-de-sauvegarde)
  - [Des emplacements qui échouent seuls](#des-emplacements-qui-échouent-seuls)
  - [Versions et migration](#versions-et-migration)
  - [Le programme](#le-programme)
  - [Le même travail avec des fichiers](#le-même-travail-avec-des-fichiers)
  - [Pas de carte, la carte d'un autre jeu](#pas-de-carte-la-carte-dun-autre-jeu)
  - [Tester sans console](#tester-sans-console)
- [Erreurs courantes](#erreurs-courantes)
- [Compilez et lancez](#compilez-et-lancez)
- [Aide-mémoire](#aide-mémoire)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Où vivent les données

La machine a quatre pages de mémoire ([carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)). Deux comptent pour les données : la page de la **cartouche** à `0x20000000`, en lecture seule, qui contient le programme *et* toutes les constantes, et la page de **RAM** à 0, en lecture/écriture, 4M mots, remise à zéro à la mise sous tension, qui contient les variables globales, la pile et le tas. La carte mémoire est un troisième lieu pour les données, avec ses propres règles, traité [plus bas](#la-carte-mémoire-en-profondeur).

```mermaid
flowchart LR
    subgraph rom ["Page de la cartouche 0x20000000 : lecture seule"]
        code["code"]
        consts["tables const, chaînes littérales"]
        emb["fichiers embedded"]
    end
    subgraph ram ["Page de RAM 0 : lecture/écriture, 4M mots"]
        globals["globales et locales static : à partir du mot 1"]
        heap["le tas de malloc : à partir de 1M mots"]
        stack["la pile : de 0x3FFFFF vers le bas"]
    end
    subgraph card ["Page de la carte mémoire 0x30000000 : lecture/écriture, 256k mots, peut être absente"]
        sig["signature, puis vos données"]
    end
    rom -. "lu sur place : rien n'est copié" .-> ram
    ram -. "card_read_data / card_write_data" .-> card
```

Rien n'est copié de la ROM vers la RAM au démarrage. Une table `const` est lue *dans la cartouche*, par le même `mov R0, [address]` que celui qui lit la RAM, elle ne coûte donc ni RAM ni temps de démarrage. Tout ce que le programme modifie doit être en RAM, et la RAM n'a pas d'autre valeur initiale que zéro : la console l'efface entièrement à la mise sous tension, donc une variable globale avec un initialiseur non nul est **initialisée par du code** qui s'exécute avant `main` (le chapitre 5 montre les instructions). Ce seul fait explique l'essentiel de cette section.

### Les différents types, côte à côte

| Déclaration | Où | Coût | Modifiable |
|---|---|---|---|
| `const int t[ 4 ] = { 1, 2, 3, 4 };` | ROM | 4 mots de ROM | non : une affectation est une erreur de compilation |
| `static const int t[ 4 ] = ...;` | ROM | la même chose, et privée au fichier | non |
| `const char* const names[ 2 ] = { "ab", "cd" };` | ROM : le tableau *et* les chaînes | 2 pointeurs + les caractères | non |
| `embedded int blob[] = "file.bin";` | ROM | la taille du fichier en mots, rien d'autre | **non** par conception, mais le compilateur ne vous en empêche pas (voir plus bas) |
| `int t[ 4 ] = { 1, 2, 3, 4 };` | RAM | 4 mots de RAM **et** environ 8 mots de code de démarrage | oui |
| `int t[ 100 ];` | RAM | 100 mots de RAM, pas de code | oui |
| `static int calls;` dans une fonction | RAM, comme une globale | 1 mot de RAM | oui |
| une locale `int x;` | la pile | rien de permanent | oui |
| `malloc( n )` | RAM, le tas | `n` mots tant qu'il vit, plus un en-tête | oui |

Celle à regarder est la cinquième ligne. `int t[ 4 ] = { 1, 2, 3, 4 };` *fonctionne* mais coûte de la ROM pour le code qui stocke les quatre valeurs au démarrage, et de la RAM pour les quatre mots ; en `const`, elle coûte les quatre mots de ROM et rien d'autre. **Si une table n'est jamais modifiée, déclarez-la `const`.**

### Une table de pointeurs n'est pas automatiquement en ROM

C'est l'erreur qui vaut le plus la peine d'être connue. Voici deux tableaux de chaînes (tirés de [`where.c`](examples/ch13-data/where.c)) :

```c
const char* const  names[ 2 ]         = { "ONE", "TWO" };    // ROM
const char*        names_in_ram[ 2 ]  = { "ONE", "TWO" };    // le tableau est en RAM
```

Ils se ressemblent et ne sont pas pareils. Dans `names_in_ram`, les *caractères* sont `const` (c'est ce que dit le premier `const` : `const char*` signifie « pointeur vers const char ») mais **le tableau de pointeurs ne l'est pas** : vous avez parfaitement le droit d'écrire `names_in_ram[ 0 ] = "THREE"`. Le tableau est donc une variable en RAM et v32cc le remplit avec du code de démarrage. L'assembleur généré le montre :

```asm
__global_scope_initialization:
  mov R0, __literal_string_0
  mov [global_names2], R0
  mov R0, __literal_string_1
  mov [%eval(global_names2+1)], R0
```

alors que `names`, celui qui a le second `const`, est une simple liste d'adresses dans la section en lecture seule :

```asm
__const_names:
  pointer __literal_string_0
  pointer __literal_string_1
```

La règle pour une table de chaînes, de structures qui contiennent des pointeurs ou de pointeurs de fonction : mettez `const` **après** le `*` aussi (`const char* const`, `void ( * const handlers[] )( void )`), afin que le *tableau* soit constant.

### Savoir où se trouve un objet

Trois façons, de la moins coûteuse à la plus coûteuse :

1. **L'adresse.** Les adresses de ROM commencent par `0x2`, les adresses de RAM sont inférieures à `0x400000`. [`where.c`](examples/ch13-data/where.c) affiche l'adresse d'un objet de chaque type :

   ![L'écran de where.c : les tableaux const, la chaîne et le fichier embedded sont à 0x2000.... ; les globales de 0x505 à 0x510 ; une locale à 0x3FFFED ; un bloc malloc à 0x2FFFFC](images/ch13-where.png)

   Le groupe du haut, `sine_like`, `path`, `names`, `names[ 0 ]` (l'adresse de la chaîne littérale elle-même) et le blob `embedded`, sont tous en `0x2000....` : la cartouche. Le groupe du bas est en RAM : les globales et la locale `static` à partir de `0x505` (les 1 280 premiers mots, en dessous, sont le tampon de texte de `show.h`), la locale sur la pile à `0x3FFFED`, juste sous le sommet de la RAM, et un bloc du `malloc` d'origine à `0x2FFFFC`, dans la zone de l'allocateur d'origine (de 1M à 3M mots ; le [chapitre 15](15-the-c-library.fr.md) traite de l'allocateur de la bibliothèque hébergée).
2. **`--print-kept`** liste ce que l'édition de liens a conservé avec sa taille : des lignes `V` pour les variables (RAM : nom, adresse, mots) et des lignes `R` pour les données en lecture seule. `v32cc tilemap.c -o x.asm --print-kept` est la façon dont les tailles de ce chapitre ont été relevées.
3. **L'assembleur.** Les données en ROM sont sous `; read-only data` sous forme d'`integer`, `pointer`, `string` et `datafile` ; les variables en RAM ne sont que des adresses définies par `%define`, sans aucune donnée.

> [!NOTE]
> v32cc supprime ce que rien n'utilise : une table `const` que le programme ne lit jamais n'est pas dans la cartouche, même si elle se trouve dans un en-tête que vous incluez. C'est pourquoi `maps.h` ci-dessous peut inclure les quatre formats de carte et que chaque compilation n'en garde qu'un.

## Tables de données

### Pourquoi des tables

Une **table**, ce sont des données qui remplacent une suite d'instructions `if` ou un calcul. Sur cette machine, les tables sont la façon naturelle d'écrire un jeu, pour trois raisons. Elles sont **peu coûteuses** : une table `const` coûte ses mots de ROM et une lecture coûte une instruction. Elles **séparent la conception du code** : la vitesse du niveau 2 est un nombre dans une table, pas une ligne dans une fonction, et un game designer, ou vous dans un mois, la modifie sans toucher à la logique. Et elles sont **vérifiables** : `sizeof table / sizeof table[ 0 ]` donne la longueur, un initialiseur désigné `[ TILE_COIN ] = ...` lie une ligne à sa signification, et une ligne manquante se voit.

Les types de tables qu'utilise un jeu :

| Type | Exemple | Où dans cette série |
|---|---|---|
| **Table de correspondance** | une valeur précalculée pour chaque entrée : les points de chaque type d'ennemi, une courbe, `tile_flags[ tile ]` | ci-dessous et [attributs de tuiles](#attributs-de-tuiles-et-collision) |
| **Table de régions** | les rectangles d'une planche de sprites | [chapitre 7](07-graphics.fr.md#une-table-de-régions-pour-une-planche-de-sprites) |
| **Table d'animation** | quelle image, et pendant combien de tics | ci-dessous |
| **Données de niveau** | la carte, les vagues d'ennemis, la vitesse | [cartes de tuiles](#les-cartes-de-tuiles-sous-forme-de-données) et [chapitre 12](12-tutorial-scroller.fr.md) |
| **Table de chaînes** | tous les messages, les noms des éléments du menu | [`const char* const`](#une-table-de-pointeurs-nest-pas-automatiquement-en-rom) |
| **Table de répartition** | une fonction par état ou par touche | [chapitre 6](06-game-loop-and-timing.fr.md#avec-une-table-de-fonctions) |

### Tables de correspondance : et pourquoi pas pour le sinus

Sur un PC, la table de correspondance classique est la table des sinus, parce que `sin` est lent. **Sur Vircon32, ce n'est pas le cas** : le processeur a `SIN`, `ACOS`, `ATAN2`, `SQRT` et `POW` sous forme d'instructions uniques ([jeu d'instructions](../asmref.fr.md#sin)), et le `sin()` d'origine de `math.h` se résume à quelques instructions autour de `sin R0`. Une table des sinus coûterait de la ROM et une lecture en mémoire pour remplacer une seule instruction. Sur cette machine, les tables servent à ce que le processeur n'a *pas* : une courbe qui n'est pas un sinus (un ralentissement en fin de mouvement, un arc de saut réglé à la main par un game designer), une correspondance sans formule (la couleur de chaque type de tuile, le score de chaque ennemi), une suite de points de passage. Pensez à vous demander « quelle est l'instruction pour ça ? » avant de construire une table pour éviter un calcul.

### Animation, courbes et niveaux sous forme de données

[`tables.c`](examples/ch13-data/tables.c) contient trois tables. Les deux premières animent une pièce :

```c
// une étape de la rotation : la largeur de la pièce, en fraction de sa pleine largeur, et pendant combien de trames
typedef struct
{
    float width;
    int   frames;
} SpinStep;

const SpinStep spin[ 7 ] =
{
    { 1.00, 8 }, { 0.70, 3 }, { 0.40, 3 }, { 0.10, 4 },
    { 0.40, 3 }, { 0.70, 3 }, { 1.00, 8 }
};

// la hauteur de la pièce au-dessus de sa position de repos à chaque trame d'un saut : rapide au début, plus lente près du sommet
const int bounce[ 12 ] = { 0, 15, 28, 39, 48, 55, 60, 63, 64, 64, 63, 60 };
```

L'animation, c'est la table `spin` : la largeur de la pièce et pendant combien de trames, un tour complet en sept lignes. Rien dans le code ne connaît ces nombres. Les fonctions qui la lisent sont petites, et elles constituent toute la logique :

```c
// dans quelle étape de la rotation se trouve la pièce à la trame `frame` de l'animation, trouvée en parcourant la table
int spin_step_at( int frame )
{
    int total = 0;

    for( int i = 0; i < SPIN_STEPS; i++ )
        total += spin[ i ].frames;
    frame %= total;

    for( int i = 0; i < SPIN_STEPS; i++ )
    {
        if( frame < spin[ i ].frames )
            return i;
        frame -= spin[ i ].frames;
    }
    return 0;
}
```

La troisième table est la conception du jeu, une **table de structures** construite avec des initialiseurs désignés :

```c
typedef struct
{
    const char* name;
    float       scroll_speed;
    int         columns;
} LevelInfo;

const LevelInfo levels[ 3 ] =
{
    { .name = "SECTOR 1", .scroll_speed = 1.5, .columns = 100 },
    { .name = "SECTOR 2", .scroll_speed = 2.0, .columns = 100 },
    { .name = "SECTOR 3", .scroll_speed = 2.5, .columns = 140 }
};

#define LEVEL_COUNT  ( sizeof( levels ) / sizeof( levels[ 0 ] ) )
```

`sizeof` compte en mots, donc la macro de longueur est juste sur cette machine sans aucune conversion. Le programme montre la pièce qui tourne et rebondit et permet de choisir un niveau avec LEFT et RIGHT ; la capture est prise après un RIGHT (SECTOR 2), avec la pièce au milieu de sa rotation :

![L'écran de tables.c : SECTOR 2, COLUMNS 100, SPEED 2, et une pièce qui tourne](images/ch13-tables.png)

(La pièce est placée par son point d'ancrage, que `define_region` prend comme un point *de la texture*, pas de la région : `180, 20` est le milieu de la tuile dont le coin supérieur gauche est en `160, 0`. La première version de ce programme donnait `20, 20` et dessinait la pièce 160 pixels à droite de l'endroit demandé, et c'est ainsi que cette règle a été vérifiée.)

### Concevoir une table

- **Indexez par un `enum`.** `[ TILE_GRASS ] = TF_SOLID` indique ce qu'est la ligne ; ajouter une tuile au milieu de l'enum sans ligne correspondante donne un trou visible (un emplacement non initialisé vaut zéro), pas une table décalée.
- **Une seule table de structures, pas plusieurs tableaux parallèles.** `levels[ n ].name` et `levels[ n ].scroll_speed` restent ensemble quand vous insérez un niveau.
- **Calculez la longueur** avec `sizeof` ; n'écrivez jamais le 3 deux fois.
- **`const`, y compris le second `const` pour les pointeurs.**
- **Gardez une table triée ou indexée par clé si vous y faites des recherches.** Une table parcourue linéairement, comme dans `spin_step_at`, convient pour sept lignes et pas pour sept cents.

## embedded et #embed

Une texture ou un son est un fichier que les outils de compilation convertissent et que `packrom` place dans la cartouche, dans sa propre zone ([chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche)) : le GPU et le SPU le lisent, le processeur ne le peut pas. **Vos propres fichiers de données** (un niveau, une table produite par un outil, un script, une police) doivent être lus par le processeur, et ils vont **dans la ROM du programme**. v32cc a deux façons de le faire, et elles diffèrent sur un point : de quoi est fait un élément du tableau.

### embedded : un fichier sous forme de mots

```c
embedded int level_flat[] = "assets/level.bin";
```

`embedded` est la déclaration du compilateur d'origine, conservée par v32cc. Le tableau est rempli avec le **contenu du fichier, lu comme des mots de 32 bits en petit-boutiste (little-endian)** : les octets 0 à 3 forment l'élément 0, et ainsi de suite. Dans l'assembleur, cela tient en une ligne, et c'est l'*assembleur* qui lit le fichier :

```asm
__embedded_level_flat:
  datafile "../assets/level.bin"
```

donc un fichier de 3 600 octets fait 900 mots de ROM, le tableau a 900 éléments, et `sizeof( level_flat )` vaut 900. Les règles, chacune vérifiée avec le compilateur :

| Règle | Détail |
|---|---|
| Le type des éléments | un tableau dont les éléments font un mot : `int`, `float`, `char`, un pointeur, `unsigned`. Une structure d'un mot passe ; tout ce qui est plus gros donne `an embedded variable must be an array of one-word elements (int, float, ...)` |
| La longueur | omettez-la (`level_flat[]`) et c'est le nombre de mots du fichier. Donnez-en une **plus grande** et le reste est rempli de zéros. Donnez-en une **plus petite** et c'est une erreur : `embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` |
| La taille du fichier | comptée comme `( bytes + 3 ) / 4` mots, et la référence de l'assembleur dit qu'un `datafile` doit être un **multiple de 4 octets** : écrivez vos fichiers ainsi (`struct.pack( "<i", ... )` le fait) |
| Un fichier vide | une erreur : `is empty` |
| Un fichier manquant | une erreur qui nomme chaque endroit examiné : `cannot open embedded file "nothere.bin" (searched '.', ...)` |
| Déclarations | au niveau du fichier, ou à l'intérieur d'une fonction (l'objet reste un exemplaire unique en ROM, avec un nom unique) ; `static embedded` est privé au fichier ; `embedded int[ 6 ] a = "f";` (la syntaxe de déclarateur d'origine) fonctionne aussi |
| **Lecture seule** | l'objet est en ROM, mais il n'est **pas** qualifié `const`, donc `level_flat[ 0 ] = 1;` compile sans avertissement, même avec `-Wall`, et provoque une erreur `InvalidMemoryWrite` à l'exécution ([erreurs du processeur](../asmref.fr.md#codes-derreur-du-cpu)). Écrivez `const embedded int level_flat[] = ...;` et la même ligne devient une erreur de compilation : `assignment to const-qualified object` |
| Inutilisé | absent de la cartouche, comme toute donnée non référencée |

Le fichier généré ressemble tout simplement au fichier lui-même : [`maptool.py`](examples/ch13-data/maptool.py) écrit `level.bin` avec `struct.pack( "<i", tile )` pour chaque tuile de la carte, 900 mots.

> [!TIP]
> Écrivez toujours `const embedded`. Le langage n'a pas de `const` dans la déclaration d'origine, mais v32cc l'accepte, et transformer une erreur sur la console *du joueur* en erreur lors de *votre* compilation, c'est tout l'intérêt de `const`.

### #embed : un fichier sous forme de liste d'octets

```c
const char text[] =
{
#embed "assets/level.txt"
};
```

`#embed` est la directive de préprocesseur de C23, et v32cc l'implémente comme le dit la norme : elle est remplacée par les **octets du fichier sous forme de liste d'entiers séparés par des virgules**, un nombre par octet (`-E` montre `46,46,35,35,10,...`). Chaque élément de `text[]` est donc un *caractère*, comme l'est une chaîne C sur cette machine, un caractère par mot, et un fichier texte de 909 octets donne un tableau de 909 mots. La directive accepte les paramètres de la norme, qui fonctionnent tous :

| Paramètre | Effet |
|---|---|
| `limit( N )` | au plus les N premiers octets |
| `prefix( tokens )` | lexèmes placés avant la liste, s'il y en a une |
| `suffix( tokens )` | lexèmes placés après elle, s'il y en a une |
| `if_empty( tokens )` | ce qu'il faut mettre à la place si le fichier est vide (ou avec `limit( 0 )`) |

```c
// les quatre premiers octets du fichier texte, avec un 0 ajouté : le texte des quatre premières tuiles sous forme de chaîne C
const char first_four[] =
{
#embed "assets/level.txt" limit( 4 ) suffix( , 0 )
};
```

Comme c'est une directive de préprocesseur, `#embed` peut se trouver partout où une liste de nombres le peut : dans un tableau de `char`, d'`int`, de `float`, dans l'initialiseur d'une structure. `#embed < file >` avec des chevrons ne cherche que dans les répertoires `-I`. Un paramètre inconnu, ou un fichier manquant, est une erreur fatale.

[`embed.c`](examples/ch13-data/embed.c) inclut **deux fois le même niveau**, `level.bin` avec `embedded` (900 mots, un numéro de tuile chacun) et `level.txt` avec `#embed` (909 mots : 100 caractères et un saut de ligne pour chacune des 9 lignes), et vérifie qu'ils concordent tuile par tuile :

![L'écran de embed.c : 900 mots dans flat[], 909 mots dans text[], 0 tuile différente, les quatre premiers caractères ...., et les 30 premières colonnes de la ligne 7](images/ch13-embed.png)

### Lequel choisir, et où le fichier est cherché

| Vous avez | Utilisez | Parce que |
|---|---|---|
| un fichier binaire de mots de 32 bits (une table, une carte, une police produite par un outil) | `embedded` | un mot par élément, pas de texte entre les deux ; c'est l'assembleur qui le lit, donc la compilation reste rapide |
| un fichier texte (une carte dessinée dans un éditeur de texte, un script, une liste de messages) | `#embed` | un élément par caractère, ce qu'est une chaîne ici ; il peut aussi avoir un `prefix` et un `suffix` pour former une chaîne |
| un fichier d'**octets** que vous voulez à raison d'un par élément | `#embed` | `embedded` regrouperait quatre octets dans chaque mot |
| un fichier que vous voulez regrouper à quatre octets par mot, pour économiser de la ROM | `embedded`, et décompactez avec des décalages | une table de valeurs sur 8 bits fait le quart de la taille, au prix d'un peu de code pour la lire |

Les deux sont cherchés, écrits et enregistrés de la même façon :

- **Où il est cherché.** Un nom entre guillemets est cherché à côté du fichier qui contient la déclaration ou la directive, puis dans chaque répertoire `-I`, puis dans le répertoire courant ; un chemin absolu est utilisé tel quel. L'erreur liste chaque endroit essayé. (`embedded` est cherché exactement comme `#embed "..."`.)
- **Quand il est lu.** `#embed` est lu *à la compilation*, dans le programme. Un fichier `embedded` n'est que *nommé* à la compilation (sa taille est lue, pour dimensionner le tableau) et il est **lu par l'assembleur**. L'assembleur généré indique où, et `--embed-paths=` choisit comment le chemin est écrit : `auto` (par défaut : relatif au dossier du fichier de sortie quand c'est possible, c'est pourquoi `obj/tilemap.asm` indique `../assets/level.bin`), `absolute`, `relative` (au répertoire courant) ou `name` (tel qu'écrit dans le source).
- **Avec la compilation séparée** ([chapitre 14](14-multi-file-projects.fr.md)), le chemin est enregistré dans le fichier objet et lu à l'*édition de liens* : liez depuis le même dossier, ou compilez avec `--embed-paths=absolute`.
- **Dépendances.** `-MD` et `-MMD` listent les fichiers inclus, de sorte qu'un Makefile recompile quand `level.bin` change.
- **Le dialecte d'origine.** `embedded` est la déclaration du compilateur d'origine et fonctionne en `--stock-mode` ([chapitre 16](16-replacing-the-stock-compiler.fr.md)) ; dans ce mode, le chemin est écrit relativement au répertoire courant, là où l'assembleur d'origine cherche. `#embed` est un ajout.

## Les cartes de tuiles sous forme de données

Une carte de tuiles est une grille de petits nombres, chacun indiquant quelle tuile se trouve dans cette case. C'est la façon la moins coûteuse de faire un grand niveau : l'image fait 40 x 40 tuiles tirées d'une poignée de régions, et le *niveau* fait quelques centaines de mots. Le [chapitre 12](12-tutorial-scroller.fr.md) écrit sa carte sous forme de tableau de chaînes ; cette section examine ce qu'une carte peut être d'autre.

**Pour mettre dans un jeu une carte dessinée dans un éditeur de cartes, utilisez [`#tilemap`](#une-carte-depuis-un-éditeur--tilemap)** : c'est le chemin direct. Les formats qui suivent concernent la façon de *stocker* une carte, ce qui compte quand la carte est produite par votre propre outil ou script, ou quand sa taille en ROM compte.

### Une carte depuis un éditeur : `#tilemap`

Un fichier `.tmx` est le fichier de carte de [Tiled](https://www.mapeditor.org) ; il peut aussi être dessiné avec l'éditeur de cartes de tuiles de l'[IDE de v32emu](../v32emu-ide.fr.md). Une ligne par couche le fait entrer dans le programme, sans étape de conversion (nécessite v32cc `20261224-dev` ou plus récent). [`tiled.c`](examples/ch13-data/tiled.c) est un exemple d'un seul écran sur [`assets/level.tmx`](examples/ch13-data/assets/level.tmx), 16 x 9 tuiles en deux couches, `Sky` (des nuages, seulement dessinés) et `Walls` (dessinée et solide) :

```c
#texture TEX_TILES "assets/tiled_tiles.png"     // 9 pictures in a row; picture 0 is clear
#tilemap SKY   "assets/level.tmx" "Sky"         // SKY[ y ][ x ], SKY_WIDTH, SKY_HEIGHT, ...
#tilemap WALLS "assets/level.tmx" "Walls"       // WALLS[ y ][ x ], WALLS_WIDTH, ...
```

Chaque ligne crée un tableau `static const int` en ROM, indexé par `[ y ][ x ]` avec la ligne du haut en premier, et quatre constantes à son nom : `WALLS_WIDTH` et `WALLS_HEIGHT` (la taille en tuiles), `WALLS_TILE_WIDTH` et `WALLS_TILE_HEIGHT` (une tuile en pixels). Sans nom de couche, c'est la première couche de tuiles de la carte qui est lue. Le `.tmx` est cherché comme le fichier d'un `#texture`, d'abord à côté du fichier qui contient la ligne, et `-MD` le liste, de sorte qu'un Makefile recompile quand la carte change. Un tableau que rien ne lit n'est pas stocké. `#tilemap` ne lit que les numéros : l'image des tuiles reste votre `#texture` et vos régions.

**Les numéros, et pourquoi l'image 0 est vide.** Le numéro d'une tuile est sa place dans le jeu de tuiles, comptée à partir de 0, les mêmes numéros que ceux qu'écrit `tiled2vircon`. Une case vide de la carte vaut **aussi 0**. Laissez donc vide la première tuile de l'image : 0 signifie alors toujours « rien ici », et les tuiles dessinées sont 1, 2, 3 et ainsi de suite. `tiled_tiles.png` reprend les tuiles de `tiles.png` décalées d'une place vers la droite (suivies d'un nuage et du joueur), de sorte que la tuile 1 est l'herbe et la 3 la roche, et `tiled.c` utilise le numéro de tuile comme numéro de région. Le début du fichier montre l'autre face de la chose : dans un `.tmx` les numéros valent un de plus (`firstgid="1"`), et `#tilemap` le retire.

```xml
<map version="1.10" orientation="orthogonal" renderorder="right-down" width="16" height="9" tilewidth="40" tileheight="40" infinite="0" nextlayerid="3" nextobjectid="1">
 <tileset firstgid="1" name="tiled_tiles" tilewidth="40" tileheight="40" tilecount="9" columns="9">
  <image source="tiled_tiles.png" width="360" height="40"/>
 </tileset>
 <layer id="1" name="Sky" width="16" height="9">
  <data encoding="csv">
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,8,8,0,0,0,0,0,0,0,0,0,8,8,0,
```

Le nuage, tuile 7, s'écrit donc `8` dans le fichier.

**La collision avec la seconde couche.** Le ciel est dessiné puis ignoré ; seule `WALLS` est consultée, et toute tuile qui s'y trouve est solide :

```c
// is the pixel inside a wall? Left and right of the map are solid, above and below it are not.
int solid( int x, int y )
{
    if( x < 0 || x >= WALLS_WIDTH * TILE_W )
        return 1;
    if( y < 0 || y >= WALLS_HEIGHT * TILE_H )
        return 0;
    return WALLS[ y / TILE_H ][ x / TILE_W ] != 0;
}
```

Le joueur est plus petit qu'une tuile, donc `blocked()` interroge `solid()` sur les quatre coins de sa boîte, et le joueur avance d'un pixel à la fois jusqu'à ce que le suivant soit bloqué. Le dessin parcourt les deux couches, le ciel d'abord, en sautant les zéros :

```c
            if( SKY[ row ][ col ] )             // 0: nothing to draw
            {
                select_region( SKY[ row ][ col ] );
                draw_region_at( col * TILE_W, row * TILE_H );
            }
```

![L'écran de tiled.c : deux couches d'une carte de 16 x 9, des nuages et des plates-formes de roche au-dessus d'un sol herbeux, le joueur debout sur une plate-forme](images/ch13-tiled.png)

Pour une carte plus large que l'écran, ajoutez une caméra et ne dessinez que les [colonnes visibles](#ne-dessiner-que-ce-qui-est-visible) ; pour des tuiles qui agissent différemment, indexez une [table d'attributs](#attributs-de-tuiles-et-collision) avec le numéro de tuile. Les deux fonctionnent sur `WALLS[ row ][ col ]` tel quel.

**Quand cela échoue.** Un fichier ou une couche absents, un second `#tilemap` du même nom pour autre chose, une carte infinie et la compression Zstandard sont des erreurs de compilation ; une tuile retournée ou pivotée garde son numéro, perd le retournement et provoque un avertissement. Les données d'une couche peuvent être en CSV, XML ou Base64 (brut, zlib ou gzip).

```text
tiled.c:1:12: error: #tilemap file "assets/nomap.tmx" not found (looked in '.', ...)
tiled.c:1:12: error: #tilemap: ".../assets/level.tmx" has no layer "walls"; it has "Sky", "Walls"
tiled.c:2:10: error: #tilemap: 'M' is already another file or layer
tiled.c:1:12: error: #tilemap: the map is infinite: turn off Infinite in Tiled's map properties
tiled.c:1:12: error: #tilemap: layer "Sky" is compressed with zstd: set Tile Layer Format to CSV in Tiled's map properties
tiled.c:1:12: warning: #tilemap "assets/level.tmx": flip marks dropped; 1 tiles [-Wrom-hint]
```

**La méthode d'origine.** Le compilateur d'origine ne connaît pas `#tilemap`. L'outil officiel `tiled2vircon` convertit la carte en un fichier `.vmap` par couche, au nom de la couche, qu'`embedded` intègre ([plus bas](#embedded--un-fichier-sous-forme-de-mots)) :

```sh
$ tiled2vircon assets/level.tmx -o obj          # obj/Sky.vmap and obj/Walls.vmap; obj must exist
```

```c
embedded int[ 9 ][ 16 ] walls = "obj/Walls.vmap";      // walls[ y ][ x ], the same numbers as WALLS
```

C'est une étape de compilation de plus, et les tailles sont écrites par vous. Les deux méthodes ont donné les mêmes 144 numéros pour chaque couche de cette carte. `MEDIAtoVIRCON assets/level.tmx -o obj` écrit les mêmes fichiers `.vmap`.

**Un `.vmap` dans `#tilemap`.** `#tilemap` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande v32cc `20261229-dev` ou plus récent) : `#tilemap WALLS "obj/Walls.vmap" 16 9`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `WALLS_WIDTH` et `WALLS_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

### Quatre formats et ce qu'ils coûtent

La carte de test est [`assets/level.txt`](examples/ch13-data/assets/level.txt) : 100 colonnes sur 9 lignes de tuiles de 40 pixels, donc 4 000 pixels de large et exactement la hauteur de l'écran (la même taille que celle du scroller) :

```text
....................................................................................................
....................................................................................................
.....................................................................................oo......oo.....
.........o.................o.....................................oo.................RRRR....RRRR....
........RRR...............RRR.................RRRR..RR.oo.......RRRR................................
........................................oo...==============...............................^.........
...ooo........^..oo...........^..o...========##############.........^...^..oo....===================
======================..=============######################...=================..###################
######################~~###################################~~~#################~~###################
```

`.` est vide, `=` de l'herbe, `#` de la terre, `R` un rocher, `^` des pics, `o` une pièce, `~` de l'eau : sept types, numérotés de 0 à 6 dans cet ordre (`enum Tile`).

| Format | Comment il est stocké | Mots de ROM (cette carte) | Lire une tuile | Idéal pour |
|---|---|---|---|---|
| **Lignes de chaînes** | `const char* const rows[ 9 ] = { "....", ... }` | 918 (900 caractères, 9 terminateurs, 9 pointeurs) | `rows[ r ][ c ]` est un caractère ; convertissez-le en nombre en cherchant parmi les 7 caractères de tuiles | la lisibilité : on voit le niveau dans le source ; l'édition à la main |
| **Mots à plat** | un mot par tuile, ligne par ligne, dans un fichier inclus avec `embedded` | 900 | `flat[ r * W + c ]` : une multiplication, une addition, une lecture | un niveau produit par un outil ; le plus simple à indexer ; les grands jeux de tuiles (pas de limite de 8 types) |
| **Colonnes compactées** | un mot par colonne, **3 bits par tuile** (la ligne du haut dans les bits de poids faible) : 9 lignes x 3 bits = 27 bits | 100 | `( packed[ c ] >> 3 * r ) & 7` | les petits jeux de tuiles (jusqu'à 8 types) sur une machine où un mot fait 32 bits ; 9 fois plus petit que la carte à plat |
| **Plages par colonne** | chaque colonne sous forme de liste de paires (tuile, combien), avec un index indiquant où commence chaque colonne | 821 (360 plages x 2, et 101 index) | sauter des plages entières jusqu'à ce que la ligne soit dans l'une d'elles | les cartes avec de longues zones uniformes |

Deux choses à retenir de ce tableau. D'abord, **un mot fait 32 bits et une tuile en demande 3** : sur une machine sans octets, la façon d'être compact est de regrouper *plusieurs tuiles dans un mot* avec des décalages et des masques, comme le fait le format compacté (dix lignes de 3 bits tiennent dans 30 bits). C'est un neuvième du format à plat, et ce n'est pas plus compliqué qu'un tableau. Ensuite, **le codage par plages (RLE) n'en vaut pas la peine ici** : cette carte est pleine de sol et de ciel, ce qui ressemble au meilleur cas, et les plages totalisent pourtant 821 mots contre 900, parce que chaque colonne est une poignée de courtes plages et que le format a besoin d'un index. Le RLE est rentable sur des cartes bien plus grandes avec de grandes zones uniformes (une carte de 400 x 100 composée surtout de ciel), ou quand une carte est stockée par *lignes* de longues plages ; pour un jeu à défilement horizontal de 100 colonnes, il ne l'est pas.

Ne surinterprétez pas non plus les tailles. Le jeu entier fait environ 3 000 mots de ROM, et 900 mots de carte en représentent un tiers ; la carte compactée amène le jeu à 2 200. Une carte est une décision de conception avant d'être une décision de taille : les chaînes sont le format où le niveau est *visible*, et pour un jeu de 100 colonnes, cela vaut bien 800 mots.

### Convertir une carte à la compilation

[`maptool.py`](examples/ch13-data/maptool.py) est un petit script qui n'utilise que la bibliothèque standard et convertit la carte dans les quatre formats. Il lit soit la carte texte (`level.txt`, la tuile d'un caractère est sa position dans `".=#R^o~"`), soit un **CSV de numéros de tuiles**, une ligne par ligne de la carte, ce qu'exporte un éditeur de cartes comme Tiled (à partir d'un `.tmx`, aucun script n'est nécessaire : [`#tilemap`](#une-carte-depuis-un-éditeur--tilemap)) :

```sh
$ python3 maptool.py assets/level.txt
assets/level.txt: 100 columns x 9 rows = 900 tiles
  flat words (level.bin, embedded) :  900 words
  rows as strings                  :  918 words  (900 characters + 9 terminators + 9 pointers)
  packed, one word per column      :  100 words
  runs per column                  :  821 words  (360 runs x 2 + 101 indexes)
```

Il écrit `level.bin` (pour `embedded`), `level.csv`, et trois en-têtes C : `level_rows.h`, `level_packed.h` et `level_rle.h`. Le fichier à plat est produit avec `struct.pack( "<i", tile )`, le mot de 32 bits en petit-boutiste que lit `embedded`. Lui donner le CSV qu'il a lui-même écrit produit un `level.bin` identique octet pour octet. Dans un vrai projet, les fichiers générés sont une étape de la compilation : mettez `python3 maptool.py assets/level.txt` dans le Makefile avec `assets/level.txt` comme dépendance des en-têtes (le `Make.sh` généré ne le connaît pas : lancez l'outil avant `v32cc`, comme `make_assets.py` est lancé avant la compilation dans chaque exemple).

Faire la conversion avec le *compilateur* à la place, c'est à cela que sert `#embed` : laissez la carte texte telle quelle et laissez `#embed` la lire, comme le fait `embed.c`. Le prix à payer est que le tableau a un saut de ligne par ligne et un *caractère* par tuile, donc chaque lecture passe par une conversion de caractère en tuile, et le fichier est plus gros (909 mots contre 900, et les 100 de la carte compactée). Pour un prototype, c'est la chose la plus rapide qui fonctionne ; une fois le format de la carte stabilisé, convertissez-la.

### Une seule fonction devant tous

Le jeu ne doit pas connaître le format. [`maps.h`](examples/ch13-data/maps.h) stocke la carte de l'une des quatre façons, choisie par `-D MAP_FORMAT=0` à `3`, et exporte une seule fonction :

```c
// la tuile à une colonne et une ligne données. Hors de la carte, la gauche et la droite sont du rocher (un mur) et le haut et
// le bas sont vides (de l'air), donc un appelant n'a jamais à vérifier les bords.
int tile_at( int col, int row )
{
    if( col < 0 || col >= MAP_W )
        return TILE_ROCK;
    if( row < 0 || row >= MAP_H )
        return TILE_EMPTY;

#if MAP_FORMAT == FORMAT_ROWS
    return tile_from_char( level_rows[ row ][ col ] );
#elif MAP_FORMAT == FORMAT_FLAT
    return level_flat[ row * MAP_W + col ];
#elif MAP_FORMAT == FORMAT_PACKED
    return ( level_packed[ col ] >> ( 3 * row ) ) & 7;
#elif MAP_FORMAT == FORMAT_RLE
    int i = level_rle_start[ col ];             // la première plage de la colonne
    while( row >= level_rle[ i + 1 ] )          // sauter des plages entières jusqu'à ce que la ligne soit dans l'une d'elles
    {
        row -= level_rle[ i + 1 ];
        i += 2;
    }
    return level_rle[ i ];
#endif
}
```

Intégrer les bords à la fonction est un petit choix de conception qui supprime toute une catégorie de bogues : le code qui déplace le joueur n'écrit jamais `if( col < 0 ...`, parce que la gauche et la droite de la carte sont des murs. (La table compactée est générée en `const unsigned`, et c'est voulu : pour un `int` signé, le `>>` de v32cc est un décalage *arithmétique*, que le processeur n'a pas, et le compilateur émet 7 instructions de gestion du signe autour du `shl` ; pour un `unsigned`, c'est `imul R1, -1` et `shl R0, R1`, un décalage à gauche d'un nombre négatif de bits. Les deux sont corrects pour une valeur sur 27 bits ; la version non signée est plus courte.)

### Attributs de tuiles et collision

Ce que *fait* une tuile est une seconde table, indexée par le numéro de tuile, un mot par type, avec un bit par propriété :

```c
enum TileFlag
{
    TF_SOLID  = 1,                          // arrête le joueur
    TF_HAZARD = 2,                          // renvoie le joueur au départ
    TF_PICKUP = 4                           // est ramassé au contact, puis disparaît
};

const int tile_flags[ TILE_KINDS ] =
{
    [ TILE_EMPTY  ] = 0,
    [ TILE_GRASS  ] = TF_SOLID,
    [ TILE_DIRT   ] = TF_SOLID,
    [ TILE_ROCK   ] = TF_SOLID,
    [ TILE_SPIKES ] = TF_HAZARD,
    [ TILE_COIN   ] = TF_PICKUP,
    [ TILE_WATER  ] = TF_HAZARD
};
```

Cette table est tout ce qui définit « ce que sont des pics » : ajouter de la glace solide et glissante, c'est une nouvelle valeur d'enum, une nouvelle ligne et un nouveau bit, sans aucun changement dans le code de collision. **La collision avec une carte est une consultation de table, pas un test contre des objets** : pour savoir ce que touche la boîte du joueur, divisez ses coins par la taille d'une tuile et regardez les tuiles entre eux :

```c
// les attributs de toutes les tuiles que touche la boîte du joueur, combinés par OU ; toucher une pièce la ramasse
int touched_flags( Game* g, float x, float y, int take_pickups )
{
    int flags = 0;
    int first_col = cell_of( (int)x );
    int last_col  = cell_of( (int)x + PLAYER_W - 1 );
    int first_row = cell_of( (int)y );
    int last_row  = cell_of( (int)y + PLAYER_H - 1 );

    for( int col = first_col; col <= last_col; col++ )
    {
        for( int row = first_row; row <= last_row; row++ )
        {
            int tile = world_tile( g, col, row );
            flags |= tile_flags[ tile ];
            ...
```

Une boîte de 24 x 32 sur des tuiles de 40 pixels touche au plus 2 x 2 tuiles, donc une requête de collision fait au plus quatre consultations, quelle que soit la taille de la carte. (`cell_of` est une division qui arrondit vers le bas aussi pour les nombres négatifs : `-1 / 40` vaut 0 en C, mais le pixel en -1 est dans la colonne -1.) Le joueur se déplace un axe à la fois, et quand un déplacement place la boîte dans quelque chose de solide, elle est replacée *contre* la tuile : `p->x = cell_of( (int)p->x + PLAYER_W ) * TILE - PLAYER_W` pose le bord droit sur le bord gauche de la tuile heurtée. « Au sol » n'est pas mémorisé ; c'est une question posée : **la boîte, un pixel plus bas, est-elle dans quelque chose de solide**, à chaque trame. (Une version antérieure du programme gardait un indicateur positionné au moment de l'atterrissage ; avec une gravité de 0,5, la chute alterne entre atterrir et ne pas atterrir, l'indicateur clignotait, et une pression sur saut sur deux était perdue. Découvert en l'exécutant.)

### Ne dessiner que ce qui est visible

La carte fait 100 colonnes et l'écran en montre 16. Dessiner les 900 tuiles à chaque trame gaspillerait les neuf dixièmes des dessins pour des pixels hors de l'écran, et chaque dessin a un coût ([chapitre 7](07-graphics.fr.md#le-budget-de-pixels)). Les colonnes visibles se déduisent de la caméra, la coordonnée x dans le monde du bord gauche de l'écran :

```c
// dessine les tuiles des colonnes qui sont à l'écran, et seulement celles-là
void draw_tiles( Game* g )
{
    int first = g->camera / TILE;                           // la colonne au bord gauche (partiellement visible)
    int last  = ( g->camera + screen_width - 1 ) / TILE;    // et celle au bord droit

    select_texture( TEX_TILES );
    for( int col = first; col <= last; col++ )
    {
        for( int row = 0; row < MAP_H; row++ )
        {
            int region = tile_region[ world_tile( g, col, row ) ];

            if( region == R_NONE )                          // de l'air : rien à dessiner
                continue;
            select_region( region );
            draw_region_at( col * TILE - g->camera, row * TILE );
        }
    }
    g->columns_drawn = last - first + 1;
}
```

16 colonnes remplissent exactement 640 pixels, donc une caméra qui n'est pas un multiple de 40 en montre **17** (une partie de la première et de la dernière) : le programme affiche ce nombre et la capture ci-dessous indique 17. L'air est sauté, et la texture n'est sélectionnée qu'une fois. La capture montre le jeu après que le joueur a marché vers la droite depuis le départ, sauté deux fois et ramassé cinq pièces :

![L'écran de tilemap.c : le joueur sur l'herbe, une tuile de pics derrière lui, un trou avec de l'eau devant, l'affichage indiquant ROWS OF STRINGS, COINS 5, DEATHS 0, COLUMNS DRAWN 17](images/ch13-tilemap.png)

### La ROM pour la carte, la RAM pour ce qui change

La carte est en ROM et ne peut pas changer, mais une pièce ramassée doit disparaître. La solution n'est pas de copier la carte en RAM (900 mots) mais de ne garder **que la différence** : `int taken[ MAP_W ]` fait un mot par colonne et le bit *r* de `taken[ c ]` indique que la pièce de la ligne *r* de la colonne *c* a été ramassée. `world_tile()` est le seul endroit qui l'applique :

```c
// la tuile à une colonne et une ligne telle que le jeu la voit : la carte, sauf qu'une pièce ramassée est de l'air
int world_tile( const Game* g, int col, int row )
{
    int tile = tile_at( col, row );

    if( tile == TILE_COIN && ( g->taken[ col ] >> row ) & 1 )
        return TILE_EMPTY;
    return tile;
}
```

Le dessin et la collision passent tous deux par elle, ils ne peuvent donc pas être en désaccord. C'est le schéma général d'un monde en grande partie fixe : **une base en lecture seule en ROM et une petite surcouche en RAM**, avec une seule fonction qui les combine. Toute la RAM du jeu, le joueur, la caméra, les compteurs et la surcouche, fait 121 mots (`--print-kept` indique `V,game,1,121`). Ce même schéma est ce qu'une *sauvegarde* d'un tel jeu stockerait : pas la carte, seulement la surcouche.

### Les quatre formats, à l'exécution

Les quatre compilations ont été exécutées avec la même entrée scriptée (`RIGHT` maintenu à partir de la trame 20, `A` aux trames 60 et 100), avec le `--frame-stats` de v32sim pour les cycles. Les captures à la trame 330 des quatre compilations sont **identiques au pixel près**, à l'exception de la ligne de texte qui nomme le format, ce qui montre que le jeu ne peut pas distinguer les formats. Le coût des consultations se lit dans les cycles par trame (moyenne sur les trames de cartouche 250 à 600 telles que `--frame-stats-skip=250` les compte, sur un budget de 250 000) :

| `MAP_FORMAT` | Mots de ROM de la carte | Mots du programme entier (v32as) | Cycles moyens par trame |
|---|---|---|---|
| 0, lignes de chaînes | 918 (+ 8 pour les caractères de tuiles) | 2 963 | 20 821 |
| 1, mots à plat (`embedded`) | 900 | 2 991 | 16 041 |
| 2, colonnes compactées | 100 | 2 196 | 16 230 |
| 3, plages par colonne | 821 | 2 951 | 19 624 |

Chaque format tient largement dans la trame. Le classement est celui que suggère le code : les consultations à plat et compactées font une poignée d'instructions, les chaînes paient la recherche de caractère en tuile (jusqu'à sept comparaisons par consultation), et les plages paient le parcours d'une colonne. Environ 150 tuiles sont dessinées et quelques dizaines consultées pour la collision à chaque trame, donc une consultation est le coût principal de la *logique* ; le dessin, comme toujours, fait le reste. Le format compacté est **aussi rapide que le format à plat et neuf fois plus petit**, c'est pourquoi c'est celui à privilégier quand le jeu de tuiles est petit. (Les tailles sont celles des `.vbin` écrits par v32as, en mots ; les cycles sont les cycles processeur par trame que rapporte `--frame-stats`.)

## La carte mémoire en profondeur

### Le matériel

Le [chapitre 11](11-tutorial-snake.fr.md#ce-quest-une-carte-mémoire) a donné l'essentiel ; voici les détails sur lesquels s'appuie le reste de ce chapitre.

| | |
|---|---|
| **Taille** | 262 144 mots (256k), 1 Mo |
| **Adresse** | `0x30000000` dans la carte de la mémoire ; la page est en lecture/écriture |
| **Présence** | le port `MEM_Connected` indique si une carte est dans le logement ([le port MEMCARD](../asmref.fr.md#memcard)) ; sans carte, la page n'est **pas accessible**, et y toucher est une erreur qui arrête le processeur, donc chaque accès est protégé |
| **Accès** | de la mémoire ordinaire : `mov`, et `movs` pour une copie de bloc ([MOVS](../asmref.fr.md#movs)). Le BIOS ne fournit aucun appel pour la carte : il n'y a pas de « système de fichiers » et rien à ouvrir |
| **Persistance** | la console réécrit une carte modifiée dans son fichier à la **fin de chaque trame** ([déroulement d'une trame](../asmref.fr.md#déroulement-dune-trame)) ; un programme ne sauvegarde pas, il écrit, et la fin de trame fait le reste |
| **Le fichier** | les 8 octets `V32-MEMC` et les 262 144 mots, en petit-boutiste : exactement 1 048 584 octets, sinon un émulateur le refuse ([le format de fichier](../asmref.fr.md#fichier-de-carte-mémoire)) |
| **Une convention** | selon la règle de la bibliothèque d'origine, les 20 premiers mots sont la **signature** du jeu propriétaire de la carte, et que des zéros signifie une carte vide |

Le système vous donne donc un bloc de mots qui peut être absent, et une convention pour savoir à qui il appartient. Tout le reste sur une carte, l'organisation, les versions, les sommes de contrôle, les emplacements, les fichiers, est l'affaire du programme, et chaque programme qui partage une carte doit en prendre soin.

### Deux façons d'utiliser la carte

| | `memcard.h` (d'origine) | `<v32card.h>` (la bibliothèque C, `--hosted`) |
|---|---|---|
| **Ce que vous obtenez** | sept fonctions sur des mots bruts : `card_is_connected`, `card_is_empty`, `card_signature_matches`, `card_read_signature`, `card_write_signature`, `card_read_data( dest, offset, size )`, `card_write_data( source, offset, size )` | `v32_card_use( "SIGNATURE" )`, `v32_card_state`, `v32_card_format`, `v32_card_free_words`, `v32_card_file` (liste les fichiers ; nécessite v32cc `20261218-dev` ou plus récent), puis `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `remove`, `rename`, `stat` sur des **fichiers nommés** |
| **L'organisation** | la vôtre : décalages, structures, versions | celle de la bibliothèque : la signature, un nombre magique et une version de format, un répertoire de 16 entrées (un nom d'au plus 23 caractères, un début et une taille), puis chaque fichier d'un seul tenant ; premier emplacement libre qui convient (*first fit*) |
| **Compiler avec** | rien : n'importe quel programme | `--hosted`, qui lie la bibliothèque C ([chapitre 15](15-the-c-library.fr.md)) |
| **Ce que ça coûte** | dans les mesures de ce chapitre, `slots.c` fait 3 468 mots de ROM et 103 mots de RAM ; les appels bruts à `memcard.h` seuls, 140 mots de ROM et 21 de RAM | `files.c` fait 12 171 mots de ROM et 2 112 mots de RAM ; l'essentiel vient de `stdio` et du code de terminal qu'apporte la bibliothèque, pas du code de la carte |
| **Erreurs** | vous vérifiez chaque état vous-même | `fopen` échoue et `errno` dit pourquoi : `ENODEV` (pas de carte), `EACCES` (celle d'un autre jeu), `ENOSPC` (pas de place) |
| **Versions, sommes de contrôle, dégâts** | entièrement à votre charge | **toujours entièrement à votre charge** : la bibliothèque stocke ce que vous écrivez |
| **Plusieurs sauvegardes** | des emplacements, comme ci-dessous | des fichiers avec des noms |
| **Une carte partagée avec un autre programme** | par la signature | par la signature : `v32_card_use` en écrit une aussi, et une carte avec la signature d'un autre jeu n'est jamais écrite |

Le choix est simple. Un jeu qui utilise les en-têtes d'origine utilise `memcard.h` : quelques centaines de mots, aucune bibliothèque, et une organisation exactement comme le jeu la veut. Un programme hébergé (un outil texte, un portage, un programme qui utilise déjà `stdio`) utilise des fichiers, parce que c'est ce qu'attend son code. Les deux organisations ne sont **pas compatibles** : une carte écrite par l'une est, pour l'autre, une carte avec une signature qu'elle ne reconnaît pas ou un répertoire qui n'a aucun sens. Choisissez-en une par jeu, et donnez-lui sa propre signature.

Les mots de la bibliothèque elle-même. `v32_card_use` prend le texte de la signature (seuls ses 20 premiers caractères sont stockés et comparés ; `NULL` donne `"V32 FILES"`) et renvoie l'état de la carte :

| `v32_card_state()` | Signification | Écritures |
|---|---|---|
| `V32CARD_NONE` (0) | pas de carte dans le logement | `fopen` en écriture échoue avec `ENODEV` |
| `V32CARD_READY` (1) | la carte de ce programme : sa signature et son format correspondent | oui |
| `V32CARD_BLANK` (2) | vide, ou dans un format propre qui n'est pas le nôtre | formatée à la première écriture |
| `V32CARD_FOREIGN` (3) | les données d'un autre jeu | jamais : `EACCES` |

Ce sont les mêmes cas que les quatre premiers des six du chapitre 11 ; « endommagée » et « plus récente » concernent le *contenu*, que la bibliothèque ne peut pas juger à votre place.

### Concevoir un format de sauvegarde

La table du chapitre 11 plaçait une version, les données et une somme de contrôle dans une structure à un emplacement fixe. Les vrais jeux vont plus loin. Les principes, dans l'ordre où ils sont rentables :

1. **Des mots, pas des octets.** Le `sizeof` d'une structure est sa taille dans l'unité de la carte, donc `card_write_data( &save, offset, sizeof( Save ) )` est juste sans aucun calcul. Une structure n'a pas de remplissage (*padding*) sur cette machine, donc l'organisation sur la carte suit exactement l'ordre des membres. **Le fichier de la carte est ce qu'un PC voit comme des octets**, et le seul endroit où ce fait apparaît est un outil qui lit le fichier.
2. **Sauvegardez des valeurs, pas des adresses.** Ne sauvegardez jamais un pointeur, un pointeur de fonction, ou un `enum` dont vous pourriez réordonner les nombres : une adresse n'a de sens que dans la compilation qui l'a produite. Sauvegardez des index (le numéro du niveau, l'identifiant de l'objet) et reconstruisez les pointeurs au chargement. `float` ne pose pas de problème : la représentation binaire est la même sur toutes les Vircon32.
3. **Une signature dit à qui est la carte**, un **mot d'organisation** dit dans quel format de *carte* elle est, et une **version** dans chaque enregistrement dit dans quel format d'*enregistrement* il est. Ce sont trois questions et chacune a besoin de sa propre réponse.
4. **Une longueur et une somme de contrôle dans chaque enregistrement.** La longueur permet à un lecteur de sauter ou de rejeter un enregistrement qu'il ne comprend pas ; la somme de contrôle dit qu'il est complet. Les deux coûtent peu.
5. **Un seul écrivain pour tout l'enregistrement, en un seul appel.** Construisez l'enregistrement en RAM et écrivez-le avec un seul `card_write_data`, pour que la carte n'en contienne jamais la moitié (c'est la fin de trame qui écrit le fichier, donc rien ne voit le milieu d'un appel).
6. **La signature est écrite en dernier lors du formatage**, les données d'abord, pour qu'une carte qui porte votre signature porte toujours votre organisation.
7. **N'écrasez jamais ce que vous ne comprenez pas.** Une carte avec une autre signature, un mot d'organisation que vous ne connaissez pas, un enregistrement avec une version plus récente : lecture seule, pour toute la session.
8. **Écrivez rarement.** Une fois par événement que le joueur voudra conserver, jamais une fois par trame.
9. **Gardez de la marge.** Des enregistrements de taille fixe (64 mots pour 15 de données) permettent à une version ultérieure de grandir sur place. 262 144 mots représentent environ 4 000 enregistrements de ce genre ; inutile de lésiner.

[`save.h`](examples/ch13-data/save.h) est une petite bibliothèque qui fait tout cela pour **trois emplacements**.

### Des emplacements qui échouent seuls

La sauvegarde du chapitre 11 était une seule structure : un mot endommagé et toute la table est perdue. Un jeu avec plusieurs emplacements de sauvegarde ne devrait perdre que celui qui est endommagé. L'organisation, d'après le commentaire en tête de `save.h` :

```text
0 .. 19     la signature de ce jeu : "V32CC SAVES CH13", un caractère par mot
20          l'organisation de la carte : CARD_LAYOUT (1)
21          combien d'emplacements contient la carte : SLOT_COUNT (3)
22          combien de mots occupe un emplacement : SLOT_WORDS (64)
23 .. 31    réservé, zéro
32 + 64 n   emplacement n (0, 1, 2) :
    +0          la version de l'organisation des données utiles (0 : l'emplacement est vide)
    +1          la longueur des données utiles en mots
    +2          la somme de contrôle des mots +0, +1 et des données utiles
    +3 ..       les données utiles, puis des zéros jusqu'à la fin de l'emplacement
```

```mermaid
flowchart LR
    subgraph card ["La carte : 262 144 mots"]
        direction LR
        sig["0..19<br/>signature"] --> hdr["20..22<br/>organisation, emplacements, taille d'emplacement"] --> res["23..31<br/>réservé"] --> s0["32..95<br/>emplacement 0"] --> s1["96..159<br/>emplacement 1"] --> s2["160..223<br/>emplacement 2"] --> rest["224..<br/>inutilisé : zéro"]
    end
    subgraph slot ["Un emplacement : 64 mots"]
        direction LR
        v["version"] --> l["longueur"] --> c["somme de contrôle"] --> p["données utiles"] --> z["zéros"]
    end
    s1 -.-> slot
```

L'en-tête dit trois choses sur la *carte* : à qui elle est (la signature), dans quel format elle est (organisation 1, avec trois emplacements de 64 mots) et, par conséquent, où se trouve chaque emplacement. Une carte qui a notre signature mais un en-tête différent, disons 4 emplacements de 128 mots d'une version ultérieure, est `CARD_UNKNOWN` : le jeu n'y touche pas. L'état d'une carte est une seule fonction, avec les questions dans l'ordre qui ne touche jamais un mot auquel elle n'a pas droit (l'ordre de [l'organigramme du chapitre 11](11-tutorial-snake.fr.md#le-chargement--six-cartes-possibles)) :

```c
enum CardState card_open( void )
{
    int header[ 3 ];

    if( !card_is_connected() )
        return CARD_NONE;
    if( card_is_empty() )
        return CARD_BLANK;
    if( !card_signature_matches( &save_signature ) )
        return CARD_FOREIGN;

    card_read_data( header, SIGNATURE_WORDS, 3 );
    if( header[ 0 ] != CARD_LAYOUT || header[ 1 ] != SLOT_COUNT || header[ 2 ] != SLOT_WORDS )
        return CARD_UNKNOWN;
    return CARD_READY;
}
```

Formater une carte vierge écrit d'abord les emplacements et l'en-tête et la signature **en dernier** (règle 6) : une carte interrompue au milieu n'a pas de signature, elle est donc de nouveau vierge, jamais « à nous avec des données corrompues ». Et cela met aussi à zéro la zone des emplacements, parce qu'une carte dont la signature vaut zéro est « vide » selon la convention, pas forcément vide en réalité.

```c
void card_format( void )
{
    int header[ 3 ] = { CARD_LAYOUT, SLOT_COUNT, SLOT_WORDS };
    int zeros[ SLOT_WORDS ];

    memset( zeros, 0, SLOT_WORDS );
    for( int n = 0; n < SLOT_COUNT; n++ )
        card_write_data( zeros, slot_offset( n ), SLOT_WORDS );
    card_write_data( header, SIGNATURE_WORDS, 3 );
    card_write_signature( &save_signature );
}
```

Chaque fonction d'écriture redemande `card_open()` (la carte a pu être changée depuis l'affichage de la liste) et ne formate qu'une carte `CARD_BLANK`. Lire un emplacement, ce sont cinq questions, et la réponse est un statut :

| `SlotStatus` | Ce qu'est l'emplacement | Ce que fait le jeu |
|---|---|---|
| `SLOT_EMPTY` | que des zéros | une nouvelle partie peut aller ici |
| `SLOT_OK` | la version actuelle, la bonne longueur, la somme de contrôle concorde | le charger |
| `SLOT_UPGRADED` | une version **plus ancienne** et complète : elle a été convertie en mémoire | le charger ; la prochaine sauvegarde écrit la nouvelle organisation |
| `SLOT_DAMAGED` | une version qu'il connaît avec une longueur ou une somme de contrôle fausse, ou une version 0 qui n'est pas vide | ne pas s'y fier ; une nouvelle partie le remplace |
| `SLOT_NEWER` | une version que ce jeu ne connaît pas (supérieure à la sienne) | **ne pas lire, ne pas écrire, ne pas effacer** |

```c
    int version = slot[ SLOT_VERSION ];
    int length = slot[ SLOT_LENGTH ];

    if( version > SAVE_VERSION )
        return SLOT_NEWER;                  // d'un jeu plus récent : ne pas le lire, ne pas l'effacer
    if( version < 1 || length != payload_words[ version ] || SLOT_HEADER + length > SLOT_WORDS )
        return SLOT_DAMAGED;
    if( slot[ SLOT_CHECKSUM ] != slot_checksum( slot ) )
        return SLOT_DAMAGED;
```

L'ordre compte : la boucle de la somme de contrôle utilise `length` comme borne, donc la longueur est validée *d'abord* ; sinon, une longueur endommagée ferait lire la somme de contrôle au-delà de l'emplacement. La somme de contrôle est la somme glissante `sum * 31 + word` du chapitre 11, sur la version, la longueur et les données utiles, donc l'en-tête de l'emplacement lui-même est couvert aussi.

### Versions et migration

Supposons que la version 1 du jeu sauvegardait `SaveV1`, cinq mots (un nom, un niveau, un nombre de pièces), et que la version 2 veut des étoiles pour chaque niveau, le temps de jeu et un réglage de volume : `SaveV2`, 15 mots. Un joueur qui a une carte de la version 1 l'insère dans la version 2. Que doit-il se passer ? **Ses sauvegardes se chargent.** C'est la migration, et le mécanisme est petit :

```c
// version 1 d'une sauvegarde : ce que conservait la première version du jeu
typedef struct { int name[ NAME_LEN ]; int level; int coins; } SaveV1;

// version 2 : la même chose, puis les étoiles gagnées à chaque niveau, le temps de jeu et le volume
typedef struct { int name[ NAME_LEN ]; int level; int coins; int stars[ LEVELS ]; int play_seconds; int volume; } SaveV2;

typedef SaveV2 Save;            // l'organisation qu'utilise le jeu maintenant : tout ce qui est hors de save.h dit Save
#define SAVE_VERSION 2

// combien de mots ont les données utiles dans chaque version de l'organisation (l'index 0 n'est pas une version)
const int payload_words[ SAVE_VERSION + 1 ] = { 0, WORDS_OF( SaveV1 ), WORDS_OF( SaveV2 ) };

// la migration : des données utiles en version 1 deviennent un Save en version 2. Ce qu'avait la v1 est copié, ce qui est nouveau reçoit une
// valeur par défaut raisonnable.
void migrate_v1_to_v2( const SaveV1* old, Save* s )
{
    save_defaults( s );                     // nouveaux champs : étoiles 0, temps de jeu 0, volume 7
    for( int i = 0; i < NAME_LEN; i++ )
        s->name[ i ] = old->name[ i ];
    s->level = old->level;
    s->coins = old->coins;
}
```

Les règles qui font que cela fonctionne, toutes dans le code ci-dessus :

- **Le jeu ne voit jamais que l'organisation la plus récente** (`Save`). `slot_read` convertit les anciennes données utiles avant de les renvoyer, donc aucune autre fonction ne mentionne `SaveV1`.
- **L'ancienne structure reste dans le source pour toujours**, avec sa taille dans la table, parce qu'une carte en circulation peut l'avoir.
- **Lire n'écrit jamais.** Un emplacement mis à niveau est converti en RAM et **laissé sur la carte tel quel** ; seule la prochaine *sauvegarde* écrit la version 2. Un joueur qui charge la sauvegarde de la version 1 dans la version 2 puis revient à la version 1 a toujours une carte que la version 1 sait lire.
- **Chaque migration passe à la version suivante**, donc la version 3 ajoute `migrate_v2_to_v3` et une sauvegarde en version 1 est migrée deux fois, jamais par une fonction qui connaît trois organisations.
- **L'écrivain écrit toujours la plus récente.** `slot_write` n'a pas de paramètre de version.
- **Une version plus récente est laissée tranquille** (la première ligne du tableau ci-dessus) : la version 1 qui rencontre une sauvegarde de la version 2 ne doit ni la lire (elle l'interpréterait mal) ni l'écraser.

### Le programme

[`slots.c`](examples/ch13-data/slots.c) est une liste d'emplacements et un tout petit jeu bâtis sur `save.h`. A ouvre l'emplacement sous le curseur : un emplacement vide démarre une nouvelle partie (nom `AAA`, niveau 1), un emplacement sauvegardé la continue ; dans le jeu, A ramasse une pièce, B termine le niveau (et enregistre des étoiles), START sauvegarde et revient à la liste, Y revient sans sauvegarder, et X dans la liste vide un emplacement. La ligne de chaque emplacement montre ce qu'il contient ou pourquoi il ne peut pas être utilisé, et la ligne du haut indique l'état de la carte. Les textes de statut sont des tables, indexées par les enums (`slot_messages[ SLOT_DAMAGED ]`).

Compilé avec `-D TEST_HOOKS=1`, deux touches supplémentaires font ce qu'un joueur fait rarement : **L** écrit l'emplacement sous le curseur comme l'aurait fait la version 1 (`slot_write_v1`), et **R** l'endommage en modifiant un mot des données utiles sans toucher à la somme de contrôle (`slot_damage`). Elles sont retirées de la compilation normale, la même idée que le [point d'accroche de test](11-tutorial-snake.fr.md#le-crochet-de-test) du chapitre 11 : les chemins qui comptent le plus, la migration et les dégâts, sont ceux qu'un joueur ne parcourt presque jamais, et un test doit les parcourir exprès.

**Ce qui a été exécuté.** Tout ce qui suit a été exécuté avec `v32sim -r --fast -M card.memc --input=...` ; `-M` attache le fichier de carte, et le programme l'a vu comme la carte. [`cardtool.py`](examples/ch13-data/cardtool.py) a créé la carte vide (`new`) et relit le fichier (`dump`) avec sa propre copie de la somme de contrôle, c'est donc une vérification indépendante de ce que le jeu a écrit.

*Première exécution, une carte neuve.* `cardtool.py new` écrit une carte remplie de zéros. La ligne de titre indique `NEW CARD: IT IS PREPARED WHEN YOU FIRST SAVE` : une carte vierge. Le script ouvre l'emplacement 1, ramasse trois pièces (A), termine un niveau (B) et sauvegarde (START). `cardtool.py dump` sur le fichier ensuite :

```text
$ python3 cardtool.py dump card.memc
signature : V32CC SAVES CH13
header    : layout 1, 3 slots of 64 words
slot 1    : version 2, checksum ok: name AAA level 2 coins 3 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : empty
slot 3    : empty
last word that is not zero: 49 (of 262144)
```

Le jeu a formaté la carte à la première sauvegarde (signature, en-tête) et écrit un emplacement, et sa somme de contrôle est validée en Python. *Deuxième exécution, le même fichier :* aucune entrée, et la liste montre la sauvegarde faite par la première exécution :

![La liste d'emplacements de slots.c à la deuxième exécution : MEMORY CARD READY, SLOT 1 AAA LEVEL 2 COINS 3 SECONDS 1, SAVED, et deux emplacements vides](images/ch13-slots-reload.png)

*Migration et dégâts.* Avec la compilation de test, `DOWN`, `L` (un emplacement à l'ancien format dans l'emplacement 2), `UP`, `R` (endommager l'emplacement 1). L'écran, et le fichier :

![La liste d'emplacements après les touches de test : emplacement 1 DAMAGED: A NEW GAME REPLACES IT ; emplacement 2 OLD LEVEL 3 COINS 40 SAVED BY AN OLDER VERSION: UPGRADED ; emplacement 3 EMPTY](images/ch13-slots-states.png)

```text
slot 1    : version 2, CHECKSUM WRONG (stored 0x471F99C3, computed 0xE479DBAB): name AAA level 2 coins 1003 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : version 1, checksum ok: name OLD level 3 coins 40
slot 3    : empty
```

L'emplacement 2 est **sur la carte en version 1** et le jeu le montre mis à niveau : la lecture n'a rien écrit. Ensuite, on ouvre l'emplacement 2, on ramasse une pièce, on sauvegarde. `dump` donne `slot 2: version 2, checksum ok: name OLD level 3 coins 41 stars [0, 0, 0, 0, 0, 0, 0, 0] seconds 0 volume 7` : migré, les nouveaux champs à leurs valeurs par défaut, et écrit dans la nouvelle organisation par la sauvegarde. L'emplacement 1 est endommagé et le **reste** jusqu'à ce que le joueur l'ouvre et sauvegarde une nouvelle partie par-dessus.

*Plus récente, étrangère.* `cardtool.py newer` marque un emplacement comme étant en version 3 et `foreign` écrit la signature d'un autre jeu. Dans les deux exécutions, le script appuie sur A, START et X (ouvrir, sauvegarder, vider) et le fichier de carte ensuite est **identique octet pour octet** à celui d'avant (`cmp` le confirme) : le jeu a refusé d'écrire. Sur la carte étrangère, l'écran dit ce qui s'est passé :

![La liste d'emplacements avec la carte d'un autre jeu : ANOTHER GAME'S CARD: NOT TOUCHED, GAMES CANNOT BE SAVED, trois emplacements vides, et le message CANNOT EMPTY THAT SLOT](images/ch13-slots-foreign.png)

Sans **aucun fichier de carte** (pas de `-M`), la liste affiche `NO MEMORY CARD: GAMES CANNOT BE SAVED` ; on peut jouer, et rien n'est écrit, parce que `open_slot` donne une partie qui n'est pas conservée (`playing = -1`).

### Le même travail avec des fichiers

[`files.c`](examples/ch13-data/files.c) conserve le même genre de profil (une version, un niveau, un nombre de pièces) sous forme d'**un fichier appelé `profile`** sur la carte. C'est un programme hébergé : `--hosted` et `#include <v32card.h>`.

```c
int state = v32_card_use( "V32CC FILES CH13" );         // choisir la carte comme lieu des fichiers : AVANT le premier fopen

// lit le fichier de profil : 1 si un profil valide a été chargé, 0 s'il n'y en a pas (ou s'il n'est pas à nous)
int profile_load( Profile* profile )
{
    FILE* file = fopen( "profile", "r" );
    Profile loaded;

    if( !file )
        return 0;

    int words = fread( &loaded, sizeof( Profile ), 1, file );       // les tailles sont en mots : un Profile, 3 mots
    fclose( file );

    if( words != 1 || loaded.version != PROFILE_VERSION )
        return 0;
    *profile = loaded;
    return 1;
}
```

Tout est pareil qu'avec des mots bruts, sauf l'endroit où vont les octets. La sauvegarde, c'est `fopen( "profile", "w" )`, `fwrite`, `fclose`, et **le fichier part sur la carte au `fclose`** (ou au `fflush`, ou au `rewind`) : un fichier ouvert vit en RAM. La place est trouvée selon le premier emplacement libre qui convient au moment de l'écriture, donc les fichiers peuvent grandir et rétrécir. `errno` dit pourquoi une écriture a échoué. Le programme affiche l'état (`THIS GAME'S CARD`), le profil, et `v32_card_free_words()` ; exécuté deux fois sur la même carte (la première exécution : trois appuis sur A et START), l'écran de la deuxième exécution est :

![L'écran de files.c à la deuxième exécution : THIS GAME'S CARD, LEVEL 1, COINS 3, FREE WORDS ON THE CARD 261703, PROFILE LOADED](images/ch13-files.png)

Les mots libres, 261 703, sont les 262 144 de la carte moins les 438 mots de signature, d'en-tête et de répertoire de la bibliothèque elle-même, moins les 3 du profil. Lancez `cardtool.py dump` sur cette carte et il voit une signature, `V32CC FILES CH13`, et un « en-tête » qui n'a aucun sens pour lui (c'est un répertoire, pas des emplacements) : c'est l'incompatibilité du tableau ci-dessus, démontrée. Ce que la bibliothèque n'a **pas** fait pour le profil est ce à quoi on pouvait s'attendre : rien ne vérifie la version, rien ne calcule de somme de contrôle, rien ne migre. `profile_load` fait la seule vérification possible, la version, et un vrai jeu ajouterait les autres, les mêmes que dans `save.h` et pour les mêmes raisons. L'API de fichiers supprime le travail d'organisation (décalages, emplacements, formatage) ; elle ne supprime pas la conception.

### Pas de carte, la carte d'un autre jeu

Deux états que tout code de gestion de carte doit traiter et que presque aucun test ne couvre. Le chapitre 11 contient le tableau de ce que fait le jeu dans chaque cas ; le résumé pour un système de sauvegarde est :

| État | Le jeu | Parce que |
|---|---|---|
| **Pas de carte** | se joue ; n'écrit jamais ; le signale | les données en mémoire ne viennent pas d'une carte, donc les écrire sur une carte insérée plus tard pourrait remplacer une vraie sauvegarde par les valeurs par défaut |
| **Vierge** | se joue ; la première sauvegarde la formate | une carte vierge est une invitation du joueur |
| **Étrangère** | se joue ; n'écrit jamais ; le signale | ce sont les données de quelqu'un d'autre |
| **Organisation inconnue, enregistrement plus récent** | pareil : n'écrit jamais | un jeu plus récent l'a écrite, et c'est peut-être celle que le joueur veut retrouver |
| **Enregistrement endommagé** | propose une nouvelle partie par-dessus | il est à nous et personne d'autre n'est lésé |

Un jeu qui **ne peut pas** sauvegarder devrait quand même être jouable. Le pire système de sauvegarde est celui qui refuse de démarrer.

### Tester sans console

La carte est un fichier, et c'est ce qui la rend testable sans matériel. Ce que dit la documentation de v32sim au sujet de la carte :

- **`-M`, `--memcfile=FILE`** charge un fichier comme carte mémoire. L'en-tête `V32-MEMC` et la taille sont validés.
- **Les modifications atteignent le fichier à la fin de chaque trame**, comme le fait l'émulateur de bureau, donc un simulateur tué perd au plus une trame d'écritures.
- **`load memc:PATH` et `unload memc`** changent et retirent la carte pendant l'exécution, pour tester une carte retirée ou changée pendant que le jeu tourne.
- **`x 0x30000000 N`** affiche `N` mots de la carte à l'invite ; `save` et `restore` incluent la carte dans l'état de la machine ; `--frame-stats` compte les mots de la carte lus et écrits pendant une trame (`memcard_accesses`).
- Une carte avec un en-tête **v32dev** valide est traitée comme une boîte aux lettres de périphérique par v32sim ; un fichier de carte ordinaire, comme ceux-ci, n'est pas concerné.

Un test comporte donc trois étapes : créer la carte (`cardtool.py new`, `v1`, `damage`, `newer`, `foreign`, `layout`), lancer le jeu avec `-M` et une entrée scriptée, et relire le fichier. Les cas de ce chapitre ne sont rien d'autre que cela, et une **deuxième exécution sur le même fichier** est le seul vrai test d'une sauvegarde : un programme qui « sauvegarde » et ne recharge pas n'a rien prouvé. La vérification la plus importante est la négative : sur une carte où le jeu ne doit pas écrire, le fichier est inchangé (`cmp before after`).

La logique du format peut aussi être testée **sur un PC, sans aucun simulateur**, parce que `save.h` est du C ordinaire bâti sur sept fonctions. Remplacez `memcard.h` par sept fonctions sur un tableau de 262 144 entiers (et définissez `WORDS_OF( type )` comme `sizeof( type ) / 4` sur le PC, où `sizeof` compte en octets), et un test de dix lignes peut parcourir chaque état : pas de carte, vierge, ok, mise à niveau, endommagée, plus récente, étrangère, organisation inconnue, et vérifier que le tableau de la carte est inchangé après chaque écriture refusée. Lors de la rédaction de ce chapitre, `save.h` a été éprouvé de cette façon avec un test compilé pour l'hôte sur chaque état, et la somme de contrôle de `cardtool.py` a été comparée à celle du C sur les fichiers produits. C'est la façon la moins coûteuse de réussir la migration *avant* qu'elle ne rencontre la carte d'un joueur.

## Erreurs courantes

| Erreur | Ce que vous voyez | Correction |
|---|---|---|
| Une table de chaînes déclarée `const char* names[]` | pas d'erreur ; le tableau est en RAM, avec du code de démarrage pour le remplir | `const char* const names[]` ([ci-dessus](#une-table-de-pointeurs-nest-pas-automatiquement-en-rom)) |
| Une grande table initialisée qui n'est jamais modifiée, sans `const` | la cartouche grossit de 4 mots de code de démarrage par entrée, et la RAM de la taille de la table | `const` |
| Fichier `embedded` plus grand que le tableau déclaré | `error: embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` | omettez la longueur |
| Fichier `embedded` introuvable | `error: cannot open embedded file "nothere.bin" (searched '.', ...)` suivi de chaque dossier essayé | le chemin est relatif au *fichier source qui le déclare*, puis `-I`, puis le dossier courant |
| `#embed` d'un fichier binaire de mots | pas d'erreur, mais le tableau a **quatre éléments par mot** : chaque octet est un élément, et les valeurs sont des octets | utilisez `embedded` pour des mots |
| `embedded` d'un fichier texte | pas d'erreur, mais quatre caractères sont regroupés dans chaque mot | utilisez `#embed` |
| Écrire dans un tableau `embedded` | compile sans avertissement ; une erreur processeur `InvalidMemoryWrite` à l'exécution | `const embedded`, qui fait de l'écriture une erreur de compilation |
| Lier des fichiers objets compilés séparément depuis un autre dossier | l'assembleur ne trouve pas le fichier `embedded` | liez depuis le dossier où vous avez compilé, ou utilisez `--embed-paths=absolute` |
| `file-scope initializer = a function call` pour une table | `error: not a compile-time constant` | rendez les données constantes, ou remplissez-les dans `main` |
| Construire une table de valeurs de `sin` | fonctionne, et coûte de la ROM pour ce que fait une seule instruction | appelez `sin()` |
| Regrouper des tuiles dans un `int` signé et décaler à droite | fonctionne ; 7 instructions de gestion du signe par décalage | gardez les données compactées en `unsigned` |
| Mettre une tuile d'une carte `.tmx` dans la première image de la planche | chaque case vide est dessinée comme cette tuile, ou cette tuile ne se distingue jamais d'une case vide | laissez l'image 0 vide ; 0 signifie les deux |
| Un nom de couche dans `#tilemap` différent de celui de la carte, même par la casse | `error: #tilemap: ".../level.tmx" has no layer "walls"; it has "Sky", "Walls"` | copiez le nom depuis le message |
| Lire la carte sans `card_is_connected()` | une erreur processeur qui arrête le programme, quand la carte est absente | demandez d'abord, toujours |
| Traiter une signature entièrement nulle comme « pas de données » | une carte avec des données et une signature remise à zéro est « vide » selon la convention : ne la formatez que si vous voulez vraiment l'écraser | vérifiez toute la zone de sauvegarde avant de formater si la carte peut contenir des restes |
| Sauvegarder un pointeur, un pointeur de fonction ou un `enum` que vous pourriez renuméroter | la sauvegarde se charge et plante, ou signifie autre chose, dans la compilation suivante | sauvegardez des index et reconstruisez les pointeurs |
| Modifier `SaveV2` sur place en ajoutant un champ | les anciennes cartes sont lues comme des données corrompues (la longueur et la somme de contrôle des anciennes ne correspondent plus, elles sont donc dites endommagées : le joueur perd tout) | ajoutez `SaveV3`, un nouveau numéro de version, une migration, et gardez `SaveV2` |
| Écrire la carte à chaque trame | une écriture par trame dans un fichier : du gaspillage, et une fenêtre pour les dégâts | écrivez sur un événement |
| Lire la version et faire confiance aux données sans la longueur | une longueur endommagée fait sortir une boucle de somme de contrôle de l'enregistrement | validez la longueur avant la somme de contrôle |
| Utiliser l'organisation brute de la carte et les fichiers de la bibliothèque C sur la même carte | chacune voit les données de l'autre comme étrangères ou endommagées | une seule organisation par jeu |
| Ne tester la sauvegarde qu'avec une carte créée par le jeu | les chemins de migration, de dégâts et de carte étrangère ne s'exécutent jamais | fabriquez les cartes délicates (`cardtool.py`) et comparez le fichier avant et après |

## Compilez et lancez

Chaque programme se compile de la même façon, depuis `examples/ch13-data` (`export PATH` pour inclure v32cc, v32as, packrom, png2vircon et v32sim ; `Make.sh` est réécrit pour chaque programme, donc compilez-les un par un) :

```sh
$ python3 make_assets.py && python3 maptool.py assets/level.txt     # les graphismes et le niveau (tous deux versionnés)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=400 --input='RIGHT@20-200,A@60-62,A@140-142' \
      --screenshot-at=330 --screenshot-file=obj/tilemap-%d.png bin/tilemap.v32 </dev/null
```

`tiled.c` se compile de la même façon ; cette exécution marche vers la droite, saute sur une plate-forme et prend la capture ci-dessus :

```sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh
$ v32sim -r --fast --max-frames=400 --input='RIGHT@10-45,A@25-27' \
      --screenshot-at=150 --screenshot-file=obj/tiled-%d.png bin/tiled.v32 </dev/null
```

Les autres formats : ajoutez `-D MAP_FORMAT=1` (mots à plat), `2` (compacté) ou `3` (plages). Les cycles par trame : ajoutez `--frame-stats=obj/fs.csv --frame-stats-skip=250` et lisez la ligne `cpu.cycles` du rapport qu'affiche v32sim. `where.c`, `embed.c` et `tables.c` se compilent de la même façon et n'ont besoin d'aucune entrée (`tables.c` prend `RIGHT` pour changer de niveau).

Les programmes de carte mémoire :

```sh
$ python3 cardtool.py new card.memc                                  # une carte vide
$ v32cc -D TEST_HOOKS=1 slots.c -o obj/slots.asm --rom-xml obj/slots.xml && ./Make.sh
$ v32sim -r --fast --max-frames=150 -M card.memc \
      --input='A@10-11,A@20-21,A@30-31,A@40-41,B@50-51,START@60-61' bin/slots.v32 </dev/null    # première exécution
$ python3 cardtool.py dump card.memc
$ v32sim -r --fast --max-frames=60 -M card.memc --screenshot-at=10 --screenshot-file=obj/again-%d.png bin/slots.v32 </dev/null   # deuxième exécution
$ python3 cardtool.py v1 card.memc 1                                 # créer un emplacement à l'ancien format ; aussi : damage, newer, foreign, layout
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh
```

Les tailles citées dans ce chapitre sont les tailles des fichiers `.vbin` de v32as divisées par 4, et `--print-kept` pour les données. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

## Aide-mémoire

| Je veux | J'écris |
|---|---|
| une table en ROM | `const int t[ N ] = { ... };` |
| une table de chaînes en ROM | `const char* const t[] = { "a", "b" };` |
| une table de structures, par nom de champ | `const Info t[] = { { .name = "x", .speed = 2.0 }, ... };` |
| un fichier de mots en ROM | `const embedded int data[] = "path/file.bin";` |
| une couche d'une carte Tiled | `#tilemap NAME "level.tmx" "Layer"`, ou `"layer.vmap" WIDTH HEIGHT`, puis `NAME[ y ][ x ]`, `NAME_WIDTH`, `NAME_HEIGHT` |
| un fichier d'octets, un par élément | `const char data[] = {` saut de ligne `#embed "path/file.txt"` saut de ligne `};` |
| seulement une partie, avec un terminateur | `#embed "f" limit( 4 ) suffix( , 0 )` |
| comment est écrit le chemin d'un fichier inclus | `--embed-paths=auto|absolute|relative|name` |
| la longueur d'une table | `sizeof( t ) / sizeof( t[ 0 ] )` |
| la taille d'une structure sur la carte | `sizeof( Save )` (mots) |
| une vérification de la carte | `card_is_connected()`, puis `card_is_empty()`, puis `card_signature_matches( &sig )` |
| un bloc de la carte | `card_read_data( &dest, offset, size )`, `card_write_data( &src, offset, size )` |
| des fichiers sur la carte | `--hosted`, `v32_card_use( "SIG" )` avant le premier `fopen` |
| ce qui est en ROM et en RAM | `v32cc x.c -o x.asm --print-kept` |
| un fichier de carte pour v32sim | `v32sim -r -M card.memc ...` |

## Idées pour aller plus loin

- **Faire défiler une carte plus grande.** Passez la carte à 400 colonnes et lisez-la au format compacté ; le coût du dessin ne change pas, puisque seules les colonnes visibles sont dessinées. Essayez `--print-kept` sur le format à plat à cette taille.
- **Une deuxième couche de tuiles.** Un arrière-plan de tuiles lentes et répétées dessiné en premier, avec sa propre carte compactée et une caméra qui avance à la moitié de la vitesse.
- **De la glace et des tapis roulants.** Un quatrième attribut, `TF_SLIPPERY`, et une ligne dans la table ; modifiez `update_player` pour le lire.
- **Sauvegarder la surcouche.** Mettez `taken[ MAP_W ]` (100 mots) dans un `Save`, augmentez la version, écrivez la migration depuis la version qui ne l'a pas, et voyez un niveau revenir avec les pièces déjà ramassées.
- **Une troisième version.** Ajoutez un champ à `SaveV2` de la bonne façon : `SaveV3`, `migrate_v2_to_v3`, un `payload_words` plus long, et une carte créée par `cardtool.py v1` qui migre deux fois.
- **Un emplacement de copie.** Copiez un emplacement dans un autre avec un `card_read_data` et un `card_write_data` de 64 mots.
- **Une carte d'éditeur plus grande.** Ouvrez `assets/level.tmx` dans un éditeur de cartes, portez-la à 100 colonnes de large, et donnez à `tiled.c` une caméra et le dessin des seules colonnes visibles.

---

← [12. Tutoriel : un scroller](12-tutorial-scroller.fr.md) · [Index](README.fr.md) · [14. Projets multi-fichiers et bibliothèques](14-multi-file-projects.fr.md) →

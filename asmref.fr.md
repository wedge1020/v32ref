[English](asmref.md) | [Español](asmref.es.md) | **Français**

# v32ref : référence du langage d'assemblage Vircon32

Un guide de référence rapide et dense, au format markdown, sur les détails du système
Vircon32 et les mnémoniques de son langage d'assemblage, pour vous aider dans le
développement.

Les informations de ce document s'appuient sur les documents officiels de spécification
de Vircon32 et sur le code source de Vircon32, et ont été vérifiées par recoupement avec
les sources du DesktopEmulator et des DevelopmentTools d'origine (`ComputerSoftware`) et
avec ExtendedDevTools/v32tools ([v32as], [v32cc], [v32sim], [v32opt], [v32cxx] ; voir
[Chaîne d'outils](#chaîne-doutils)). La plupart des images proviennent des documents de
spécification.

Ce document se base sur les DevTools Vircon32 **v26.11.05** ou ultérieurs ; les versions
plus anciennes présenteront des incohérences.

Conventions utilisées tout au long du document :

  * Vircon32 est une machine **32 bits adressée par mots** : il n'y a pas d'octets.
    Chaque adresse, pointeur, décalage, taille et quantité de ce document s'exprime en
    **mots de 32 bits** sauf mention contraire (les décalages dans les *fichiers*
    cartouche/VTEX/VSND de l'en-tête de la ROM font exception : ceux-là sont en
    octets).

  * Les entiers sont en complément à deux sur 32 bits ; les flottants sont en simple
    précision IEEE-754. Un registre contient l'un ou l'autre, sous forme de motif de bits :
    seule l'instruction que vous choisissez détermine comment il est interprété.

  * `DSTREG` est le registre placé dans le premier emplacement d'opérande (et, pour la
    plupart des instructions, aussi la destination) ; `SRCREG` est le registre du
    second emplacement ; `Immediate` est une constante qui suit le mot de
    l'instruction.

Cette référence fait partie de **v32ref** : la [présentation générale](README.fr.md) liste les
séries de tutoriels qui s'appuient sur elle ([v32as](v32as/README.fr.md), [v32lua](v32lua/README.fr.md), ...).

[v32lua]: https://github.com/wedge1020/v32lua
[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32sim]: https://github.com/wedge1020/v32sim
[v32opt]: https://github.com/wedge1020/v32opt
[v32cxx]: https://github.com/wedge1020/v32cxx

## Sommaire

  * [Ressources Internet](#ressources-internet)
  * [Chaîne d'outils](#chaîne-doutils)
  * [Aide-mémoire du système](#aide-mémoire-du-système)
  * [Syntaxe du langage d'assemblage](#syntaxe-du-langage-dassemblage)
  * [Directives de données de l'assembleur](#directives-de-données-de-lassembleur)
  * [Un programme minimal](#un-programme-minimal)
  * [Codes d'erreur du CPU](#codes-derreur-du-cpu)
  * [Jeu d'instructions Vircon32 : vue par catégorie](#jeu-dinstructions-vircon32--vue-par-catégorie)
  * [Jeu d'instructions Vircon32 : vue détaillée](#jeu-dinstructions-vircon32--vue-détaillée)
  * [Registres de Vircon32](#registres-de-vircon32)
    * [Registres à usage général](#registres-à-usage-général)
    * [Registres internes](#registres-internes)
    * [Opérations de pile](#opérations-de-pile)
    * [Opérations sur les chaînes](#opérations-sur-les-chaînes)
    * [Convention d'appel](#convention-dappel)
  * [Indicateurs de contrôle](#indicateurs-de-contrôle)
  * [Signaux de contrôle](#signaux-de-contrôle)
    * [Déroulement d'une trame](#déroulement-dune-trame)
  * [Carte de la mémoire de Vircon32](#carte-de-la-mémoire-de-vircon32)
  * [Ports d'E/S (IOPorts)](#ports-des-ioports)
    * [Disposition des ports d'E/S de Vircon32](#disposition-des-ports-des-de-vircon32)
    * [TIME](#time)
    * [RNG](#rng)
    * [GPU](#gpu)
      * [Commandes du GPU](#commandes-du-gpu)
      * [Commandes du port de mélange actif du GPU](#commandes-du-port-de-mélange-actif-du-gpu)
    * [SPU](#spu)
      * [Commandes du SPU](#commandes-du-spu)
      * [États des canaux du SPU](#états-des-canaux-du-spu)
    * [INPUT](#input)
    * [CARTRIDGE](#cartridge)
    * [MEMCARD](#memcard)
  * [Instructions de Vircon32](#instructions-de-vircon32)
  * [BIOS de Vircon32](#bios-de-vircon32)
    * [Texture du BIOS de Vircon32](#texture-du-bios)
    * [Police du BIOS de Vircon32](#police-du-bios)
  * [Spécifications binaires de Vircon32](#spécifications-binaires-de-vircon32)
    * [Format des instructions](#format-des-instructions)
    * [ROM V32 empaquetée](#rom-v32-empaquetée)
    * [VBIN assemblé](#vbin-assemblé)
    * [Texture VTEX](#texture-vtex)
    * [Son VSND](#son-vsnd)
    * [Fichier de carte mémoire](#fichier-de-carte-mémoire)
  * [Pièges et détails matériels](#pièges-et-détails-matériels)

## Ressources Internet

  * [Page d'accueil de Vircon32](https://www.vircon32.com/)
  * [Versions publiées de Vircon32](https://github.com/vircon32/ComputerSoftware/releases)
  * [Spécifications de Vircon32](https://github.com/vircon32/Vircon32Documents/tree/main/Specification/English/PDF%20documents) :
    * [Partie 1 : le système Vircon32](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%201%20-%20The%20Vircon32%20System.pdf)
    * [Partie 2 : architecture de la console](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%202%20-%20Console%20architecture.pdf)
    * [Partie 3 : le processeur (CPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%203%20-%20The%20processor%20\(CPU\).pdf)
    * [Partie 4 : la puce graphique (GPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%204%20-%20The%20graphics%20chip%20\(GPU\).pdf)
    * [Partie 5 : la puce sonore (SPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%205%20-%20The%20sound%20chip%20\(SPU\).pdf)
    * [Partie 6 : puces contrôleurs](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%206%20-%20Controller%20chips.pdf)
    * [Partie 7 : autres composants de la console](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%207%20-%20Other%20console%20components.pdf)
    * [Partie 8 : éléments externes](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%208%20-%20External%20elements.pdf)
    * [Partie 9 : formats de fichiers](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%209%20-%20File%20formats.pdf)
  * [Guides Vircon32](https://github.com/vircon32/Vircon32Documents/tree/main/Guides/English/PDF%20documents) :
    * [Compilateur C](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Guide%20for%20the%20C%20compiler.pdf)
    * [Fonctionnement de la console](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20How%20the%20console%20works.pdf)
    * [Créer des jeux](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20How%20to%20make%20games.pdf)
    * [Apprendre le C](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Learning%20C%20language.pdf)
    * [Assembleur](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Programming%20in%20assembly.pdf)
  * [GitHub de Vircon32](https://github.com/vircon32) :
    * [ComputerSoftware.git](https://github.com/vircon32/ComputerSoftware)
    * [ConsoleSoftware.git](https://github.com/vircon32/ConsoleSoftware)
    * [CommunityContent.git](https://github.com/vircon32/CommunityContent)

## Chaîne d'outils

| Outil       | Rôle                                                                     |
| ----------- | ------------------------------------------------------------------------ |
| `assemble`  | assembleur officiel : `.asm` vers `.vbin`                                |
| `compile`   | compilateur C officiel : `.c` vers `.asm`                                |
| `packrom`   | empaqueteur officiel : `.vbin` + textures + sons vers une cartouche `.v32` |
| [v32as]     | assembleur (portage en C, remplaçant direct de `assemble`, plus macros et extensions) |
| `v32asld`   | éditeur de liens pour les objets relogeables de `v32as -C` (fourni avec v32as) |
| [v32cc]     | compilateur C (dialecte d'origine et C ISO, compilation séparée, libc)   |
| [v32opt]    | optimiseur à lucarne (peephole) pour l'assembleur généré                 |
| [v32sim]    | débogueur/simulateur en mode texte (points d'arrêt, points de surveillance, captures d'écran) |
| [v32lua]    | compilateur Lua : `.lua` (ou cartouche PICO-8 / TIC-80) vers `.asm` + XML de cartouche |
| [v32cxx]    | transpileur de C++ vers C utilisable avec les compilateurs C de Vircon32 |

Le flux habituel est `compile` (ou de l'assembleur écrit à la main) vers `.asm`,
`assemble` vers `.vbin`, puis `packrom` vers une cartouche `.v32` (voir [ROM V32
empaquetée](#rom-v32-empaquetée)). `v32as -g` écrit un fichier `.debug` (adresse,
fichier, ligne, étiquette) que [v32sim] charge pour l'affichage au niveau source.

## Aide-mémoire du système

| Attribut                    | Valeur                            |
| --------------------------- | --------------------------------- |
| VirconVersion               | 1                                 |
| VirconRevision              | 0                                 |
| FramesPerSecond             | 60                                |
| CyclesPerSecond             | 15,000,000                        |
| CyclesPerFrame              | CyclesPerSecond / FramesPerSecond |
| ScreenWidth                 | 640                               |
| ScreenHeight                | 360                               |
| GPUTextureSize              | 1024x1024                         |
| GPUMaximumCartridgeTextures | 256                               |
| GPURegionsPerTexture        | 4096                              |
| GPUPixelCapacityPerFrame    | 9 * ScreenPixels                  |
| GPUClearScreenPenalty       | -0.50f                            |
| GPUScalingPenalty           | +0.15f                            |
| GPURotationPenalty          | +0.25f                            |
| SPUMaximumCartridgeSounds   | 1024                              |
| SPUMaximumCartridgeSamples  | 1024 * 1024 * 256                 |
| SPUMaximumBiosSamples       | 1024 * 1024 * 1                   |
| SPUSoundChannels            | 16                                |
| SPUSamplingRate             | 44,100                            |
| SPUSamplesPerFrame          | SPUSamplingRate / FramesPerSecond |
| MaximumCartridgeProgramROM  | 1024 * 1024 * 128                 |
| MaximumBiosProgramROM       | 1024 * 1024 * 1                   |
| RAMSize                     | 1024 * 1024 * 4                   |
| MemoryCardSize              | 1024 * 256                        |
| MemoryBusSlaves             | 4                                 |
| ControlBusSlaves            | 8                                 |
| GamepadPorts                | 4                                 |

REMARQUE : `RAMSize`, `MemoryCardSize` et les valeurs `MaximumProgramROM` sont
en **mots** (RAM : 4M mots = 16 Mo ; carte mémoire : 256k mots = 1 Mo ;
ROM de cartouche : 128M mots = 512 Mo). `CyclesPerFrame` vaut 250 000 et
`SPUSamplesPerFrame` vaut 735.

REMARQUE : les trois valeurs de « pénalité » du GPU ne sont pas une taille d'écran : voir [Budget
de pixels du GPU](#budget-de-pixels-du-gpu) pour la façon dont elles s'appliquent.

## Syntaxe du langage d'assemblage

Un fichier source est une suite de lignes ; chaque ligne contient une étiquette facultative,
une instruction ou une directive de données facultative, et un commentaire facultatif.

```
; un commentaire va de ';' jusqu'à la fin de la ligne
_label:                         ; les étiquettes commencent par '_' et finissent par ':'
    mov   R0, 0x10              ; MNÉMONIQUE  opérande, opérande
    out   GPU_Command, GPUCommand_ClearScreen
```

  * Les **étiquettes** commencent par un tiret bas (`_start`, `_draw_loop`), sont
    sensibles à la casse et représentent une *adresse de mot*. On peut les utiliser
    avant qu'elles soient définies. Une étiquette peut partager une ligne avec l'instruction
    qui la suit.

  * Les **mnémoniques**, les **noms de registres**, les noms de ports d'E/S, les constantes et
    `true`/`false` ne sont pas sensibles à la casse (`mov R0, R1`). Les en-têtes d'origine
    utilisent des mnémoniques en minuscules et des registres en majuscules. Les noms de ports d'E/S et
    les constantes (`GPU_Command`, `GPUCommand_ClearScreen`, ...) sont listés
    dans la section [Ports d'E/S](#ports-des-ioports).

  * **Registres** : `R0`-`R15` ; `R11`-`R15` peuvent aussi s'écrire `CR`,
    `SR`, `DR`, `BP`, `SP`. `IP`, `IR`, `IV` ne sont *pas* des registres du CPU (voir
    [Registres internes](#registres-internes)).

  * **Nombres** : décimaux (`42`, `-7`), hexadécimaux (`0x2A`) et à virgule
    flottante (`3.14`, `-0.25`). Un entier doit tenir sur 32 bits (`0xFFFFFFFF`
    vaut -1). Les littéraux caractères (`'A'`, un entier) et `true`/`false`
    (1/0) fonctionnent aussi. [v32as] ajoute les opérandes `0b1010`, `2Ah`, `#42` et `label +/-
    integer`, sauf s'il est lancé avec `--standard`.

  * **Les zéros en tête sont un piège** : l'assembleur officiel lit `0100` comme
    *le nombre décimal* 100, alors que [v32as] (sans `--standard`) le lit
    *en octal*. N'écrivez pas de zéros en tête.

  * Les **chaînes** s'écrivent entre guillemets doubles avec les séquences d'échappement `\n`, `\r`,
    `\t`, `\\`, `\'`, `\"` et `\xHH` (une séquence inconnue produit un avertissement).

  * **Préprocesseur** (officiel) : `%define   NAME  tokens`, `%undef`,
    `%ifdef`, `%ifndef`, `%else`, `%endif`, `%include  "file"`, `%error
    "msg"`, `%warning "msg"` (les noms de directives sont en minuscules). [v32as]
    ajoute les macros à paramètres, `%if`/`%elif`, `%assign`, `%macro`/`%rep`,
    les étiquettes `.local` et bien plus (voir son README). `%define` est la façon dont le code
    compilé nomme les variables en RAM (`%define global_x 0x00000010`) : un `%define`
    peut représenter n'importe quelle constante, pas seulement un nombre.

  * Il n'y a pas d'adressage relatif pour les sauts : `JMP`/`CALL`/`JT`/`JF`
    prennent une adresse absolue (étiquette, nombre ou registre).

### Taille des instructions et formes d'opérandes

Une instruction occupe **1 mot**, ou **2 mots** lorsqu'elle a un
*Immediate* (le second mot est la constante, voir [Format des
instructions](#format-des-instructions)). Une étiquette utilisée comme opérande est un
immédiat.

| Mnémoniques                                                  | Formes d'opérandes                         |
| ------------------------------------------------------------ | ------------------------------------------ |
| `HLT` `WAIT` `RET` `MOVS` `SETS`                             | aucune                                     |
| `PUSH` `POP` `CMPS` `CIF` `CFI` `CIB` `CFB` `NOT` `BNOT`     | `reg`                                      |
| `ISGN` `IABS` `FSGN` `FABS` `FLR` `CEIL` `ROUND` `SIN`       | `reg`                                      |
| `ACOS` `LOG`                                                 | `reg`                                      |
| `IEQ`..`ILE` `AND` `OR` `XOR` `SHL` `IADD`..`IMOD` `IMIN` `IMAX` | `reg, reg` ou `reg, integer`           |
| `FEQ`..`FLE` `FADD`..`FMOD` `FMIN` `FMAX`                    | `reg, reg` ou `reg, number`                |
| `ATAN2` `POW`                                                | `reg, reg` (**pas de forme immédiate**)    |
| `JMP` `CALL`                                                 | `reg` ou `address`                         |
| `JT` `JF`                                                    | `reg, reg` ou `reg, address`               |
| `LEA`                                                        | `reg, [reg]` ou `reg, [reg+integer]`       |
| `IN`                                                         | `reg, port`                                |
| `OUT`                                                        | `port, reg` ou `port, number`              |
| `MOV`                                                        | les 8 formes de [MOV](#mov)                |

Ce que le tableau implique et qu'on oublie facilement :

  * `PUSH` ne prend qu'un registre : pour empiler une constante, faites d'abord un `MOV`
    vers un registre.

  * `MOV` ne peut pas stocker un immédiat en mémoire, ne peut pas copier de mémoire
    à mémoire (utilisez [MOVS](#movs)), et ne peut pas prendre d'étiquette dans ses
    formes `[reg+offset]` : le décalage est un simple entier. Utilisez `MOV R1,
    _label` puis `[R1+n]`.

  * `LEA` ne prend que `[reg]` / `[reg+integer]` : pour obtenir l'adresse d'une étiquette,
    `use MOV Rn, _label`.

  * `ATAN2` et `POW` ont besoin de leurs deux valeurs dans des registres.

  * `[R+0]` et `[R]` sont la même instruction (l'assembleur encode
    `[R+0]` comme `[R]`).

  * **Immédiats flottants** : pour les instructions flottantes (`FEQ`..`FLE`,
    `FADD`..`FMOD`, `FMIN`, `FMAX`), un nombre donné comme immédiat est
    converti en motif de bits flottant par l'assembleur : `FADD R0, 1` ajoute
    `1.0`. Les instructions *entières* refusent un littéral flottant. `MOV R0,
    1.5` et `OUT GPU_DrawingScaleX, 2.0` stockent le motif de bits du
    flottant. Rappelez-vous qu'un littéral hexadécimal est toujours un motif de bits brut, jamais
    converti.

### Registres internes dans v32as (extension)

[v32as] permet à `MOV` de lire et d'écrire `IP`, `IR`, `IV` en se développant en une
seule instruction réelle : `MOV Rn, IP` (adresse de l'instruction suivante), `MOV
IP, Rn` (un saut), `MOV Rn, IR`, et `MOV IR, Rn` / `MOV  IV, Rn` (modifient
le mot d'instruction / l'immédiat suivant : ne fonctionne que pour du code exécuté depuis la
RAM). L'assembleur officiel ne les accepte pas.

## Directives de données de l'assembleur

| mot-clé  | forme                          | mots émis                                       |
| -------- | ------------------------------ | ----------------------------------------------- |
| integer  | `integer 1, -2, 0x10`          | un mot par valeur                               |
| float    | `float 1.5, -0.25, 3`          | un mot par valeur (`3` devient `3.0`)           |
| string   | `string "text\n"`              | un mot **par caractère**, puis un mot `0`       |
| pointer  | `pointer _a, _b`               | un mot par étiquette : son adresse              |
| datafile | `datafile "path/to/file.bin"`  | le contenu du fichier en mots little-endian     |

Séparez les valeurs par des virgules (pour créer un « tableau » de valeurs).

Extras de [v32as] (absents de l'assembleur officiel) : `zstring  "text"` range
quatre caractères par mot (premier caractère dans l'octet de poids faible, terminé
par zéro, dernier mot complété par des zéros), `global _name` / `extern _name` pour
lier des objets `v32as -C`, et `%tilemap _name "level.tmx" "Layer"` insère un
calque d'une carte Tiled sous la forme d'une étiquette et d'un mot par tuile,
ligne par ligne, avec les constantes `_name_WIDTH`, `_name_HEIGHT`,
`_name_TILE_WIDTH` et `_name_TILE_HEIGHT` (demande v32as 20261224-dev ou plus
récent). Il accepte aussi un `.vmap`, `%tilemap _name "layer.vmap" WIDTH [HEIGHT]`,
qui ne définit que les deux premières (demande v32as 20261229-dev ou plus récent).

À savoir :

  * Une `string` n'est **pas** une chaîne d'octets C : chaque caractère occupe un mot
    entier (c'est pourquoi les chaînes C sont des `int*` dans les en-têtes Vircon32).

  * La taille d'un `datafile` doit être un multiple de 4 octets.

  * Il n'y a pas de directive `org`, d'alignement ni de « réservation d'espace ».
    Les directives émettent des données **dans la ROM du programme**, donc les données étiquetées sont
    en lecture seule (écrire à une adresse CART lève `InvalidMemoryWrite`).
    Les variables modifiables doivent résider en RAM (`0x00000000`-`0x003FFFFF`)
    à des adresses que vous choisissez vous-même, généralement avec `%define` ;
    initialisez-les au démarrage, en copiant les valeurs initiales depuis la ROM avec
    [MOVS](#movs). La pile croît vers le bas depuis le haut de la RAM, donc placez
    les variables près du bas.

  * Le code et les données partagent un même flux : le premier mot du programme est le
    point d'entrée (l'exécution commence à `0x20000000`), donc placez votre code de démarrage
    en premier, et ne laissez jamais l'exécution déborder sur des données.

## Un programme minimal

Effacer l'écran en bleu foncé et afficher une ligne de texte avec la police du BIOS,
une fois par trame :

```
; hello.asm
_start:
    out   GPU_SelectedTexture, -1       ; la texture -1 est la texture du BIOS (police)
    out   GPU_ClearColor, 0xFF400000    ; les couleurs sont 0xAABBGGRR : opaque, bleu 0x40

_frame:
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R1, _text                     ; R1 = adresse du caractère suivant
    mov   R2, 100                       ; R2 = x du caractère suivant
    mov   R3, 100                       ; R3 = y

_next_char:
    mov   R0, [R1]                      ; un mot par caractère
    jf    R0, _done                     ; le 0 terminal termine la chaîne
    out   GPU_SelectedRegion, R0        ; police du BIOS : numéro de région = code du caractère
    out   GPU_DrawingPointX, R2
    out   GPU_DrawingPointY, R3
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R1, 1
    iadd  R2, 10                        ; chaque caractère du BIOS fait 10 pixels de large
    jmp   _next_char

_done:
    wait                                ; attend le début de la trame suivante
    jmp   _frame

_text:
    string "HELLO VIRCON32"
```

Compilation : `assemble  hello.asm` (ou `v32as hello.asm`) écrit `hello.vbin` ;
empaquetez-le avec `packrom` (une cartouche sans textures ni sons ne contient que le
programme, mais sa définition de ROM doit tout de même contenir les éléments `<textures>` et
`<sounds>`, vides) et lancez le fichier `.v32` dans un émulateur, ou dans [v32sim].

## Codes d'erreur du CPU

Erreurs d'exécution que génère Vircon32 :

| Valeur | Type                 | Description                             |
| ------ | -------------------- | --------------------------------------- |
| `0`   | `InvalidMemoryRead`  | lecture à un emplacement mémoire invalide |
| `1`   | `InvalidMemoryWrite` | écriture à un emplacement mémoire invalide |
| `2`   | `InvalidPortRead`    | lecture invalide d'un port en écriture seule |
| `3`   | `InvalidPortWrite`   | écriture invalide dans un port en lecture seule |
| `4`   | `StackOverflow`      | l'empilement dépasserait la borne inférieure de la mémoire |
| `5`   | `StackUnderflow`     | le dépilement dépasserait la borne supérieure de la mémoire |
| `6`   | `DivisionError`      | division par zéro                       |
| `7`   | `ArcCosineError`     | valeur indéfinie                        |
| `8`   | `ArcTangent2Error`   | valeur indéfinie                        |
| `9`   | `LogarithmError`     | valeur indéfinie                        |
| `10`  | `PowerError`         | valeur indéfinie                        |

Quand chacune se produit-elle ?

| Erreur               | Levée lorsque                                                    |
| -------------------- | ---------------------------------------------------------------- |
| `InvalidMemoryRead`  | lecture hors des quatre pages, ou au-delà de la fin d'une page   |
| `InvalidMemoryWrite` | écriture hors des pages, ou dans le BIOS ou CART (tous deux en lecture seule) |
| `InvalidPortRead`    | `IN` depuis un port en écriture seule (`GPU_Command`, `SPU_Command`, ...) |
| `InvalidPortWrite`   | `OUT` vers un port en lecture seule (`GPU_RemainingPixels`, `INP_*`, ...) |
| `StackOverflow`      | `PUSH`/`CALL` qui décrémenterait `SP` sous 0 (début de la RAM)   |
| `StackUnderflow`     | `POP`/`RET` après lequel `SP` dépasse la fin de la RAM           |
| `DivisionError`      | `IDIV`, `IMOD`, `FDIV` ou `FMOD` avec un diviseur nul            |
| `ArcCosineError`     | `ACOS` d'une valeur hors de l'intervalle -1.0 à 1.0              |
| `ArcTangent2Error`   | `ATAN2` avec les deux opérandes nuls                             |
| `LogarithmError`     | `LOG` de zéro ou d'une valeur négative                           |
| `PowerError`         | `POW` d'une base négative avec un exposant non entier            |

Notez que **la division flottante par zéro est une erreur, pas l'infini** : rien
dans le système ne produit d'infini ni de NaN par l'arithmétique. Protégez vos
diviseurs.

### Ce que fait le CPU en cas d'erreur

L'erreur n'est pas une exception que vous pouvez intercepter : le CPU enregistre l'état de la machine
dans des registres, réinitialise la pile, et saute au gestionnaire d'erreurs du BIOS,
qui affiche l'échec à l'écran et s'arrête.

| Registre | Reçoit                                                                     |
| -------- | -------------------------------------------------------------------------- |
| `R0`     | code d'erreur (la `Value` ci-dessus)                                       |
| `R1`     | adresse de l'instruction *suivant* celle qui a échoué (mot immédiat compris) |
| `R2`     | le mot de l'instruction fautive (`InstructionRegister`)                    |
| `R3`     | l'immédiat de l'instruction fautive (`ImmediateValue`)                     |
| `SP`/`BP`| réinitialisés à `0x003FFFFF`                                               |
| `IP`     | mis à `0x10000000` (gestionnaire d'erreurs du BIOS)                        |

Une instruction fautive ne se termine pas : sa destination reste
inchangée.

Détails sur la pile (`CALL` est un empilement et `RET` un dépilement) :

  * `PUSH`/`CALL` décrémentent d'abord `SP` ; c'est seulement si cela passe sous 0 que
    c'est un `StackOverflow`. Si `SP` pointe ailleurs (par exemple dans la ROM), l'écriture
    échoue simplement en `InvalidMemoryWrite`.

  * `POP`/`RET` lisent d'abord (une mauvaise adresse donne un `InvalidMemoryRead`),
    puis incrémentent `SP` ; un `SP` au-delà du dernier mot de la RAM est un
    `StackUnderflow`. Comme `SP` commence au dernier mot, un `RET` ou un
    `POP` sans rien d'empilé lit ce mot puis échoue avec
    `StackUnderflow`.

  * `PUSH SP` empile la valeur qu'avait `SP` *avant* la décrémentation.

Les mauvais sauts sont détectés tardivement : `JMP`/`CALL`/`JT`/`JF`/`RET` vers une
adresse illisible réussissent, et l'erreur est levée par la *lecture de l'instruction
suivante*. Dans ce cas `R1` contient l'adresse fautive plus un, et
`R2`/`R3` contiennent encore le mot et l'immédiat du `JMP` (l'instruction
précédente).

Après une erreur, la console abandonne le reste de la trame en cours : le
gestionnaire d'erreurs du BIOS commence à s'exécuter à la trame suivante.

## Jeu d'instructions Vircon32 : vue par catégorie

| branchement / contrôle | comparaison | données | logique | arithmétique | maths flottantes |
| ------------- | ----------- | ------------- | ------------- | ------------- | --------------- |
| [HLT](#hlt)   | [IEQ](#ieq) | [MOV](#mov)   | [NOT](#not)   | [IADD](#iadd) | [FLR](#flr)     |
| [WAIT](#wait) | [INE](#ine) | [LEA](#lea)   | [AND](#and)   | [ISUB](#isub) | [CEIL](#ceil)   |
| [JMP](#jmp)   | [IGT](#igt) | [PUSH](#push) | [OR](#or)     | [IMUL](#imul) | [ROUND](#round) |
| [CALL](#call) | [IGE](#ige) | [POP](#pop)   | [XOR](#xor)   | [IDIV](#idiv) | [SIN](#sin)     |
| [RET](#ret)   | [ILT](#ilt) | [IN](#in)     | [BNOT](#bnot) | [IMOD](#imod) | [ACOS](#acos)   |
| [JT](#jt)     | [ILE](#ile) | [OUT](#out)   | [SHL](#shl)   | [ISGN](#isgn) | [ATAN2](#atan2) |
| [JF](#jf)     | [FEQ](#feq) | [MOVS](#movs) |               | [IMIN](#imin) | [LOG](#log)     |
|               | [FNE](#fne) | [SETS](#sets) |               | [IMAX](#imax) | [POW](#pow)     |
|               | [FGT](#fgt) | [CMPS](#cmps) |               | [IABS](#iabs) |                 |
|               | [FGE](#fge) | [CIF](#cif)   |               | [FADD](#fadd) |                 |
|               | [FLT](#flt) | [CFI](#cfi)   |               | [FSUB](#fsub) |                 |
|               | [FLE](#fle) | [CIB](#cib)   |               | [FMUL](#fmul) |                 |
|               |             | [CFB](#cfb)   |               | [FDIV](#fdiv) |                 |
|               |             |               |               | [FMOD](#fmod) |                 |
|               |             |               |               | [FSGN](#fsgn) |                 |
|               |             |               |               | [FMIN](#fmin) |                 |
|               |             |               |               | [FMAX](#fmax) |                 |
|               |             |               |               | [FABS](#fabs) |                 |

Vous trouverez plus d'informations dans le document de spécification Section 3 : The
Processor (CPU).

## Jeu d'instructions Vircon32 : vue détaillée

Il existe 64 codes d'opération (opcodes) du CPU, que les instructions encodent sur 6 bits. Il ne peut
exister aucun opcode invalide. HLT est l'opcode 0 par sécurité : si une instruction vide ou invalide
est rencontrée, le CPU arrête l'exécution.

| opcode | binaire | mnémonique      | catégorie  | opérandes | description           |
| ------ | ------ | --------------- | ---------- | -------- | ---------------------- |
| 0x00   | 000000 | [HLT](#hlt)     | contrôle   | 0        | arrête le traitement   |
| 0x01   | 000001 | [WAIT](#wait)   | contrôle   | 0        | attend une nouvelle trame |
| 0x02   | 000010 | [JMP](#jmp)     | branchement | 1       | saut inconditionnel    |
| 0x03   | 000011 | [CALL](#call)   | branchement | 1       | appel de sous-programme |
| 0x04   | 000100 | [RET](#ret)     | branchement | 0       | retour de sous-programme |
| 0x05   | 000101 | [JT](#jt)       | branchement | 2       | saut si vrai (1)       |
| 0x06   | 000110 | [JF](#jf)       | branchement | 2       | saut si faux (0)       |
| 0x07   | 000111 | [IEQ](#ieq)     | comparaison | 2       | entier égal            |
| 0x08   | 001000 | [INE](#ine)     | comparaison | 2       | entier différent       |
| 0x09   | 001001 | [IGT](#igt)     | comparaison | 2       | entier supérieur       |
| 0x0A   | 001010 | [IGE](#ige)     | comparaison | 2       | entier supérieur ou égal |
| 0x0B   | 001011 | [ILT](#ilt)     | comparaison | 2       | entier inférieur       |
| 0x0C   | 001100 | [ILE](#ile)     | comparaison | 2       | entier inférieur ou égal |
| 0x0D   | 001101 | [FEQ](#feq)     | comparaison | 2       | flottant égal          |
| 0x0E   | 001110 | [FNE](#fne)     | comparaison | 2       | flottant différent     |
| 0x0F   | 001111 | [FGT](#fgt)     | comparaison | 2       | flottant supérieur     |
| 0x10   | 010000 | [FGE](#fge)     | comparaison | 2       | flottant supérieur ou égal |
| 0x11   | 010001 | [FLT](#flt)     | comparaison | 2       | flottant inférieur     |
| 0x12   | 010010 | [FLE](#fle)     | comparaison | 2       | flottant inférieur ou égal |
| 0x13   | 010011 | [MOV](#mov)     | données    | 2        | copie de données       |
| 0x14   | 010100 | [LEA](#lea)     | données    | 2        | charge l'adresse effective |
| 0x15   | 010101 | [PUSH](#push)   | données    | 1        | empile une donnée      |
| 0x16   | 010110 | [POP](#pop)     | données    | 1        | dépile une donnée      |
| 0x17   | 010111 | [IN](#in)       | données    | 2        | lit une donnée depuis un port |
| 0x18   | 011000 | [OUT](#out)     | données    | 2        | écrit une donnée vers un port |
| 0x19   | 011001 | [MOVS](#movs)   | données    | 0        | copie de chaîne        |
| 0x1A   | 011010 | [SETS](#sets)   | données    | 0        | remplissage de chaîne  |
| 0x1B   | 011011 | [CMPS](#cmps)   | données    | 1        | comparaison de chaîne  |
| 0x1C   | 011100 | [CIF](#cif)     | données    | 1        | entier vers flottant   |
| 0x1D   | 011101 | [CFI](#cfi)     | données    | 1        | flottant vers entier   |
| 0x1E   | 011110 | [CIB](#cib)     | données    | 1        | entier vers booléen    |
| 0x1F   | 011111 | [CFB](#cfb)     | données    | 1        | flottant vers booléen  |
| 0x20   | 100000 | [NOT](#not)     | logique    | 1        | NOT bit à bit          |
| 0x21   | 100001 | [AND](#and)     | logique    | 2        | AND bit à bit          |
| 0x22   | 100010 | [OR](#or)       | logique    | 2        | OR inclusif bit à bit  |
| 0x23   | 100011 | [XOR](#xor)     | logique    | 2        | XOR bit à bit          |
| 0x24   | 100100 | [BNOT](#bnot)   | logique    | 1        | NOT booléen            |
| 0x25   | 100101 | [SHL](#shl)     | logique    | 2        | décalage à gauche      |
| 0x26   | 100110 | [IADD](#iadd)   | arithmétique | 2      | addition entière       |
| 0x27   | 100111 | [ISUB](#isub)   | arithmétique | 2      | soustraction entière   |
| 0x28   | 101000 | [IMUL](#imul)   | arithmétique | 2      | multiplication entière |
| 0x29   | 101001 | [IDIV](#idiv)   | arithmétique | 2      | division entière       |
| 0x2A   | 101010 | [IMOD](#imod)   | arithmétique | 2      | modulo entier          |
| 0x2B   | 101011 | [ISGN](#isgn)   | arithmétique | 1      | inversion de signe entière |
| 0x2C   | 101100 | [IMIN](#imin)   | arithmétique | 2      | minimum entier         |
| 0x2D   | 101101 | [IMAX](#imax)   | arithmétique | 2      | maximum entier         |
| 0x2E   | 101110 | [IABS](#iabs)   | arithmétique | 1      | valeur absolue entière |
| 0x2F   | 101111 | [FADD](#fadd)   | arithmétique | 2      | addition flottante     |
| 0x30   | 110000 | [FSUB](#fsub)   | arithmétique | 2      | soustraction flottante |
| 0x31   | 110001 | [FMUL](#fmul)   | arithmétique | 2      | multiplication flottante |
| 0x32   | 110010 | [FDIV](#fdiv)   | arithmétique | 2      | division flottante     |
| 0x33   | 110011 | [FMOD](#fmod)   | arithmétique | 2      | modulo flottant        |
| 0x34   | 110100 | [FSGN](#fsgn)   | arithmétique | 1      | inversion de signe flottante |
| 0x35   | 110101 | [FMIN](#fmin)   | arithmétique | 2      | minimum flottant       |
| 0x36   | 110110 | [FMAX](#fmax)   | arithmétique | 2      | maximum flottant       |
| 0x37   | 110111 | [FABS](#fabs)   | arithmétique | 1      | valeur absolue flottante |
| 0x38   | 111000 | [FLR](#flr)     | maths flottantes | 1  | partie entière inférieure (floor) |
| 0x39   | 111001 | [CEIL](#ceil)   | maths flottantes | 1  | partie entière supérieure (ceiling) |
| 0x3A   | 111010 | [ROUND](#round) | maths flottantes | 1  | arrondi flottant       |
| 0x3B   | 111011 | [SIN](#sin)     | maths flottantes | 1  | sinus flottant         |
| 0x3C   | 111100 | [ACOS](#acos)   | maths flottantes | 1  | arc cosinus flottant   |
| 0x3D   | 111101 | [ATAN2](#atan2) | maths flottantes | 2  | arc tangente flottante |
| 0x3E   | 111110 | [LOG](#log)     | maths flottantes | 1  | logarithme naturel flottant |
| 0x3F   | 111111 | [POW](#pow)     | maths flottantes | 2  | puissance flottante    |

Vous trouverez plus d'informations dans le document de spécification Section 3 : The
Processor (CPU).

## Registres de Vircon32

Vircon32 possède 16 registres à usage général et 3 registres internes.

Les registres à usage général peuvent contenir soit un **entier**, soit une valeur
**à virgule flottante** ; c'est l'instruction qui opère sur eux qui en décide
(un registre n'a pas de type). Tous font 32 bits.

`R11`-`R13` sont utilisés implicitement par [MOVS](#movs), [SETS](#sets) et
[CMPS](#cmps), et `R14`/`R15` par les instructions de pile ([PUSH](#push),
[POP](#pop), [CALL](#call), [RET](#ret)) ; évitez d'y conserver d'autres valeurs
à travers ces instructions. À la réinitialisation, `SP` et `BP` valent tous deux
`0x003FFFFF`, le dernier mot de la RAM. L'assembleur accepte indifféremment `R11`-`R15` ou
leurs noms d'alias.

### Registres à usage général

| Registre | Binaire | Alias | Description                 |
| -------- | ------ | ----- | ---------------------------- |
| `R0`     | `0000` |       |                              |
| `R1`     | `0001` |       |                              |
| `R2`     | `0010` |       |                              |
| `R3`     | `0011` |       |                              |
| `R4`     | `0100` |       |                              |
| `R5`     | `0101` |       |                              |
| `R6`     | `0110` |       |                              |
| `R7`     | `0111` |       |                              |
| `R8`     | `1000` |       |                              |
| `R9`     | `1001` |       |                              |
| `R10`    | `1010` |       |                              |
| `R11`    | `1011` | `CR`  | chaînes : registre de compte |
| `R12`    | `1100` | `SR`  | chaînes : registre source    |
| `R13`    | `1101` | `DR`  | chaînes : registre destination |
| `R14`    | `1110` | `BP`  | pile : pointeur de base (base) |
| `R15`    | `1111` | `SP`  | pile : pointeur de pile (sommet) |

### Registres internes

Les registres internes de Vircon32 servent au fonctionnement du système
et ne sont pas directement accessibles à l'utilisateur par la programmation. Certains
de ces registres peuvent être influencés par les actions effectuées.

| Registre              | Description                                   |
| --------------------- | --------------------------------------------- |
| `InstructionPointer`  | adresse où le CPU lit l'instruction suivante  |
| `InstructionRegister` | contient la dernière instruction lue (en cours d'exécution) |
| `ImmediateValue`      | si `immflag` est positionné, cette valeur est placée ici |

Les instructions de **branchement** ([JMP](#jmp), [CALL](#call), [RET](#ret),
[JT](#jt), [JF](#jf)) redirigent le flux du programme en modifiant le
**InstructionPointer** (au lieu de simplement passer à l'instruction suivante de la
séquence). Au moment où une instruction s'exécute, l'InstructionPointer
pointe déjà après elle (et après son mot immédiat, s'il y en a un) : c'est
l'adresse que [CALL](#call) sauvegarde.

Toute instruction qui accepte une valeur **Immediate** la charge dans ce
registre interne **ImmediateValue**.

Lors d'une [erreur du CPU](#codes-derreur-du-cpu), ce sont les trois registres internes qui
sont rapportés dans `R1`-`R3`.

### Opérations de pile

La pile est une technique pratique et très utilisée sur le CPU. Elle repose
sur le suivi d'une région de mémoire autrement inutilisée (ou gérée avec soin pour éviter
les conflits), généralement située à la fin d'une plage adressable de
RAM. Elle a deux composantes : la base de la pile et le sommet de la
pile.

Lorsque vous faites un [PUSH](#push) d'un élément sur la pile, le registre pointeur de pile
(**SP**) est décrémenté d'un mot, et la valeur voulue est stockée à
l'emplacement mémoire qu'il contient.

Lorsque vous faites un [POP](#pop) d'un élément de la pile, la valeur en mémoire à
l'emplacement courant contenu dans le registre pointeur de pile (**SP**) est
lue, puis le registre pointeur de pile (**SP**) est incrémenté d'un
mot.

Ainsi, **SP pointe toujours sur le mot empilé le plus récemment**. SP commence à
`0x003FFFFF` (le dernier mot de la RAM) et est décrémenté *avant* le
stockage, donc le premier empilement atterrit en `0x003FFFFE`. [CALL](#call) empile
l'adresse de l'instruction suivante, et [RET](#ret) la dépile dans
l'InstructionPointer. Aucune instruction ne touche `BP` : ce n'est qu'une convention
pour les cadres de pile (voir [Convention d'appel](#convention-dappel)).

### Opérations sur les chaînes

Pour un petit sous-ensemble d'instructions, généralement destinées à des opérations
de type chaîne (au sens du C : une chaîne est un tableau de valeurs individuelles),
les registres CR/SR/DR peuvent servir à faciliter des opérations itératives sur
des données.

Les trois instructions qui utilisent cette fonctionnalité sur Vircon32 sont
[MOVS](#movs), [SETS](#sets) et [CMPS](#cmps).

| Registre | Rôle                 | MOVS            | SETS            | CMPS            |
| -------- | -------------------- | --------------- | --------------- | --------------- |
| `CR`     | compte (`R11`)       | nombre de répétitions | nombre de répétitions | nombre de répétitions |
| `SR`     | source (`R12`)       | adresse source  | **valeur** à stocker | adresse de référence pour la comparaison |
| `DR`     | destination (`R13`)  | adresse de destination | adresse de destination | adresse comparée |

Usage typique (copier 100 mots, puis en effacer 50) :

```
    mov   SR, _source            ; adresse d'où copier
    mov   DR, 0x00000100         ; adresse où copier
    mov   CR, 100                ; nombre de mots
    movs

    mov   SR, 0                  ; la valeur à stocker
    mov   DR, 0x00000200
    mov   CR, 50
    sets
```

Les instructions laissent `SR`, `DR` et `CR` modifiés (avancés et décomptés),
donc rechargez-les avant chaque utilisation. Un `CR` de 0 (ou négatif) déplace
tout de même **un** mot, et non aucun : protégez les opérations de longueur nulle
par un [JF](#jf) préalable.

### Convention d'appel

Le langage d'assemblage n'a pas de notion de fonction ; [CALL](#call) et
[RET](#ret) ne font que sauvegarder et restaurer l'adresse de retour. Le compilateur C
d'origine (et [v32cc]) suivent cette convention, que l'assembleur écrit à la main
devrait partager pour pouvoir appeler du code compilé et être appelé par lui :

  * `R0`-`R10` sont des temporaires ; la **valeur de retour revient dans `R0`**.
  * **Aucun registre ne survit à un appel.** L'appelant sauvegarde tout ce dont il a encore besoin
    (dans son propre cadre) ; l'appelé n'a jamais rien à sauvegarder.
  * Les arguments sont passés sur la pile. L'appelant réserve de l'espace, stocke
    l'argument *i* en `[SP+i]` et appelle. Dans l'appelé, avec le prologue
    standard, l'argument *i* est en `[BP+2+i]`, l'adresse de retour en `[BP+1]`,
    et les variables locales en `[BP-1]` et en dessous.
  * Cadre : `push BP` / `mov BP, SP` / `isub SP, N` ; épilogue : `mov SP, BP` /
    `pop BP` / `ret`. L'appelant libère l'espace de ses arguments après l'appel.
  * Une fonction qui renvoie une structure reçoit un premier argument caché : un pointeur
    vers le tampon de l'appelant.
  * Tout est un mot : `char`, `short`, `int` et les pointeurs occupent tous un
    mot (`sizeof(int) == 1`). Dans le dialecte d'origine, `NULL` vaut `-1`, donc un
    pointeur non initialisé (0) n'est *pas* nul.

```
; int add(int a, int b)
_add:
    push  BP
    mov   BP, SP
    mov   R0, [BP+2]            ; a
    mov   R1, [BP+3]            ; b
    iadd  R0, R1                ; résultat dans R0
    mov   SP, BP
    pop   BP
    ret

; ... appelant : add(3, 4)
    isub  SP, 2                 ; place pour deux arguments
    mov   R0, 3
    mov   [SP], R0
    mov   R0, 4
    mov   [SP+1], R0
    call  _add
    iadd  SP, 2                 ; le résultat est dans R0
```

Le code de démarrage de [v32cc] est `call main` suivi de `hlt`.

## Indicateurs de contrôle

Les indicateurs de contrôle du CPU arrêtent le CPU dans des situations précises, interrompant
le fonctionnement normal.

| Nom        | Description                         |
| ---------- | ----------------------------------- |
| `HaltFlag` | arrête le CPU jusqu'à une réinitialisation ou une remise sous tension |
| `WaitFlag` | arrête le CPU jusqu'au début de la trame suivante |

Les indicateurs valent 0 lorsqu'ils sont réinitialisés, 1 lorsqu'ils sont positionnés.

## Signaux de contrôle

| signal   | description                                                       |
| -------- | ----------------------------------------------------------------- |
| `Reset`  | indicateurs Halt/Wait et registres réinitialisés ; BP, SP = `0x003FFFFF`, IP = `0x10000004` (démarrage du BIOS) |
| `Frame`  | l'indicateur Wait est réinitialisé                                |
| `Cycle`  | si des indicateurs de contrôle sont positionnés, ne fait rien ; sinon, exécute un cycle d'instruction |

Une réinitialisation (et la mise sous tension) met `R0`-`R15` à zéro (sauf `SP`/`BP`),
**remet toute la RAM à zéro**, réinitialise le générateur aléatoire, les compteurs de la minuterie, le GPU et
le SPU aux valeurs par défaut de leurs tableaux de ports, et sélectionne la manette 0. Elle ne
touche ni à la cartouche, ni à la carte mémoire, ni aux manettes connectées.

### Déroulement d'une trame

La console s'exécute une trame à la fois (60 par seconde) :

  1. **Début de trame** : les compteurs de la minuterie avancent (`TIM_FrameCounter`
     incrémenté, `TIM_CycleCounter` = 0, l'horloge avance toutes les 60 trames), l'indicateur
     d'attente du CPU est effacé, le `GPU_RemainingPixels` du GPU est rechargé,
     le SPU produit l'audio de cette trame et fait avancer ses canaux, et les
     états des manettes pour cette trame sont figés.
  2. **Exécution du CPU** : les instructions s'exécutent, une par cycle (le compteur de cycles est
     incrémenté *avant* chacune), jusqu'à ce que `CyclesPerFrame` = 250 000 cycles se soient
     écoulés, ou que le CPU exécute [WAIT](#wait) ou [HLT](#hlt), ou qu'une erreur du CPU
     se produise. Une trame qui se termine plus tôt ne rallonge pas la suivante.
  3. **Fin de trame** : une carte mémoire modifiée est réécrite dans son fichier.

Deux conséquences : un programme qui passe plus de 250 000 cycles entre deux
`WAIT` manque la cadence de 60 FPS (le travail déborde sur la trame
suivante), et tout ce qu'un programme fait pendant une trame (dessin, commandes
sonores) est vu comme un seul lot.

## Carte de la mémoire de Vircon32

| Nom                             | Adresse    | Description                           |
| ------------------------------- | ---------- | ------------------------------------- |
| RAMFirstAddress                 | 0x00000000 | mémoire en lecture/écriture (16 Mo, 4 Mmots) |
| adresse initiale de la pile     | 0x003FFFFF | valeur de SP/BP à la réinitialisation (croît vers le bas) |
| dernière adresse de la RAM      | 0x003FFFFF | dernier décalage adressable de la RAM |
| BiosProgramROMFirstAddress      | 0x10000000 | BIOS de Vircon32 (4 Mo, 1 Mmot)       |
| adresse du gestionnaire d'erreurs du BIOS | 0x10000000 | début de la logique du gestionnaire d'erreurs |
| adresse de démarrage du programme du BIOS | 0x10000004 | début de la logique principale du BIOS |
| dernière adresse du BIOS        | 0x100FFFFF | dernier décalage adressable du BIOS   |
| CartridgeProgramROMFirstAddress | 0x20000000 | premier décalage de CART (512 Mo, 128 Mmots) |
| dernière adresse de CART        | 0x27FFFFFF | dernier décalage adressable de CART   |
| MemoryCardRAMFirstAddress       | 0x30000000 | premier décalage de MEMCARD (1 Mo, 256 kmots) |
| dernière adresse de MEMCARD     | 0x3003FFFF | dernier décalage adressable de MEMCARD |

La page est sélectionnée par les **bits d'adresse 28-29** (`0` RAM, `1` BIOS, `2`
CART, `3` MEMCARD) ; les bits 30-31 sont ignorés, donc `0x40000000` se lit comme
`0x00000000`, `0x90000000` comme `0x10000000`, et ainsi de suite. Les 28 bits
restants sont le décalage dans la page ; un mot au-delà de la fin du contenu de la
page est un accès invalide. Les pages BIOS et CART ne sont pas plus grandes que
la ROM de programme chargée (un programme qui lit au-delà de son propre dernier mot obtient
`InvalidMemoryRead`). La RAM et la carte mémoire sont en lecture/écriture ; **le BIOS et
CART sont en lecture seule** (une écriture lève `InvalidMemoryWrite`). Sans
cartouche ou carte mémoire insérée, la page correspondante n'est pas accessible, voir
`CAR_Connected` et `MEM_Connected`. Le programme s'exécute directement depuis la
page CART, donc un `LEA`/`MOV` d'une étiquette de code ou de données donne une adresse en
`0x2xxxxxxx`.

# Ports d'E/S (IOPorts)

## Disposition des ports d'E/S de Vircon32

| Adresse | ID Vircon32                 | Description                |
| ------- | --------------------------- | -------------------------- |
| `0x000` | [TIM_FirstPort](#time)      | fonctions liées au temps   |
| `0x100` | [RNG_FirstPort](#rng)       | générateur de nombres aléatoires |
| `0x200` | [GPU_FirstPort](#gpu)       | graphismes                 |
| `0x300` | [SPU_FirstPort](#spu)       | traitement du son          |
| `0x400` | [INP_FirstPort](#input)     | entrées (manettes de jeu)  |
| `0x500` | [CAR_FirstPort](#cartridge) | interface de la cartouche  |
| `0x600` | [MEM_FirstPort](#memcard)   | carte mémoire              |

REMARQUE : le `Mode` d'accès est l'un de `R` (lecture), `W` (écriture) ou `R/W` (lecture et
écriture)

## TIME

| Mode | Port    | Nom                | Description                  |
| ---- | ------- | ------------------ | ---------------------------- |
| `R`  | `0x000` | `TIM_CurrentDate`  | obtient la date actuelle     |
| `R`  | `0x001` | `TIM_CurrentTime`  | obtient l'heure actuelle     |
| `R`  | `0x002` | `TIM_FrameCounter` | obtient le nombre de trames actuel |
| `R`  | `0x003` | `TIM_CycleCounter` | obtient le nombre de cycles actuel |

Vous trouverez plus d'informations dans le document de spécification Section 7 : Other
Console Components.

  * `TIM_CurrentDate` : l'année dans les 16 bits de poids fort, les **jours écoulés dans l'année**
    dans les 16 bits de poids faible : **0 est le 1er janvier**, 31 le 1er février. Elle avance
    à minuit, et repasse au jour 0 de l'année suivante.
  * `TIM_CurrentTime` : secondes écoulées depuis 00:00 du jour en cours (0-86399).
  * `TIM_FrameCounter` : trames écoulées depuis la mise sous tension ou la réinitialisation (60 par seconde). Le
    compteur est incrémenté *au début d'une trame*, il vaut donc **1** pendant toute la
    première trame d'exécution.
  * `TIM_CycleCounter` : cycles écoulés **dans la trame en cours**. Il est
    incrémenté avant l'exécution de chaque instruction (chaque instruction, et chaque mot
    d'un [MOVS](#movs)/[SETS](#sets)/[CMPS](#cmps), compte pour un cycle), donc la première
    instruction d'une trame lit **1**. Il repart de 0 à chaque trame. Un
    [WAIT](#wait) consomme le reste de la trame.

Un programme dispose de `CyclesPerFrame` = 250 000 cycles par trame pour faire son
travail ; utilisez [WAIT](#wait) une fois par trame pour cadencer une boucle de jeu à 60 FPS.

### format binaire

![Représentation binaire de la date et de l'heure V32](images/V32_datetime.png)

### exemple : obtenir le nombre de trames actuel

```
    IN R0,  TIM_FrameCounter    ; charge le nombre de trames actuel dans R0
```

## RNG

| Mode  | Port    | Nom                | Description                     |
| ----- | ------- | ------------------ | ------------------------------- |
| `R`   | `0x100` | `RNG_CurrentValue` | obtient une valeur pseudo-aléatoire du générateur |
| `W`   | `0x100` | `RNG_CurrentValue` | initialise (graine) le générateur de nombres aléatoires |

Le générateur est un générateur congruentiel linéaire (les constantes `minstd_rand`
de C++11) : la valeur lue est la valeur *courante*, après quoi le
générateur avance avec `next  =  (current  * 48271)  mod  2147483647`.
Par conséquent :

  * après une réinitialisation, les premières valeurs lues sont `1, 48271, 182605794, 1291394886,
    1914720637, 2078669041, ...` (la valeur initiale est 1) ;
  * chaque valeur est comprise entre 1 et 2147483646 (jamais négative, jamais 0) ;
  * écrire une graine fixe la valeur courante, avec son bit de signe effacé ; une graine de
    `0` est ignorée (elle bloquerait le générateur à 0). Avec la graine 12345,
    les lectures suivantes donnent `12345, 595905495, 1558181227, ...` ;
  * les bits de poids faible d'un générateur congruentiel sont faibles : préférez un `IMOD` par une petite valeur à un `AND`
    avec un masque.

## GPU

| Mode  | Port    | Nom                   | valeur initiale | min      | max       |
| ----- | ------- | --------------------- | -------------- | --------- | --------- |
| `W`   | `0x200` | `GPU_Command`         | `n/a`          | `0x10`    | `0x14`    |
| `R`   | `0x201` | `GPU_RemainingPixels` | `2073600`      | `-1`      | `2073600` |
| `R/W` | `0x202` | `GPU_ClearColor`      | `0xFF000000`   | `range`   | `range`   |
| `R/W` | `0x203` | `GPU_MultiplyColor`   | `0xFFFFFFFF`   | `range`   | `range`   |
| `R/W` | `0x204` | `GPU_ActiveBlending`  | `0x20 (alpha)` | `0x20`    | `0x22`    |
| `R/W` | `0x205` | `GPU_SelectedTexture` | `-1 (BIOS)`    | `-1`      | `255*`    |
| `R/W` | `0x206` | `GPU_SelectedRegion`  | `0`            | `0`       | `4095`    |
| `R/W` | `0x207` | `GPU_DrawingPointX`   | `0`            | `-1000`   | `1640`    |
| `R/W` | `0x208` | `GPU_DrawingPointY`   | `0`            | `-1000`   | `1360`    |
| `R/W` | `0x209` | `GPU_DrawingScaleX`   | `1.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20A` | `GPU_DrawingScaleY`   | `1.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20B` | `GPU_DrawingAngle`    | `0.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20C` | `GPU_RegionMinX`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20D` | `GPU_RegionMinY`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20E` | `GPU_RegionMaxX`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20F` | `GPU_RegionMaxY`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x210` | `GPU_RegionHotspotX`  | `0`            | `-1024`   | `2047`    |
| `R/W` | `0x211` | `GPU_RegionHotspotY`  | `0`            | `-1024`   | `2047`    |

REMARQUE : `range` désigne toute la plage RGBA possible. Les couleurs sont
`0xAABBGGRR` (voir [Format binaire des couleurs du GPU](#format-binaire-des-couleurs-du-gpu)),
donc la couleur d'effacement initiale `0xFF000000` est un noir opaque.

REMARQUE : **les écritures ne lèvent jamais d'erreur pour une mauvaise valeur** : les valeurs hors plage
sont soit *bornées*, soit *ignorées* (le port garde son ancienne valeur), comme
suit.

| Port                                  | Une mauvaise valeur est...                                 |
| ------------------------------------- | ---------------------------------------------------------- |
| `GPU_Command`                         | ignorée si ce n'est pas l'une des cinq commandes           |
| `GPU_ActiveBlending`                  | ignorée si elle n'est pas dans 0x20-0x22                   |
| `GPU_SelectedTexture`                 | ignorée si elle est inférieure à -1 ou ne correspond pas à une texture existante de la cartouche |
| `GPU_SelectedRegion`                  | ignorée si elle est hors de 0-4095                         |
| `GPU_DrawingPointX` / `Y`             | bornée à -1000..1640 / -1000..1360                         |
| `GPU_DrawingScaleX` / `Y`, `GPU_DrawingAngle` | bornée à -1024.0..1024.0 ; NaN et l'infini sont ignorés |
| `GPU_RegionMinX/Y`, `GPU_RegionMaxX/Y`| bornée à 0..1023                                           |
| `GPU_RegionHotspotX` / `Y`            | bornée à -1024..2047                                       |

Ce sont ces mêmes plages qui expliquent les bornes du tableau ci-dessus. (Seul
`GPU_RemainingPixels` refuse une écriture, avec `InvalidPortWrite`, et
`GPU_Command` une lecture, avec `InvalidPortRead`.)

REMARQUE : `GPU_DrawingScaleX`, `GPU_DrawingScaleY` et `GPU_DrawingAngle` sont des
**flottants** (écrivez leur motif de bits : `OUT  GPU_DrawingScaleX, 2.0`) ; l'angle
est en radians, et comme l'axe Y de l'écran croît vers le bas, un angle positif
tourne dans le **sens des aiguilles d'une montre**. Une échelle négative retourne l'image. Tous les autres
ports du GPU sont des entiers. Les coordonnées sont en pixels depuis le coin
supérieur gauche de l'écran de 640x360, et peuvent se trouver en dehors (le dessin est
découpé).

REMARQUE : pour certaines ressources, comme les `textures`, la borne supérieure dépend
du nombre de textures configurées pour la cartouche. Cette valeur indique
le maximum technique possible. Sans textures CART, ou sans CART chargée,
on est limité au BIOS.

Vous trouverez plus d'informations dans le document de spécification Part 4 : The
Graphics Chip (GPU).

### Commandes du GPU

Commandes qu'on peut envoyer au GPU :

| Valeur | Nom                               | Description                         |
| ------ | --------------------------------- | ----------------------------------- |
| `0x10` | `GPUCommand_ClearScreen`          | efface l'écran avec la couleur courante |
| `0x11` | `GPUCommand_DrawRegion`           | dessine une région : sans rotation, sans zoom |
| `0x12` | `GPUCommand_DrawRegionZoomed`     | dessine une région : sans rotation, avec zoom |
| `0x13` | `GPUCommand_DrawRegionRotated`    | dessine une région : avec rotation, sans zoom |
| `0x14` | `GPUCommand_DrawRegionRotozoomed` | dessine une région : avec rotation, avec zoom |

### Commandes du port de mélange actif du GPU

Mélange actif :

| Valeur | Nom                        | Description                                  |
| ------ | -------------------------- | -------------------------------------------- |
| `0x20` | `GPUBlendingMode_Alpha`    | par défaut : canal alpha comme transparence  |
| `0x21` | `GPUBlendingMode_Add`      | addition des couleurs : effet de lumière, « densité linéaire - » (linear dodge) |
| `0x22` | `GPUBlendingMode_Subtract` | soustraction des couleurs : effet d'ombre, « différence » |

### Format binaire des couleurs du GPU

![Représentation binaire d'une couleur du GPU V32](images/V32_GPU_color.png)

| 31-24 | 23-16 | 15-8  | 7-0   |
| ----- | ----- | ----- | ----- |
| alpha | bleu  | vert  | rouge |

Chaque composante peut prendre une valeur de 0x00 à 0xFF (0-255). Les
couleurs s'*écrivent* par convention RGBA, mais comme les mots sont en little
endian, la valeur réelle est **`0xAABBGGRR`** : le rouge est l'octet de *poids le plus faible*.
Par exemple :

| couleur     | valeur       |
| ----------- | ------------ |
| noir        | `0xFF000000` |
| blanc       | `0xFFFFFFFF` |
| rouge       | `0xFF0000FF` |
| vert        | `0xFF00FF00` |
| bleu        | `0xFFFF0000` |
| transparent | alpha `0x00` |

`GPU_MultiplyColor` multiplie chaque composante de chaque pixel dessiné
(le blanc, `0xFFFFFFFF`, est neutre ; utilisez-le pour teinter ou faire un fondu, par exemple
`0x80FFFFFF` dessine à moitié transparent).

### Textures et régions du GPU

Une texture est une image de 1024x1024 conservée par le GPU (jusqu'à 256 proviennent de la
cartouche ; la texture **-1** est la texture du BIOS). Rien n'est dessiné directement
depuis une texture : vous définissez d'abord une **région** (un rectangle de celle-ci, plus un
point d'ancrage (hotspot)), puis vous la sélectionnez et la dessinez :

```
    out   GPU_SelectedTexture, 0       ; texture 0 de la cartouche
    out   GPU_SelectedRegion,  5       ; région 5 de cette texture (0-4095)
    out   GPU_RegionMinX,      0       ; le rectangle, bornes incluses
    out   GPU_RegionMinY,      0
    out   GPU_RegionMaxX,      31
    out   GPU_RegionMaxY,      31
    out   GPU_RegionHotspotX,  16      ; le point de la région placé au
    out   GPU_RegionHotspotY,  16      ; point de dessin (ici : son centre)
    out   GPU_DrawingPointX,   320
    out   GPU_DrawingPointY,   180
    out   GPU_Command, GPUCommand_DrawRegion
```

Les ports `GPU_Region*` se rapportent toujours à la texture et à la région
actuellement sélectionnées. La mise à l'échelle puis la rotation s'appliquent autour du point d'ancrage.
Les bornes d'une région sont incluses, donc une région fait `abs(Max -  Min) + 1` pixels
de large ; donner `Min  > Max` produit un **miroir** de l'image sur cet axe, et une
échelle négative la retourne aussi. Chaque texture a ses propres 4096 régions, et
chaque région conserve ses réglages quand vous passez à une autre puis revenez. Les régions
de la cartouche n'ont pas de contenu défini au démarrage : définissez-les avant de dessiner.
Les régions de la police du BIOS sont définies par le code de démarrage du BIOS lui-même, donc
elles existent quand une cartouche démarre, mais seulement parce que le BIOS s'est exécuté en premier.

### Budget de pixels du GPU

À chaque trame, le GPU peut dessiner un nombre limité de pixels :
`GPUPixelCapacityPerFrame` = 9 x 640 x 360 = 2 073 600.
`GPU_RemainingPixels` démarre chaque trame à cette valeur et chaque commande
y puise :

  * un dessin coûte la largeur x la hauteur de la région (découpée à la taille de
    l'écran), x(1 + 0,15 si zoomé + 0,25 si tourné), où la taille d'une région
    zoomée est d'abord multipliée par son échelle ;
  * `GPUCommand_ClearScreen` coûte un demi-écran (la « pénalité » de `-0.50` est
    relative au coût d'un plein écran de 1,0). Notez qu'un effacement n'est qu'un
    rectangle plein écran de la couleur d'effacement dessiné avec le **mode de mélange
    actif** : avec une couleur d'effacement translucide, ou avec le mélange `Add`/`Subtract`
    actif, il se mélange à la trame précédente au lieu de la remplacer ;
  * une fois le budget épuisé, `GPU_RemainingPixels` lit **-1** et les commandes suivantes
    de cette trame ne dessinent rien. Le budget est rechargé au début
    de la trame suivante.

Lisez `GPU_RemainingPixels` pour savoir si une trame a trop
dessiné.

### Mélange

Pour un pixel source `S` (couleur de la texture multipliée par `GPU_MultiplyColor`, par
composante) d'alpha `A` par-dessus le pixel existant de l'écran `D` :

| Mode       | Résultat par composante de couleur                             |
| ---------- | -------------------------------------------------------------- |
| `Alpha`    | `S * A + D * (1 - A)`                                          |
| `Add`      | `D + S * A`                                                    |
| `Subtract` | `D - S * A`                                                    |

Les résultats sont bornés à 0-255. Les textures sont échantillonnées au plus proche voisin
(aucun lissage), y compris lorsqu'elles sont mises à l'échelle.

### Texte du BIOS

La texture du BIOS contient une police dont le numéro de région est le code du caractère
(voir [Police du BIOS](#police-du-bios)), chaque caractère mesurant **10 x 20** pixels.
Afficher du texte consiste donc à : sélectionner la texture -1, puis pour chaque caractère
sélectionner la région égale à son code, la dessiner en x, avancer x de 10. Le
saut de ligne et le retour chariot sont à la charge de votre code (le programme d'exemple
ci-dessus montre la boucle).

## SPU

| Mode  | Port    | Nom                        | valeur initiale | min   | max          |
| ----- | ------- | -------------------------- | ------------- | ------ | ------------ |
| `W`   | `0x300` | `SPU_Command`              | `n/a`         | `0x30` | `0x35`       |
| `R/W` | `0x301` | `SPU_GlobalVolume`         | `1.0`         | `0.0`  | `2.0`        |
| `R/W` | `0x302` | `SPU_SelectedSound`        | `-1 (BIOS)`   | `-1`   | `1023*`      |
| `R/W` | `0x303` | `SPU_SelectedChannel`      | `0`           | `0`    | `15`         |
| `R`   | `0x304` | `SPU_SoundLength`          | `sndlength`   | `1`    | `268435455*` |
| `R/W` | `0x305` | `SPU_SoundPlayWithLoop`    | `false`       | `bool` | `bool`       |
| `R/W` | `0x306` | `SPU_SoundLoopStart`       | `0`           | `0`    | `268435455*` |
| `R/W` | `0x307` | `SPU_SoundLoopEnd`         | `sndlength-1` | `0`    | `268435455*` |
| `R`   | `0x308` | `SPU_ChannelState`         | `0x40`        | `0x40` | `0x42`       |
| `R/W` | `0x309` | `SPU_ChannelAssignedSound` | `-1`          | `-1`   | `last sound` |
| `R/W` | `0x30A` | `SPU_ChannelVolume`        | `0.5`         | `0.0`  | `8.0`        |
| `R/W` | `0x30B` | `SPU_ChannelSpeed`         | `1.0`         | `0.0`  | `128.0`      |
| `R/W` | `0x30C` | `SPU_ChannelLoopEnabled`   | `false`       | `bool` | `bool`       |
| `R/W` | `0x30D` | `SPU_ChannelPosition`      | `0`           | `0`    | `snd len-1`  |

REMARQUE : certaines bornes supérieures de ressources, comme celle de `SPU_SelectedSound`, dépendent
des sons configurés dans la CART. Cette valeur indique le
maximum technique possible.

Vous trouverez plus d'informations dans le document de spécification Part 5 : The
Sound Chip (SPU).

Organisation du SPU : les **sons** sont les ressources audio (jusqu'à
1024 provenant de la cartouche, plus le son du BIOS, d'id -1) ; les **canaux**
(16) les jouent. Les ports `SPU_Sound*` configurent le *son sélectionné*
(`SPU_SelectedSound`) et les ports `SPU_Channel*` configurent le
*canal sélectionné* (`SPU_SelectedChannel`). Pour jouer un son :

```
    out   SPU_SelectedChannel,     0        ; choisit le canal 0
    out   SPU_ChannelAssignedSound, 3       ; il jouera le son 3
    out   SPU_ChannelVolume,       1.0      ; flottant, 0.0 - 8.0
    out   SPU_ChannelSpeed,        1.0      ; flottant, 1.0 = hauteur normale
    out   SPU_SelectedSound,       3        ; la boucle est une propriété du son...
    out   SPU_SoundPlayWithLoop,   1        ; ...copiée dans le canal à la lecture
    out   SPU_Command, SPUCommand_PlaySelectedChannel
```

  * Les longueurs et positions (`SPU_SoundLength`, `SPU_SoundLoopStart/End`,
    `SPU_ChannelPosition`) sont des **entiers comptés en échantillons** ; les ports de volume et
    de vitesse sont des flottants.
  * L'audio est en stéréo 16 bits à 44 100 échantillons par seconde : 735 échantillons par
    trame (voir [Format binaire du SPU](#format-binaire-du-spu)).
  * `SPU_ChannelState` est en lecture seule ; un canal revient à `Stopped` (position
    remise à 0) lorsqu'un son non bouclé atteint sa fin.
  * **Boucle** : lors d'un `Play` sur un canal arrêté ou en lecture, le
    `SPU_ChannelLoopEnabled` du canal est **écrasé** par le
    `SPU_SoundPlayWithLoop` du son, et la position repart à 0 (un redéclenchement).
    Jouer un canal *en pause* (c'est aussi ce que fait `ResumeAllChannels`) se contente de le reprendre. Vous pouvez toujours modifier
    `SPU_ChannelLoopEnabled` pendant la lecture. Les points de boucle sont des indices d'échantillons
    inclus, avec `LoopStart <= LoopEnd` imposé (une boucle exige
    `LoopEnd > LoopStart` pour prendre effet).
  * `SPU_ChannelAssignedSound` ne peut être modifié que lorsque le canal est
    **arrêté** ; sinon l'écriture est ignorée sans message.
  * Comme pour le GPU, les mauvaises valeurs ne lèvent pas d'erreur : un
    `SPU_SelectedSound`/`SPU_SelectedChannel`/`SPU_ChannelAssignedSound` invalide est
    ignoré ; le volume, la vitesse et les positions sont bornés (`SPU_GlobalVolume`
    0-2, `SPU_ChannelVolume` 0-8, `SPU_ChannelSpeed` 0-128, positions et points
    de boucle à la longueur du son) ; NaN et l'infini sont ignorés. Seuls
    `SPU_Command` (en lecture) et les ports en lecture seule (en écriture) échouent.
  * Le volume final d'un canal est `SPU_GlobalVolume * SPU_ChannelVolume`.
    Une lecture de `SPU_ChannelPosition` donne la partie entière de la position (le
    canal avance en réalité de `SPU_ChannelSpeed` échantillons par échantillon de sortie,
    une quantité fractionnaire).
  * Le son est produit une trame à la fois, au **début** de chaque trame : les commandes que vous
    envoyez pendant une trame s'entendent à partir de la suivante, et la position d'un canal
    avance de 735 échantillons d'un coup entre deux trames.

### Commandes du SPU

Commandes du SPU :

| Valeur | Nom                               | Description                              |
| ------ | --------------------------------- | ---------------------------------------- |
| `0x30` | `SPUCommand_PlaySelectedChannel`  | en pause : reprend ; en lecture : redéclenche |
| `0x31` | `SPUCommand_PauseSelectedChannel` | met en pause ; sans effet si le canal est inactif |
| `0x32` | `SPUCommand_StopSelectedChannel`  | la position est ramenée au début du son  |
| `0x33` | `SPUCommand_PauseAllChannels`     | applique PauseChannel à tous les canaux  |
| `0x34` | `SPUCommand_ResumeAllChannels`    | applique PlayChannel à tous les canaux en pause |
| `0x35` | `SPUCommand_StopAllChannels`      | applique StopChannel à tous les canaux   |

### États des canaux du SPU

États des canaux sonores :

| Valeur | Nom                       | Description                                     |
| ------ | ------------------------- | ----------------------------------------------- |
| `0x40` | `SPUChannelState_Stopped` | canal à l'arrêt, repartira du début à la lecture |
| `0x41` | `SPUChannelState_Paused`  | canal en pause, reprendra la reproduction à la lecture |
| `0x42` | `SPUChannelState_Playing` | canal en cours de lecture, jusqu'à la fin de son son |

### Format binaire du SPU

![Représentation binaire d'un échantillon du SPU V32](images/V32_SPU_sample.png)

| 31-24  | 23-16  | 15-8   | 7-0    |
| ------ | ------ | ------ | ------ |
| échantillon | échantillon | échantillon | échantillon |
| droit  | droit  | gauche | gauche |
| octet haut | octet bas | octet haut | octet bas |

L'échantillon de chaque canal est une valeur **signée sur 16 bits** ; l'échantillon gauche est dans
le demi-mot de poids faible et l'échantillon droit dans celui de poids fort.

## INPUT

| Mode  | Port    | Nom                      | Description                       |
| ----- | ------- | ------------------------ | --------------------------------- |
| `R/W` | `0x400` | `INP_SelectedGamepad`    | lit/fixe la manette sélectionnée (0-3) |
| `R`   | `0x401` | `INP_GamepadConnected`   | état de connexion de la manette   |
| `R`   | `0x402` | `INP_GamepadLeft`        | entrée du bouton `Left`           |
| `R`   | `0x403` | `INP_GamepadRight`       | entrée du bouton `Right`          |
| `R`   | `0x404` | `INP_GamepadUp`          | entrée du bouton `Up`             |
| `R`   | `0x405` | `INP_GamepadDown`        | entrée du bouton `Down`           |
| `R`   | `0x406` | `INP_GamepadButtonStart` | entrée du bouton `Start` (ENTER)  |
| `R`   | `0x407` | `INP_GamepadButtonA`     | entrée du bouton `A` (X au clavier) |
| `R`   | `0x408` | `INP_GamepadButtonB`     | entrée du bouton `B` (Z au clavier) |
| `R`   | `0x409` | `INP_GamepadButtonX`     | entrée de la touche `X` (S au clavier) |
| `R`   | `0x40A` | `INP_GamepadButtonY`     | entrée de la touche `Y` (A au clavier) |
| `R`   | `0x40B` | `INP_GamepadButtonL`     | entrée de la touche `L` (Q au clavier) |
| `R`   | `0x40C` | `INP_GamepadButtonR`     | entrée de la touche `R` (W au clavier) |

Les ports de manette reflètent toujours la manette choisie dans
`INP_SelectedGamepad` : écrivez le numéro (0-3), puis lisez les commandes.
Écrire un numéro hors de 0-3 est ignoré. Les touches du clavier indiquées sont celles
par défaut de l'émulateur de bureau (les touches fléchées pour la croix directionnelle ; elles peuvent être
reconfigurées).

**Ce que renvoie une lecture** n'est pas simplement 0 ou 1. Chaque direction et chaque bouton
indique un nombre de trames signé, borné à +/-3600 :

  * **supérieur à 0** : appuyé, depuis ce nombre de trames (1 = la trame où il a été
    appuyé) ;
  * **0 ou moins** : relâché, depuis ce nombre de trames (-1 = la trame où il a été
    relâché ; une manette jamais touchée lit -3600).

Testez donc l'*appui* avec `IGT R0, 0`, et détectez un nouvel appui avec `IEQ
R0, 1`. `INP_GamepadConnected` est un simple 0/1. La croix directionnelle ne peut pas signaler
Left et Right (ni Up et Down) appuyés en même temps : appuyer sur l'un relâche
son opposé. Les entrées de l'hôte sont figées une fois par trame, au début de la trame :
ce que vous lisez ne change pas pendant une trame. Une manette qui n'est pas
connectée (voir `INP_GamepadConnected`) ignore les entrées et continue de lire
-3600.

```
    out   INP_SelectedGamepad, 0
    in    R0, INP_GamepadButtonA
    igt   R0, 0                     ; R0 = 1 tant que A est maintenu
    jf    R0, _not_pressed
```

## CARTRIDGE

| Mode | Port    | Nom                    | Description                         |
| ---- | ------- | ---------------------- | ----------------------------------- |
| `R`  | `0x500` | `CAR_Connected`        | état de connexion de la cartouche   |
| `R`  | `0x501` | `CAR_ProgramROMSize`   | obtient la taille de la ROM de programme |
| `R`  | `0x502` | `CAR_NumberOfTextures` | obtient le nombre de textures de la cartouche |
| `R`  | `0x503` | `CAR_NumberOfSounds`   | obtient le nombre de sons de la cartouche |

## MEMCARD

| Mode  | Port    | Nom             | Description                           |
| ----- | ------- | --------------- | ------------------------------------- |
| `R`   | `0x600` | `MEM_Connected` | état de connexion de la carte mémoire |

Le contenu de la carte ne se lit pas par un port : il apparaît en mémoire à
`0x30000000` (256k mots, voir la [Carte de la mémoire](#carte-de-la-mémoire-de-vircon32)) et
se copie avec des `MOV` ordinaires ou [MOVS](#movs). Vérifiez d'abord `MEM_Connected`.
Les écritures sont persistantes : les émulateurs enregistrent la carte à la fin de chaque trame.
Par convention de la bibliothèque d'origine, les 20 premiers mots de la carte sont une
**signature** du jeu (que des zéros signifie une carte vide) ; un programme devrait la vérifier
avant de faire confiance aux données, et écrire la sienne lors du formatage. Voir
[Fichier de carte mémoire](#fichier-de-carte-mémoire) pour le format sur disque.

# Instructions de Vircon32

## HLT

Arrêt du CPU

### Description

HLT positionne l'indicateur Halt du CPU. Le CPU cesse alors l'exécution
jusqu'à ce que l'indicateur soit effacé à la prochaine mise sous tension ou réinitialisation de la console.

Notez que les autres composants continuent de fonctionner : par exemple, si le
SPU jouait de la musique, il continuera.

### Variantes et actions

| Forme | Action effectuée    |
| ----- | ------------------- |
| `HLT` | `HaltFlag = 1;`     |

## WAIT

Met l'exécution en pause jusqu'au début de la trame suivante

### Description

`WAIT` active l'indicateur Wait du CPU. Le CPU met alors l'exécution en pause
jusqu'à ce que l'indicateur soit effacé lorsque la minuterie signale le début de
la trame suivante. Une réinitialisation ou une mise sous tension relancent aussi l'exécution du CPU,
puisqu'elles font également commencer une nouvelle trame.

Lorsque la nouvelle trame commence, le CPU reprend l'exécution dans
l'ordre habituel, c'est-à-dire en traitant l'instruction qui suit directement WAIT. Notez
que les autres composants continuent de fonctionner.

### Variantes et actions

| Forme  | Action effectuée   |
| ------ | ------------------ |
| `WAIT` | `WaitFlag = 1;`    |

## JMP

Saut inconditionnel.

### Description

`JMP` effectue un saut inconditionnel à l'adresse indiquée par
son opérande. Après avoir traité cette instruction, le CPU poursuit
l'exécution à la nouvelle adresse.

Cela redirige de force le flux du programme vers l'adresse indiquée ;
cela se fait en modifiant le registre interne **InstructionPointer**.
L'adresse se trouve ailleurs dans la logique du programme, généralement
identifiée par une étiquette.

### Variantes et actions

| Forme           | Action effectuée                  |
| --------------- | --------------------------------- |
| `JMP Immediate` | `InstructionPointer = Immediate;` |
| `JMP DSTREG`    | `InstructionPointer = DSTREG;`    |

La cible est une adresse absolue, donc `JMP _label` fonctionne n'importe où dans le
programme. `JMP Rn` permet des sauts calculés (tables de sauts : chargez l'adresse de
l'étiquette du cas depuis une table d'entrées `pointer`).

## CALL

Appel de sous-programme

### Description

CALL effectue un appel de sous-programme à l'adresse indiquée. Lors du traitement
de cette instruction, l'Instruction Pointer courant (déjà
incrémenté) est sauvegardé au sommet de la pile, puis il est
remplacé par la nouvelle adresse. L'exécution se poursuit à la nouvelle
adresse.

### Variantes et actions

| Forme            | Action effectuée                                                  |
| ---------------- | ----------------------------------------------------------------- |
| `CALL Immediate` | `Stack.Push(InstructionPointer); InstructionPointer = Immediate;` |
| `CALL DSTREG`    | `Stack.Push(InstructionPointer); InstructionPointer = DSTREG;`    |

## RET

Retour de sous-programme

### Description

`RET` revient d'un sous-programme appelé précédemment. Lors du traitement de cette
instruction, l'Instruction Pointer courant est remplacé par la
valeur au sommet de la pile. L'exécution se poursuit alors à cette
adresse sauvegardée auparavant.

### Variantes et actions

| Forme | Action effectuée                     |
| ----- | ------------------------------------ |
| `RET` | `InstructionPointer  = Stack.Pop();` |

## JT

Saut si vrai (Jump if True) : un saut conditionnel généralement utilisé après une instruction
de comparaison ; si le registre testé contient une valeur vraie (1), il saute
à l'adresse indiquée.

### Description

`JT` effectue un saut uniquement si son premier opérande est vrai, c'est-à-dire non nul
lorsqu'il est pris comme un entier. Dans ce cas son comportement est le même qu'un
saut inconditionnel. Sinon il n'a aucun effet.

### REMARQUE

Pour les comparaisons et les sauts conditionnels sur Vircon32 :

  * vrai vaut 1 (techniquement, non nul)
  * faux vaut 0

### Variantes et actions

| Forme                   | Action effectuée                                  |
| ----------------------- | ------------------------------------------------- |
| `JT  DSTREG, Immediate` | `if (DSTREG != 0) InstructionPointer = Immediate;` |
| `JT  DSTREG, SRCREG`    | `if (DSTREG != 0) InstructionPointer = SRCREG;`    |

## JF

Saut si faux (Jump if False) : un saut conditionnel généralement utilisé après une instruction
de comparaison ; si le registre testé contient une valeur fausse (0), il saute
à l'adresse indiquée.

### Description

`JF` effectue un saut uniquement si son premier opérande est faux, c'est-à-dire nul lorsqu'il
est pris comme un entier. Dans ce cas son comportement est le même qu'un
saut inconditionnel. Sinon il n'a aucun effet.

### REMARQUE

Pour les comparaisons et les sauts conditionnels sur Vircon32 :

  * vrai vaut 1 (techniquement, non nul)
  * faux vaut 0

### Variantes et actions

| Forme                   | Action effectuée                                  |
| ----------------------- | ------------------------------------------------- |
| `JF  DSTREG, Immediate` | `if (DSTREG == 0) InstructionPointer = Immediate;` |
| `JF  DSTREG, SRCREG`    | `if (DSTREG == 0) InstructionPointer = SRCREG;`    |

## Comparaisons

Pour les comparaisons et les sauts conditionnels sur Vircon32 :

  * vrai vaut 1 (techniquement, non nul)
  * faux vaut 0

Il n'y a pas de registre d'indicateurs. Une comparaison écrit son résultat 1 ou 0 dans son
**registre de premier opérande** (ce qui détruit cet opérande : copiez-le d'abord si vous en avez encore
besoin), et un [JT](#jt) ou [JF](#jf) qui suit teste ce registre :

```
    mov   R1, R0                ; conserve R0
    ilt   R1, 10                ; R1 = (R0 < 10)
    jt    R1, _small
```

Il existe six opérations relationnelles (pour les entiers et les flottants) :

  * (xEQ) est égal à
  * (xNE) est différent de
  * (xLT) est inférieur à
  * (xLE) est inférieur ou égal à
  * (xGT) est supérieur à
  * (xGE) est supérieur ou égal à

## IEQ

Comparaison d'égalité entière

### Description

IEQ prend deux opérandes interprétés comme des entiers, et vérifie s'ils sont
égaux. Il stocke le résultat booléen dans le premier opérande, qui est
toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `IEQ DSTREG, Immediate` | `DSTREG = (DSTREG == Immediate) ? 1 : 0;` |
| `IEQ DSTREG, SRCREG`    | `DSTREG = (DSTREG == SRCREG)    ? 1 : 0;` |

## INE

Différence entière

### Description

INE prend deux opérandes interprétés comme des entiers, et vérifie s'ils sont
différents. Il stocke le résultat booléen dans le premier opérande, qui
est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `INE DSTREG, Immediate` | `DSTREG = (DSTREG != Immediate) ? 1 : 0;` |
| `INE DSTREG, SRCREG`    | `DSTREG = (DSTREG != SRCREG)    ? 1 : 0;` |

## IGT

Entier supérieur à

### Description

IGT prend deux opérandes interprétés comme des entiers, et vérifie si le premier
est supérieur au second. Il stocke le résultat booléen dans le
premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `IGT DSTREG, Immediate` | `DSTREG = (DSTREG >  Immediate) ? 1 : 0;` |
| `IGT DSTREG, SRCREG`    | `DSTREG = (DSTREG >  SRCREG)    ? 1 : 0;` |

## IGE

Entier supérieur ou égal à

### Description

IGE prend deux opérandes interprétés comme des entiers, et vérifie si le premier
est supérieur ou égal au second. Il stocke le résultat booléen
dans le premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `IGE DSTREG, Immediate` | `DSTREG = (DSTREG >= Immediate) ? 1 : 0;` |
| `IGE DSTREG, SRCREG`    | `DSTREG = (DSTREG >= SRCREG)    ? 1 : 0;` |

## ILT

Entier inférieur à

### Description

ILT prend deux opérandes interprétés comme des entiers, et vérifie si le premier
est inférieur au second. Il stocke le résultat booléen dans le
premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `ILT DSTREG, Immediate` | `DSTREG = (DSTREG <  Immediate) ? 1 : 0;` |
| `ILT DSTREG, SRCREG`    | `DSTREG = (DSTREG <  SRCREG)    ? 1 : 0;` |

## ILE

Entier inférieur ou égal à

### Description

ILE prend deux opérandes interprétés comme des entiers, et vérifie si le premier
est inférieur ou égal au second. Il stocke le résultat booléen dans
le premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `ILE DSTREG, Immediate` | `DSTREG = (DSTREG <= Immediate) ? 1 : 0;` |
| `ILE DSTREG, SRCREG`    | `DSTREG = (DSTREG <= SRCREG)    ? 1 : 0;` |

## FEQ

Comparaison d'égalité flottante

### Description

FEQ prend deux opérandes interprétés comme des flottants, et vérifie s'ils sont
égaux. Il stocke le résultat booléen dans le premier opérande, qui est
toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FEQ DSTREG, Immediate` | `DSTREG = (DSTREG == Immediate) ? 1 : 0;` |
| `FEQ DSTREG, SRCREG`    | `DSTREG = (DSTREG == SRCREG)    ? 1 : 0;` |

## FNE

Différence flottante

### Description

FNE prend deux opérandes interprétés comme des flottants, et vérifie s'ils sont
différents. Il stocke le résultat booléen dans le premier opérande, qui
est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FNE DSTREG, Immediate` | `DSTREG = (DSTREG != Immediate) ? 1 : 0;` |
| `FNE DSTREG, SRCREG`    | `DSTREG = (DSTREG != SRCREG)    ? 1 : 0;` |

## FGT

Flottant supérieur à

### Description

FGT prend deux opérandes interprétés comme des flottants, et vérifie si le premier
est supérieur au second. Il stocke le résultat booléen dans le premier
opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FGT DSTREG, Immediate` | `DSTREG = (DSTREG >  Immediate) ? 1 : 0;` |
| `FGT DSTREG, SRCREG`    | `DSTREG = (DSTREG >  SRCREG)    ? 1 : 0;` |

## FGE

Flottant supérieur ou égal à

### Description

FGE prend deux opérandes interprétés comme des flottants, et vérifie si le premier
est supérieur ou égal au second. Il stocke le résultat booléen
dans le premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FGE DSTREG, Immediate` | `DSTREG = (DSTREG >= Immediate) ? 1 : 0;` |
| `FGE DSTREG, SRCREG`    | `DSTREG = (DSTREG >= SRCREG)    ? 1 : 0;` |

## FLT

Flottant inférieur à

### Description

FLT prend deux opérandes interprétés comme des flottants, et vérifie si le premier
est inférieur au second. Il stocke le résultat booléen dans le premier
opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FLT DSTREG, Immediate` | `DSTREG = (DSTREG <  Immediate) ? 1 : 0;` |
| `FLT DSTREG, SRCREG`    | `DSTREG = (DSTREG <  SRCREG)    ? 1 : 0;` |

## FLE

Flottant inférieur ou égal à

### Description

FLE prend deux opérandes interprétés comme des flottants, et vérifie si le premier
est inférieur ou égal au second. Il stocke le résultat booléen dans le
premier opérande, qui est toujours un registre.

### Variantes et actions

| Forme                   | Action effectuée                          |
| ----------------------- | ----------------------------------------- |
| `FLE DSTREG, Immediate` | `DSTREG = (DSTREG <= Immediate) ? 1 : 0;` |
| `FLE DSTREG, SRCREG`    | `DSTREG = (DSTREG <= SRCREG)    ? 1 : 0;` |

## MOV

MOVE : instruction générale de copie de données.

Le traitement indirect se fait avec les **`[  ]`** (crochets)
qui entourent la valeur que l'on veut déréférencer (on ne s'intéresse pas
à la chose directe, l'adresse mémoire, mais indirectement à
ce que contient cette adresse mémoire).

### Description

MOV copie la valeur indiquée par son second opérande (source) dans le
registre ou l'adresse mémoire indiqués par son premier opérande (destination).
MOV est l'instruction la plus complexe à traiter, car elle doit
distinguer 8 modes d'adressage différents.

L'instruction indique lequel des 8 modes utiliser dans son
champ « Addressing mode », dont les valeurs possibles s'interprètent comme
suit :

### Variantes et actions

| Type                | Binaire | Forme                     | Action effectuée            |
| ------------------- | ------ | -------------------------- | --------------------------- |
| `RegFromImm`        | `000`  | `MOV DSTREG, Imm`          | `DSTREG = Imm;`             |
| `RegFromReg`        | `001`  | `MOV DSTREG, SRCREG`       | `DSTREG = SRCREG;`          |
| `RegFromImmAddr`    | `010`  | `MOV DSTREG, [Imm]`        | `DSTREG = MEM[Imm];`        |
| `RegFromRegAddr`    | `011`  | `MOV DSTREG, [SRCREG]`     | `DSTREG = MEM[SRCREG];`     |
| `RegFromAddrOffset` | `100`  | `MOV DSTREG, [SRCREG+Imm]` | `DSTREG = MEM[SRCREG+Imm];` |
| `ImmAddrFromReg`    | `101`  | `MOV [Imm], SRCREG`        | `MEM[Imm] = SRCREG;`        |
| `RegAddrFromReg`    | `110`  | `MOV [DSTREG], SRCREG`     | `MEM[DSTREG] = SRCREG;`     |
| `AddrOffsetFromReg` | `111`  | `MOV [DSTREG+Imm], SRCREG` | `MEM[DSTREG+Imm] = SRCREG;` |

MOV ne peut pas copier de mémoire à mémoire (utilisez [MOVS](#movs)), ne peut pas stocker
un immédiat en mémoire (chargez-le d'abord dans un registre), et le décalage d'un `[SRCREG+Imm]`
doit être un simple entier, pas une étiquette. Une étiquette utilisée comme `Imm`
charge son adresse. Aucun des opérandes ne peut être un port d'E/S (utilisez [IN](#in) /
[OUT](#out)).

| CLÉ        | Description                          |
| ---------- | ------------------------------------ |
| Imm        | Valeur immédiate : `0xAF`            |
| Reg        | Registre : `R7`                      |
| ImmAddr    | Adresse immédiate : `[0x00004FFF]`   |
| RegAddr    | Adresse dans un registre : `[R3]`    |
| AddrOffset | Adresse avec décalage : `[R1+73]`    |
| `MEM[]`    | Accès mémoire (un mot de 32 bits)    |
| `DSTREG`   | Registre de destination (premier opérande) |
| `SRCREG`   | Registre source (second opérande)    |

## LEA

Charge l'adresse effective (Load Effective Address) d'une position mémoire.

### Description

LEA prend une adresse mémoire comme second opérande. Il stocke cette adresse (pas
son contenu) dans le registre donné comme premier opérande. Le cas le plus utile
est celui où l'adresse est donnée sous la forme pointeur + décalage, puisque
l'addition est effectuée automatiquement. Il ne touche pas la mémoire, il est donc
équivalent à une copie de registre (`LEA R1, [R2]`) ou à une addition (`LEA R1, [R2+5]`)
sans modifier `R2` ; l'usage typique est de prendre l'adresse d'une variable locale sur la pile :
`LEA R0, [BP-3]`.

### Variantes et actions

| Forme                            | Action effectuée               |
| -------------------------------- | ------------------------------ |
| `LEA DSTREG, [SRCREG]`           | `DSTREG = SRCREG;`             |
| `LEA DSTREG, [SRCREG+Immediate]` | `DSTREG = SRCREG + Immediate;` |

## PUSH

Stocke le contenu d'un registre au sommet de la pile

### Description

PUSH utilise la pile matérielle du CPU pour ajouter la valeur contenue dans le
registre donné au sommet de la pile. Lorsque vous faites un PUSH d'une valeur sur la pile,
le STACK POINTER (SP) est décalé vers le bas d'une adresse (la pile
croît vers le bas).

### Variantes et actions

| Forme         | Action effectuée      |
| ------------- | --------------------- |
| `PUSH DSTREG` | `Stack.Push(DSTREG);` |

## POP

Charge le sommet de la pile dans un registre

### Description

POP utilise la pile matérielle du CPU pour retirer une valeur du sommet de la
pile et l'écrire dans le registre donné. Lorsque vous faites un POP d'une valeur de la
pile, le STACK POINTER (SP) est décalé vers le haut d'une adresse
(la pile croît vers le bas et décroît vers le haut).

### Variantes et actions

| Forme        | Action effectuée        |
| ------------ | ----------------------- |
| `POP DSTREG` | `DSTREG = Stack.Pop();` |

## IN

Lecture d'un port d'E/S

### Description

IN utilise le bus de contrôle pour lire un port d'E/S d'une autre puce et
stocke la valeur renvoyée dans le registre indiqué. Cette demande de lecture
peut avoir des effets de bord selon le port indiqué.

### Variantes et actions

| Forme                   | Action effectuée             |
| ----------------------- | ---------------------------- |
| `IN DSTREG, PortNumber` | `DSTREG = Port[PortNumber];` |

`PortNumber` est une constante (les noms de ports de [Ports d'E/S](#ports-des-ioports), ou un
nombre de 14 bits au plus) : il ne peut pas provenir d'un registre, donc le port est fixé
dans le programme. Lire un port en écriture seule lève `InvalidPortRead`.

## OUT

Écriture dans un port d'E/S

### Description

OUT utilise le bus de contrôle pour écrire la valeur indiquée dans un port d'E/S d'une
autre puce. Cette demande d'écriture peut avoir des effets de bord selon
le port indiqué.

### Variantes et actions

| Forme                       | Action effectuée                |
| --------------------------- | ------------------------------- |
| `OUT PortNumber, Immediate` | `Port[PortNumber] = Immediate;` |
| `OUT PortNumber, SRCREG`    | `Port[PortNumber] = SRCREG;`    |

Écrire dans un port en lecture seule lève `InvalidPortWrite`. Les ports qui contiennent des flottants
(`GPU_DrawingScaleX/Y`, `GPU_DrawingAngle`, les ports de volume et de vitesse du SPU)
reçoivent le **motif de bits** du flottant : `OUT GPU_DrawingAngle, 0.5` est valide une fois
assemblé, puisque l'assembleur transforme le littéral en ses bits flottants.

## MOVS

Copie de chaîne (memcpy matériel)

### Description

MOVS copie une valeur de l'adresse mémoire pointée par SR vers celle
pointée par DR (comme le ferait un hypothétique MOV [DR], [SR]). Elle met ensuite en œuvre une
boucle locale pour se répéter jusqu'à ce que le compteur CR atteigne 0, en
travaillant sur des adresses consécutives.

Notez que même appelée avec une valeur de CR nulle ou négative, MOVS
copie toujours au moins un mot. CR décompte jusqu'à zéro et ne descend jamais
en dessous.

Cette instruction est le seul moyen, sur le CPU de Vircon32, de copier directement des valeurs
entre 2 emplacements de mémoire sans passer par un registre.

### Variantes et actions

| Forme  | Action effectuée                     |
| ------ | ------------------------------------ |
| `MOVS` | voir ci-dessous                      |

### Actions effectuées

Le matériel traite un mot par cycle (en réexécutant l'instruction) ; la
boucle ci-dessous en donne l'effet net.

```
do
{
    MEM[DR]  = MEM[SR];
    DR       = DR + 1; // DR : registre de destination (R13)
    SR       = SR + 1; // SR : registre source (R12)
    if (CR > 0)
    {
        CR   = CR - 1; // CR : registre de compte (R11), jamais sous 0
    }
} while (CR > 0);
```

## SETS

Remplissage de chaîne (memset matériel)

### Description

SETS copie la valeur de SR à l'adresse pointée par DR (comme un MOV
[DR], SR). Elle met ensuite en œuvre une boucle locale pour se répéter jusqu'à ce que le
compteur CR atteigne 0, en écrivant à des adresses consécutives.

Notez que même appelée avec une valeur de CR nulle ou négative, SETS
stocke toujours au moins un mot. CR décompte jusqu'à zéro et ne descend jamais
en dessous.

### Variantes et actions

| Forme  | Action effectuée                 |
| ------ | -------------------------------- |
| `SETS` | voir ci-dessous                  |

### Actions effectuées

```
do
{
    Memory[DR]  = SR;     // SR : registre source (R12)
    DR          = DR + 1; // DR : registre de destination (R13)
    if (CR > 0)
    {
        CR      = CR - 1; // CR : registre de compte (R11), jamais sous 0
    }
} while (CR > 0);
```

## CMPS

Comparaison de chaînes (memcmp matériel)

### Description

CMPS compare la valeur à l'adresse pointée
par DR à celle pointée par SR, par soustraction (`[DR] - [SR]`). Elle met ensuite
en œuvre une boucle locale pour se répéter jusqu'à ce que le compteur CR atteigne
0 ou qu'une différence soit trouvée, en lisant des adresses consécutives. Le
résultat de la comparaison est stocké dans le registre indiqué : zéro lorsque tous
les mots comparés étaient égaux, positif lorsque le premier mot différent en [DR]
était le plus grand, et négatif lorsque c'était celui en [SR]. Les mots sont
comparés comme des entiers (le résultat est une simple soustraction, qui peut déborder
pour des valeurs de signes très différents).

Notez que même appelée avec une valeur de CR nulle ou négative, CMPS
compare toujours au moins un mot. CR décompte jusqu'à zéro et ne descend jamais
en dessous. Lorsqu'une différence est trouvée, la comparaison s'arrête tôt : DR, SR et
CR désignent alors encore le mot différent.

### Variantes et actions

| Forme         | Action effectuée  |
| ------------- | ----------------- |
| `CMPS DSTREG` | voir ci-dessous   |

### Actions effectuées

```
do
{
    DSTREG      = Memory[DR] - Memory[SR];
    if (DSTREG != 0)
    {
        break;
    }
    DR          = DR + 1; // DR : registre de destination (R13)
    SR          = SR + 1; // SR : registre source (R12)
    if (CR > 0)
    {
        CR      = CR - 1; // CR : registre de compte (R11), jamais sous 0
    }
} while (CR > 0);
```

## CIF

Conversion d'entier en flottant

### Description

CIF interprète le registre indiqué comme une valeur entière. Puis convertit
cette valeur en représentation flottante et stocke le résultat dans le
même registre.

Notez qu'en raison de la précision limitée de la représentation flottante, les
valeurs suffisamment grandes d'un entier 32 bits subiront une perte de précision une fois
représentées en flottant.

### Variantes et actions

| Forme        | Action effectuée           |
| ------------ | -------------------------- |
| `CIF DSTREG` | `DSTREG = (float) DSTREG;` |

## CFI

Conversion de flottant en entier

### Description

CFI interprète le registre indiqué comme une valeur flottante. Puis convertit
cette valeur en représentation entière et stocke le résultat dans le
même registre. La conversion ne se fait pas par arrondi, mais par
troncature (la partie fractionnaire est abandonnée).

Notez qu'en raison de la plage bien plus grande de la représentation flottante,
les valeurs suffisamment grandes d'un flottant ne tiendront pas dans un entier 32 bits : gardez
les valeurs dans la plage des entiers.

### Variantes et actions

| Forme        | Action effectuée         |
| ------------ | ------------------------ |
| `CFI DSTREG` | `DSTREG = (int) DSTREG;` |

## CIB

Conversion d'entier en booléen

### Description

CIB interprète le registre indiqué comme une valeur entière. Puis convertit
cette valeur en sa représentation booléenne standard et stocke le résultat
dans le même registre. Cela signifie que toutes les valeurs non nulles sont
converties en 1.

### Variantes et actions

| Forme        | Action effectuée                  |
| ------------ | --------------------------------- |
| `CIB DSTREG` | `DSTREG = (DSTREG != 0) ? 1 : 0;` |

## CFB

Conversion de flottant en booléen

### Description

CFB interprète le registre indiqué comme une valeur flottante. Puis convertit
cette valeur soit en 0 (pour la valeur flottante 0.0), soit en 1 (pour toute autre valeur)
et la stocke dans ce même registre.

### Variantes et actions

| Forme        | Action effectuée                    |
| ------------ | ----------------------------------- |
| `CFB DSTREG` | `DSTREG = (DSTREG != 0.0) ? 1 : 0;` |

## NOT

NOT bit à bit

### Description

NOT effectue un « non » binaire en inversant tous les bits du
registre indiqué.

### Variantes et actions

| Forme        | Action effectuée    |
| ------------ | ------------------- |
| `NOT DSTREG` | `DSTREG = ~DSTREG;` |

## AND

AND bit à bit

### Description

AND effectue un **AND bit à bit** entre chaque paire de bits correspondants des
2 opérandes indiqués. Le résultat est stocké dans le premier d'entre eux,
qui est toujours un registre.

### Table de vérité de AND

| A     | B     | X     |
| ----- | ----- | ----- |
| faux  | faux  | faux  |
| faux  | vrai  | faux  |
| vrai  | faux  | faux  |
| vrai  | vrai  | vrai  |

### Variantes et actions

| Forme                   | Action effectuée               |
| ----------------------- | ------------------------------ |
| `AND DSTREG, Immediate` | `DSTREG = DSTREG & Immediate;` |
| `AND DSTREG, SRCREG`    | `DSTREG = DSTREG & SRCREG;`    |

## OR

OR inclusif bit à bit (iOR)

### Description

OR effectue un **OR INCLUSIF bit à bit** entre chaque paire de bits
correspondants des 2 opérandes indiqués. Le résultat est stocké dans le premier
d'entre eux, qui est toujours un registre.

### Table de vérité de iOR

| A     | B     | X     |
| ----- | ----- | ----- |
| faux  | faux  | faux  |
| faux  | vrai  | vrai  |
| vrai  | faux  | vrai  |
| vrai  | vrai  | vrai  |

### Variantes et actions

| Forme                  | Action effectuée                |
| ---------------------- | ------------------------------- |
| `OR DSTREG, Immediate` | `DSTREG = DSTREG \| Immediate;` |
| `OR DSTREG, SRCREG`    | `DSTREG = DSTREG \| SRCREG;`    |

## XOR

OR exclusif bit à bit (XOR)

### Description

XOR effectue un **OR EXCLUSIF bit à bit** entre chaque paire de bits
correspondants des 2 opérandes indiqués. Le résultat est stocké dans le premier
d'entre eux, qui est toujours un registre.

### Table de vérité de XOR

| A     | B     | X     |
| ----- | ----- | ----- |
| faux  | faux  | faux  |
| faux  | vrai  | vrai  |
| vrai  | faux  | vrai  |
| vrai  | vrai  | faux  |

### Variantes et actions

| Forme                   | Action effectuée               |
| ----------------------- | ------------------------------ |
| `XOR DSTREG, Immediate` | `DSTREG = DSTREG ^ Immediate;` |
| `XOR DSTREG, SRCREG`    | `DSTREG = DSTREG ^ SRCREG;`    |

## BNOT

NOT booléen

### Description

BNOT interprète le registre indiqué comme un booléen puis le convertit
en la valeur booléenne opposée. Cela équivaut à utiliser d'abord CIB puis
à inverser le bit numéro 0.

### Variantes et actions

| Forme         | Action effectuée                  |
| ------------- | --------------------------------- |
| `BNOT DSTREG` | `DSTREG = (DSTREG == 0) ? 1 : 0;` |

### Errata

Avant la version **v25.10.29**, un bogue du compilateur faisait que, dans
certains contextes, un NOT bit à bit était appliqué par erreur à la place d'un
NOT booléen. Passer à la v25.10.29 ou ultérieure corrige ce problème.

## SHL

Décalage de bits à gauche

### Description

SHL effectue un décalage de bits vers la gauche dans le registre indiqué. Le
second opérande est pris comme un nombre entier de positions de décalage.

Décaler de 0 position n'a aucun effet, tandis que les valeurs négatives produisent
un décalage vers la droite.

Le décalage est logique : dans les décalages à gauche, le débordement est abandonné et
des zéros sont introduits comme bits de poids faible.

Dans les décalages à droite, les bits sortants sont abandonnés et des zéros sont introduits comme bits
de poids fort.

### Variantes et actions

| Forme                   | Action effectuée                |
| ----------------------- | ------------------------------- |
| `SHL DSTREG, Immediate` | `DSTREG = DSTREG << Immediate;` |
| `SHL DSTREG, SRCREG`    | `DSTREG = DSTREG << SRCREG;`    |

### REMARQUE

Le décalage à droite est **logique** : décaler à droite (`SHL` d'une valeur négative)
fait entrer des bits à 0 par la gauche, *même pour les valeurs négatives*. Il n'existe pas
d'instruction de décalage arithmétique (qui préserve le signe). Pour diviser par deux un nombre signé,
utilisez [IDIV](#idiv) (qui tronque vers zéro) ou, pour conserver le signe, décalez la
valeur absolue et restaurez le signe, comme le font les compilateurs :

```
    mov   R1, R0
    ilt   R1, 0                 ; R1 = 1 si négatif
    imul  R1, -1                ; R1 = tous les bits à 1 si négatif, sinon 0
    xor   R0, R1                ; (x ^ masque) ...
    shl   R0, -3                ; décalage logique de la valeur inversée
    xor   R0, R1                ; ... ^ masque : x >> 3 arithmétique
```

L'émulateur de bureau implémente cela comme un décalage C++ non signé (`>>=` sur le
motif de bits non signé), et c'est pour cela que le `>>` signé des compilateurs est construit à partir de décalages
logiques. Un nombre de positions de 32 ou plus reste indéfini dans le langage hôte de
l'émulateur (sur les hôtes x86, le compte est pris modulo 32) : masquez le compte
vous-même.

Historique : des révisions antérieures de ce document affirmaient qu'un décalage à droite
recopie le bit de signe. C'était faux : le source de l'émulateur montre un décalage
logique.

## IADD

Addition entière

### Description

IADD interprète ses deux opérandes comme des entiers et effectue une
addition. Le résultat est stocké dans le premier opérande, qui est toujours un
registre. Les bits de débordement sont abandonnés.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `IADD DSTREG, Immediate` | `DSTREG = DSTREG + Immediate` |
| `IADD DSTREG, SRCREG`    | `DSTREG = DSTREG + SRCREG`    |

## ISUB

Soustraction entière

### Description

ISUB interprète ses deux opérandes comme des entiers et effectue une
soustraction. Le résultat est stocké dans le premier opérande, qui est toujours un
registre. Les bits de débordement sont abandonnés.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `ISUB DSTREG, Immediate` | `DSTREG = DSTREG - Immediate` |
| `ISUB DSTREG, SRCREG`    | `DSTREG = DSTREG - SRCREG`    |

## IMUL

Multiplication entière

### Description

IMUL interprète ses deux opérandes comme des entiers et effectue une
multiplication. Le résultat est stocké dans le premier opérande, qui est
toujours un registre. Les bits de débordement sont abandonnés.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `IMUL DSTREG, Immediate` | `DSTREG = DSTREG * Immediate` |
| `IMUL DSTREG, SRCREG`    | `DSTREG = DSTREG * SRCREG`    |

## IDIV

Division entière

### Description

IDIV interprète ses deux opérandes comme des entiers et effectue une division.
Le résultat (quotient) est stocké dans le premier opérande, qui est toujours un
registre. Le quotient est tronqué vers zéro (comme en C). Un diviseur nul
lève `DivisionError`. (`-2147483648 / -1` déborde ; l'émulateur effectue alors une
division `int32` de l'hôte, qui provoque une exception sur certains hôtes. Évitez-la ; il en va de même
pour `IMOD`.)

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `IDIV DSTREG, Immediate` | `DSTREG = DSTREG / Immediate` |
| `IDIV DSTREG, SRCREG`    | `DSTREG = DSTREG / SRCREG`    |

## IMOD

Modulo entier

### Description

IMOD interprète ses deux opérandes comme des entiers et effectue une division.
Le reste de cette division est stocké dans le premier opérande, qui est
toujours un registre. Le reste a le signe du dividende (comme en C), donc
l'`IMOD` d'un nombre négatif est négatif ou nul : utilisez d'abord [IABS](#iabs) ou rajoutez
le module pour obtenir un vrai modulo mathématique. Un diviseur nul lève
`DivisionError`.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `IMOD DSTREG, Immediate` | `DSTREG = DSTREG % Immediate` |
| `IMOD DSTREG, SRCREG`    | `DSTREG = DSTREG % SRCREG`    |

## ISGN

Changement de signe entier

### Description

ISGN interprète le registre opérande comme un entier et inverse son signe.

### Variantes et actions

| Forme         | Action effectuée   |
| ------------- | ------------------ |
| `ISGN DSTREG` | `DSTREG = -DSTREG` |

## IMIN

Minimum entier

### Description

IMIN interprète ses deux opérandes comme des entiers. Il prend ensuite le
minimum (la plus petite) des deux valeurs et le stocke dans le premier opérande,
qui est toujours un registre.

### Variantes et actions

| Forme                    | Action effectuée                 |
| ------------------------ | -------------------------------- |
| `IMIN DSTREG, Immediate` | `DSTREG = min(DSTREG, Immediate)` |
| `IMIN DSTREG, SRCREG`    | `DSTREG = min(DSTREG, SRCREG)`   |

## IMAX

Maximum entier

### Description

IMAX interprète ses deux opérandes comme des entiers. Il prend ensuite le
maximum (la plus grande) des deux valeurs et le stocke dans le premier opérande, qui
est toujours un registre.

### Variantes et actions

| Forme                    | Action effectuée                 |
| ------------------------ | -------------------------------- |
| `IMAX DSTREG, Immediate` | `DSTREG = max(DSTREG, Immediate)` |
| `IMAX DSTREG, SRCREG`    | `DSTREG = max(DSTREG, SRCREG)`   |

## IABS

Valeur absolue entière

### Description

IABS interprète le registre opérande comme un entier et prend sa valeur absolue.

### Variantes et actions

| Forme         | Action effectuée       |
| ------------- | ---------------------- |
| `IABS DSTREG` | `DSTREG = abs(DSTREG)` |

## FADD

Addition flottante

### Description

FADD interprète ses deux opérandes comme des flottants et effectue une addition.
Le résultat est stocké dans le premier opérande, qui est toujours un registre.
Les résultats suivent la simple précision IEEE-754.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `FADD DSTREG, Immediate` | `DSTREG = DSTREG + Immediate` |
| `FADD DSTREG, SRCREG`    | `DSTREG = DSTREG + SRCREG`    |

## FSUB

Soustraction flottante

### Description

FSUB interprète ses deux opérandes comme des flottants et effectue une
soustraction. Le résultat est stocké dans le premier opérande, qui est toujours un
registre. Les résultats suivent la simple précision IEEE-754.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `FSUB DSTREG, Immediate` | `DSTREG = DSTREG - Immediate` |
| `FSUB DSTREG, SRCREG`    | `DSTREG = DSTREG - SRCREG`    |

## FMUL

Multiplication flottante

### Description

FMUL interprète ses deux opérandes comme des flottants et effectue une
multiplication. Le résultat est stocké dans le premier opérande, qui est
toujours un registre. Les résultats suivent la simple précision IEEE-754.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `FMUL DSTREG, Immediate` | `DSTREG = DSTREG * Immediate` |
| `FMUL DSTREG, SRCREG`    | `DSTREG = DSTREG * SRCREG`    |

## FDIV

Division flottante

### Description

FDIV interprète ses deux opérandes comme des flottants et effectue une division.
Le résultat (quotient) est stocké dans le premier opérande, qui est toujours un
registre. Un diviseur de 0.0 lève `DivisionError` (il n'y a pas d'infini).

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `FDIV DSTREG, Immediate` | `DSTREG = DSTREG / Immediate` |
| `FDIV DSTREG, SRCREG`    | `DSTREG = DSTREG / SRCREG`    |

## FMOD

Modulo flottant (reste de la division)

### Description

FMOD interprète ses deux opérandes comme des flottants et effectue une division
en virgule flottante. Il prend ensuite le reste de cette division lorsque la
partie fractionnaire du résultat est abandonnée, et le stocke dans le premier
opérande, qui est toujours un registre. Le résultat garde le signe du dividende
(comme le `fmod` du C) ; un diviseur de 0.0 lève `DivisionError`.

### Variantes et actions

| Forme                    | Action effectuée              |
| ------------------------ | ----------------------------- |
| `FMOD DSTREG, Immediate` | `DSTREG = DSTREG % Immediate` |
| `FMOD DSTREG, SRCREG`    | `DSTREG = DSTREG % SRCREG`    |

## FSGN

Changement de signe flottant

### Description

FSGN interprète le registre opérande comme un flottant et inverse son signe.

### Variantes et actions

| Forme         | Action effectuée   |
| ------------- | ------------------ |
| `FSGN DSTREG` | `DSTREG = -DSTREG` |

## FMIN

Minimum flottant

### Description

FMIN interprète ses deux opérandes comme des flottants. Il prend ensuite le minimum
(la plus petite) des deux valeurs et le stocke dans le premier opérande, qui est
toujours un registre.

### Variantes et actions

| Forme                    | Action effectuée                 |
| ------------------------ | -------------------------------- |
| `FMIN DSTREG, Immediate` | `DSTREG = min(DSTREG, Immediate)` |
| `FMIN DSTREG, SRCREG`    | `DSTREG = min(DSTREG, SRCREG)`   |

## FMAX

Maximum flottant

### Description

FMAX interprète ses deux opérandes comme des flottants. Il prend ensuite le maximum
(la plus grande) des deux valeurs et le stocke dans le premier opérande, qui est
toujours un registre.

### Variantes et actions

| Forme                    | Action effectuée                 |
| ------------------------ | -------------------------------- |
| `FMAX DSTREG, Immediate` | `DSTREG = max(DSTREG, Immediate)` |
| `FMAX DSTREG, SRCREG`    | `DSTREG = max(DSTREG, SRCREG)`   |

## FABS

Valeur absolue en virgule flottante

### Description

FABS interprète le registre opérande comme un flottant et prend sa valeur
absolue.

### Variantes et actions

| Forme         | Action effectuée       |
| ------------- | ---------------------- |
| `FABS DSTREG` | `DSTREG = abs(DSTREG)` |

## FLR

Arrondi vers le bas en virgule flottante (floor)

### Description

FLR interprète le registre opérande comme un flottant et l'arrondit vers le bas à
une valeur entière. Notez que le résultat n'est pas converti en entier,
mais reste un flottant.

### Variantes et actions

| Forme        | Action effectuée         |
| ------------ | ------------------------ |
| `FLR DSTREG` | `DSTREG = floor(DSTREG)` |

## CEIL

Arrondi vers le haut en virgule flottante (ceiling)

### Description

CEIL interprète le registre opérande comme un flottant et l'arrondit vers le haut à
une valeur entière. Notez que le résultat n'est pas converti en entier,
mais reste un flottant.

### Variantes et actions

| Forme         | Action effectuée        |
| ------------- | ----------------------- |
| `CEIL DSTREG` | `DSTREG = ceil(DSTREG)` |

## ROUND

Arrondi à la valeur entière la plus proche en virgule flottante

### Description

ROUND interprète le registre opérande comme un flottant et l'arrondit à la
valeur entière la plus proche. Notez que le résultat n'est pas converti en
entier, mais reste un flottant.

### Variantes et actions

| Forme          | Action effectuée         |
| -------------- | ------------------------ |
| `ROUND DSTREG` | `DSTREG = round(DSTREG)` |

## SIN

Calcul du sinus

### Description

SIN interprète le registre opérande comme un flottant et calcule le sinus de
cette valeur. La fonction sinus interprète son argument en radians.

### Variantes et actions

| Forme        | Action effectuée       |
| ------------ | ---------------------- |
| `SIN DSTREG` | `DSTREG = sin(DSTREG)` |

## ACOS

Arc cosinus

### Description

ACOS interprète le registre opérande comme un flottant et calcule l'arc
cosinus de cette valeur. Le résultat est donné en radians, dans l'intervalle 0 à
PI. Une valeur hors de -1.0 à 1.0 lève `ArcCosineError`.

### Variantes et actions

| Forme         | Action effectuée         |
| ------------- | ------------------------ |
| `ACOS DSTREG` | `DSTREG = acos(DSTREG);` |

## ATAN2

Arc tangente à partir de x et y

### Description

ATAN2 interprète les deux registres opérandes comme des flottants et calcule
l'angle d'un vecteur tel que Vx = SRCREG et Vy = DSTREG. Le résultat est
stocké dans le registre du premier opérande et est donné en radians, dans
l'intervalle -PI à PI. L'origine des angles est en (Vx  > 0, Vy = 0)
et les angles croissent en tournant vers (Vx = 0, Vy > 0). Notez l'ordre des
arguments : **y d'abord** (DSTREG), **x ensuite** (SRCREG). `ATAN2` avec les deux à zéro
lève `ArcTangent2Error`. Il n'y a ni `COS`, ni `TAN`, ni `ASIN` : déduisez-les
(`cos(x) = sin(x + PI/2)`, `tan(x) = sin(x) / cos(x)`).

### Variantes et actions

| Forme                  | Action effectuée                  |
| ---------------------- | --------------------------------- |
| `ATAN2 DSTREG, SRCREG` | `DSTREG = atan2(DSTREG, SRCREG);` |

## LOG

Logarithme naturel

### Description

LOG interprète le registre opérande comme un flottant et calcule le
logarithme de base e de cette valeur. Les valeurs nulles ou négatives lèvent
`LogarithmError`.

### Variantes et actions

| Forme        | Action effectuée        |
| ------------ | ----------------------- |
| `LOG DSTREG` | `DSTREG = log(DSTREG);` |

## POW

Élévation à une puissance

### Description

POW interprète les deux registres opérandes comme des flottants et calcule le résultat
de l'élévation du premier opérande à la puissance du second. Le
résultat est stocké dans le registre du premier opérande. Une base négative avec un
exposant non entier lève `PowerError`.

### Variantes et actions

| Forme                | Action effectuée                |
| -------------------- | ------------------------------- |
| `POW DSTREG, SRCREG` | `DSTREG = pow(DSTREG, SRCREG);` |

## BIOS de Vircon32

Le BIOS de Vircon32 est chargé d'initialiser le système, y compris
de gérer les erreurs système.

### Texture du BIOS

Il contient une texture du BIOS, accessible par programmation via la
texture **-1**.

![Police du BIOS V32](images/V32_BIOS_texture.png)

### Police du BIOS

Cette texture du BIOS contient un jeu de caractères, utilisé pour afficher du
texte à l'écran. Il reprend largement le jeu de caractères ASCII étendu (lettres
et symboles de dessin), bien qu'il y ait quelques caractères différents à
diverses positions.

Les régions des symboles dans la texture du BIOS sont les suivantes :

![Police du BIOS V32](images/V32_BIOS_font.png)

Ces régions sont déjà définies lorsque votre cartouche commence à s'exécuter.

## Spécifications binaires de Vircon32

Les formats binaires de Vircon32 sont les suivants :

### Format des instructions

![Format des instructions V32](images/V32_instruction_format.png)

| bits    | description                               |
| ------- | ----------------------------------------- |
| `31-26` | opcode                                    |
| `25`    | indicateur de valeur immédiate            |
| `24-21` | registre de destination                   |
| `20-17` | registre source                           |
| `16-14` | mode d'adressage (utilisé uniquement par `MOV`) |
| `13-0`  | numéro de port (utilisé uniquement par `IN` et `OUT`) |

Si le bit de **valeur immédiate** est positionné, un mot supplémentaire est lu pour
servir d'opérande à l'instruction.

Champs utilisés par chaque instruction :

| Instruction            | DSTREG (24-21)  | SRCREG (20-17)  | Mode d'adressage | Indicateur d'immédiat |
| ---------------------- | --------------- | --------------- | ------------ | ------------------- |
| `JMP`, `CALL`          | cible (forme registre) | -        | -            | cible (forme immédiate) |
| `JT`, `JF`             | registre testé  | cible (forme registre) | -     | cible (forme immédiate) |
| ALU/comparaison à deux opérandes | registre | registre      | -            | second opérande     |
| à un opérande (`NOT` ...) | registre     | -               | -            | -                   |
| `MOV`                  | voir [MOV](#mov) | voir [MOV](#mov) | 0-7        | quand `Imm` est utilisé |
| `IN`                   | registre        | -               | -            | -                   |
| `OUT`                  | -               | registre        | -            | valeur (forme immédiate) |
| `LEA`                  | registre        | registre de base | -           | décalage (s'il est non nul) |

Chaque instruction fait **1 mot**, ou **2 mots** quand l'indicateur d'immédiat est positionné.
Par exemple, `JMP _loop` fait 2 mots (le second est l'adresse), `JMP R3` en fait 1.

### ROM V32 empaquetée

![En-tête de ROM V32](images/V32_ROM_header.png)

Une fois assemblé sous forme objet, et empaqueté avec les éventuelles ressources graphiques ou
audio, on obtient cette ROM finale. Sa disposition générale est la suivante :

![Disposition de la ROM V32](images/V32_ROM_layout.png)

| mots  | description                  |
| ----- | ---------------------------- |
| 1-2   | "V32-CART"                   |
| 3     | version de Vircon32          |
| 4     | révision de Vircon32         |
| 5-20  | titre de la CART (l'octet 63 vaut 0x00) |
| 21    | version de la ROM            |
| 22    | révision de la ROM           |
| 23    | nombre de textures           |
| 24    | nombre de sons               |
| 25    | décalage de la ROM de programme (VBIN) |
| 26    | taille de la ROM de programme |
| 27    | décalage de la ROM vidéo (VTEX) |
| 28    | taille de la ROM vidéo       |
| 29    | décalage de la ROM audio (VSND) |
| 30    | taille de la ROM audio       |
| 31-32 | réservés                     |

La signature est `V32-CART` pour une cartouche et `V32-BIOS` pour un BIOS
(l'émulateur refuse de charger l'un à la place de l'autre). L'en-tête fait 128 octets
(32 mots), et la ROM de programme suit au décalage d'octet `0x80`. Les
décalages et tailles des mots 25-30 sont en **octets** depuis le début du
fichier, donc le premier mot de la ROM de programme (la signature VBIN) est en
`0x80`, son nombre de mots en `0x88`, et le code commence en `0x8C`. Les zones
programme, vidéo (textures) et audio (sons) se suivent :
`[header][VBIN program][VTEX textures...][VSND sounds...]`, sans espace entre elles,
et l'émulateur rejette un fichier dont un décalage, une taille ou la taille totale
ne correspond pas exactement. Il impose aussi ces limites :

| élément                 | limite                                                 |
| ----------------------- | ------------------------------------------------------ |
| taille du fichier       | un multiple de 4 octets                                |
| ROM de programme de la cartouche | de 1 mot à 128M mots                          |
| ROM de programme du BIOS | de 1 mot à 1M mots                                    |
| textures de la cartouche | 0-256, chacune de 1x1 à 1024x1024                     |
| sons de la cartouche    | 0-1024, chacun de 1 à 256M échantillons, 256M échantillons au total |
| BIOS                    | exactement 1 texture et exactement 1 son (jusqu'à 1M échantillons) |
| version/révision Vircon | ne doit pas être plus récente que celle de l'émulateur (1.0) |

### VBIN assemblé

Une fois le code assemblé, on obtient l'équivalent Vircon32 d'un fichier
objet, appelé fichier **VBIN**. Son en-tête est le suivant :

![En-tête VBIN V32](images/V32_VBIN_header.png)

| mots  | description                  |
| ----- | ---------------------------- |
| 1-2   | "V32-VBIN"                   |
| 3     | nombre de mots de données    |

Les mots du programme suivent l'en-tête de 3 mots (12 octets). Notez les
décalages en mots (et le fait qu'un mot fait 4 octets). Cela vous sera utile pour calculer des
décalages lors du débogage. Un VBIN ne contient aucune information de relocalisation : les adresses
sont fixées à l'assemblage, pour la base de la cartouche (`0x20000000`) ou du
BIOS (`0x10000000`). Plusieurs fichiers objets nécessitent un éditeur de liens (`v32asld`
de [v32as], ou [v32cc]).

### Texture VTEX

Toutes les ressources d'image, une fois traitées, sont stockées au format VTEX de Vircon32,
dont l'en-tête est le suivant :

![En-tête VTEX V32](images/V32_VTEX_header.png)

| mots  | description                  |
| ----- | ---------------------------- |
| 1-2   | "V32-VTEX"                   |
| 3     | largeur en pixels            |
| 4     | hauteur en pixels            |

Les données de pixels suivent : `width   x  height` mots, ligne par ligne
depuis le pixel en haut à gauche, chacun étant une couleur au [format de couleur du
GPU](#format-binaire-des-couleurs-du-gpu) (`0xAABBGGRR`). Une texture fait au plus
1024x1024. Le GPU conserve chaque texture comme une image complète de 1024x1024 : l'image
chargée occupe son coin supérieur gauche et les pixels restants valent
`0x00000000` (noir transparent).

### Son VSND

Chaque ressource audio est stockée au format VSND de Vircon32 :

| mots  | description                  |
| ----- | ---------------------------- |
| 1-2   | "V32-VSND"                   |
| 3     | nombre d'échantillons        |

(un en-tête de 12 octets) suivi d'autant d'échantillons de 32 bits, au [format
d'échantillon du SPU](#format-binaire-du-spu) (stéréo signée 16 bits, 44 100 échantillons
par seconde). Une cartouche contient jusqu'à 1024 sons, avec au plus 256M
échantillons au total.

### Fichier de carte mémoire

Un fichier de carte mémoire commence par la signature de 8 octets `V32-MEMC`, suivie
des 256k mots (1 Mo) de données de la carte ; le fichier doit faire exactement 8 +
1 048 576 octets, sinon l'émulateur le rejette. Son contenu apparaît en mémoire
à partir de `0x30000000` ; la signature du fichier ne fait pas partie des
données adressables.

## Pièges et détails matériels

Une liste de contrôle des choses où l'on se trompe facilement :

  * **Tout est un mot.** Les adresses augmentent de 1 par mot, pas de 4.
    Les données `string` utilisent un mot entier par caractère ; il n'y a pas de chargement d'octet.
  * **La ROM est en lecture seule.** Les données que vous étiquetez avec `integer`, `string`, ... résident
    dans la cartouche et ne peuvent pas être écrites. Les variables vont en RAM
    (`0x00000000`...), et la pile utilise le haut de la RAM ; tenez-les à distance.
  * **Les couleurs sont `0xAABBGGRR`**, pas `0xRRGGBBAA`.
  * **Les mauvaises valeurs écrites dans les ports GPU/SPU sont bornées ou ignorées sans message**, et non
    signalées ; un dessin qui « ne fait rien » peut venir d'une écriture bornée ou ignorée.
  * **Les lectures de mémoire non mappée se replient (alias)** : seuls les bits d'adresse 28-29 choisissent la page.
  * **La `RAM` démarre à zéro après chaque réinitialisation**, mais rien d'autre dans vos
    variables n'est initialisé pour vous.
  * **Les comparaisons écrasent leur premier opérande**, et il n'y a pas d'indicateurs :
    `ILT R1, 5` suivi de `JT R1, _label`. Copiez d'abord le registre si vous
    avez besoin de l'original.
  * **Le décalage à droite est logique** (`SHL R0, -n`), même pour les nombres négatifs.
  * **`MOVS`/`SETS`/`CMPS` traitent toujours au moins un mot** ; `CR` = 0 n'est pas une
    opération vide.
  * **La division par zéro est une erreur d'exécution** pour les entiers *et* les flottants, et
    `ACOS`, `ATAN2`, `LOG`, `POW` ont des erreurs de domaine ; aucune ne renvoie NaN ni l'infini.
  * **Les immédiats des instructions flottantes** sont convertis depuis le décimal (`FADD R0, 1`
    vaut `+1.0`) ; ceux des instructions entières ne le sont pas. `ATAN2` et `POW`
    n'ont pas de forme immédiate.
  * **Les zéros en tête** dans les nombres : décimal pour l'assembleur officiel, octal pour
    [v32as] (sauf avec `--standard`).
  * **`PUSH` ne prend que des registres** ; `MOV` ne peut pas stocker un immédiat en mémoire ni
    copier de mémoire à mémoire ; `LEA` ne peut pas prendre d'étiquette.
  * **Une trame fait 250 000 cycles.** Utilisez `WAIT` une fois par trame pour caler votre boucle
    principale à 60 FPS ; le dessin d'une trame est limité par le [budget de
    pixels](#budget-de-pixels-du-gpu).
  * **Les lectures de manette sont des nombres de trames**, pas des booléens : `IGT R0, 0` pour maintenu,
    `IEQ R0, 1` pour tout juste appuyé.
  * **Aucun registre ne survit à un appel** dans la convention d'appel d'origine ; voir
    [Convention d'appel](#convention-dappel).
  * **Le code auto-modifiant** ne fonctionne que depuis la RAM (la ROM de programme est en lecture seule),
    et les outils d'origine ne permettent pas d'écrire `IR`/`IV`.

---

[Présentation de v32ref](README.fr.md) · les séries de tutoriels : [v32as](v32as/README.fr.md), [v32cc](v32cc/README.fr.md), [v32cxx](v32cxx/README.fr.md), [v32lua](v32lua/README.fr.md), [v32sim](v32sim/README.fr.md)

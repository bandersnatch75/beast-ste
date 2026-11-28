# Son du STE (2026-10-11)

## Principe (repris de beast-falcon, docs/son.md)
- Le **lecteur de David Whittaker** de l'original (code 68000 : musique, sequences, echantillons)
  tourne tel quel sur le 68000 du STE. Banque de la plaine : `son_plaine.bin` (124 Ko) et ses 32
  corrections `sound_plain_patch.bin`, faites par beast-falcon (`make_assets.py sound`), copiees en
  `SONPLAIN.BIN` / `SONPLAIN.COR`.
- Corrections (`son_corriger`, `src/son.s`) : acces a Paula (`$dff0xx`) -> fausse Paula en memoire
  (`son_paula`), `$bfe001` -> octet factice, DMACON -> `son_dma_*` (une voix part de l'adresse et
  de la longueur de ses registres a cet instant ; a la fin du segment, elle reprend les registres
  actuels : la boucle), attente active -> `rts`.
- **4 voix comme l'Amiga** (un bruitage prend une voix a la musique) : deux fois moins de travail
  que les 8 voix separees du Falcon.
- A chaque VBL (`son_vbl`, appele par le VBL d'AGT) : demandes (`$500` morceau, `$538` bruitage,
  `$51c` arret), tick du lecteur (`$50e`), puis **mixage par le 68000** (le travail de Paula, comme
  la version TT de beast-falcon) : les trames qui manquent jusqu'a 40 ms devant la position de
  lecture du son DMA ; voix 0 et 3 a gauche, 1 et 2 a droite ; pas 16.16 (periode de Paula) ;
  volume par table a demi-echelle (deux voix par cote : somme sans ecretage) ; la premiere voix
  d'un cote ecrit, la seconde ajoute ; tampon de mixage puis copie dans l'anneau (2048 trames).

## Mesures (SONTEST.PRG / SONTEST6.PRG, morceau 2 de la plaine)
**Bug du premier essai** (entendu par le proprietaire : "une ou deux voix au lieu de quatre") :
les voix 2 et 3 etaient muettes. Cause : **RMAC (comme MadMac) evalue les expressions de gauche a
droite, sans priorite des operateurs** : `son_voix+3*VX_TAILLE` valait `(son_voix+3)*VX_TAILLE`.
Trouve par essais voix par voix (`-DSOLO=n`), compteurs de departs, releve des registres.
Les premieres mesures (13.7 % / 23.4 %) ne mixaient donc vraiment que 2 voix.

Part du processeur (boucle de duree connue avec et sans le son, 75 VBL), 4 voix :

| frequence | processeur |
|---|---|
| 12517 Hz | **48.9 %** |
| 6258 Hz | **27.1 %** (0.54 VBL par image a 25 img/s) |
Trop cher : un mixeur plus rapide est necessaire (voir Pistes).

Fidelite (`tools-py/compare_son.py`, contre le rendu de reference de beast-falcon
`son.py musique 2 30` : lecteur dans un emulateur 68000 + Paula en Python), 6258 Hz : energie par
bande identique a 1 dB pres jusqu'a 2 kHz, pas d'aigus au-dela de 3 kHz (moitie de la frequence) ;
enveloppes correlees a 0.75 ; niveau ~2.5 fois plus bas (demi-echelle par voix).
Choix du proprietaire (a l'ecoute) : **6258 Hz** ; frequence a adapter plus tard aux modes ou aux
scenes (plaine / souterrains).

## Mixeur rapide (2026-10-11)
- Un cote a la fois (gauche : voix 0 et 3 ; droite : 1 et 2), **ecrit directement dans l'anneau**
  (plus de tampon intermediaire ni de passe par voix).
- **Boucle deroulee** (saut calcule dans 256 iterations) ; position et pas d'une voix dans un seul
  registre, "fraction en haut, entier en bas" : `add.l pas,pos ; addx.w zero,pos` (12 cycles), la
  partie entiere sert d'index ; pointeur d'echantillon recale a chaque morceau (index 16 bits).
  ~104 cycles par cote et par trame (deux voix).
- **Voix parquees sur le silence** : le lecteur met les voix inactives en boucle sur 64 octets nuls ;
  leur "segment" finissait toutes les 30-40 trames et coupait le mixage en 5,5 morceaux par VBL
  (~1000 cycles chacun). Une voix qui reboucle sur un segment court (64 octets au plus) tout a zero
  est muette jusqu'a sa prochaine note (`VX_MUET`) : 2,2 morceaux par VBL.
- **Boucles a une voix** (l'autre muette, ~54 cycles par trame) **et a zero voix** (des zeros).
- Fidelite inchangee : enveloppes correlees a **0.975** avec la reference (l'ancien mixeur : 0.75),
  energie par bande identique a 1 dB pres jusqu'a 2 kHz.

| etape (6258 Hz, morceau 2) | mixage | son complet |
|---|---|---|
| mixage par voix + tampon | 27.1 % | 27.1 % |
| boucle deroulee par cote, directe | 27.1 % | 26.4 % |
| + voix parquees sur le silence = muettes | 20.2 % | 23.4 % |
| + boucles a une voix / a zero voix | 12.7 % | 16.6 % |
| + ecritures a deplacement fixe `k(a1)` (sans `addq`), pas garde tant que la periode ne change pas | **11.7 %** | **15.7 %** |
A 12517 Hz : 25.0 % (son complet). Lecteur original (tick) : 2.5 %. Mesures `SONTESTX.PRG`
(`-DESSAI` : mixage seul, lecteur seul, morceaux par appel).

- Piege : RMAC (options `+o` d'AGT) raccourcit `0(a1)` en `(a1)` : dans une boucle deroulee a
  saut calcule, toutes les iterations doivent avoir la meme taille : deplacements k = 2, 4...
- Essai abandonne : echantillons pre-divises pour se passer de la table de volume au volume 64 :
  aucune voix active n'est a 64 dans ce morceau (volumes 8, 12, 16, 24, 32 : enveloppes).

## Pistes
- Frequence selon le mode ou la scene (choix du proprietaire : 6258 Hz par defaut).
- Frequence au choix du joueur (Quality / Performance) ; bruitages seuls dans les passages charges.

## Outils
- `scripts/son.sh PROG.PRG [VBL] [sortie.wav]` : enregistrement (AVI de Hatari -> WAV).
- `tools-py/compare_son.py essai.wav reference.wav` : decalage, correlation des enveloppes,
  niveau, energie par bande.

## Souterrains (2026-10-14)
Banque `son_puits` de beast-falcon (`SONPUITS.BIN` / `.COR`), meme lecteur et meme mixeur (6258 Hz). Mesure en jeu
(`-DPROFIL` de `souter.cpp` : `son_vbl` chronometre) : 15 a 17 % du processeur (34 a 40 centiemes de VBL par image a
25 img/s) ; le lecteur ~2 %, le mixage ~13-15 % (`SOUTERE2` sans le lecteur : les voix muettes ne coutent presque
rien ; `SOUTERE3` sans le mixage).
Essai abandonne (a l'ecoute du proprietaire) : une trame sur deux calculee et ecrite deux fois (~3100 Hz effectifs) :
-25 % sur le son seulement (17 -> 13 centiemes par VBL : les ecritures et le lecteur restent), aigus degrades.

## Son mixe d'avance dans les temps morts (2026-11-26)
La plaine attend en moyenne ~0,4 VBL par image (images faciles : prete avant la 2e VBL), alors que le mixage tombe dans
l'interruption de chaque VBL, y compris pendant les images chargees. `son_produire` (src/son.s) produit maintenant le son
**tick par tick** : demandes, tick du lecteur, puis exactement les trames de ce tick (6258 Hz : 125 + 267/10000 par tick,
`son_fpt`, `son_acc` : le tempo de la VBL, 50,0533 Hz) ; la musique ne depend plus du moment du mixage.
- VBL (`son_vbl`) : jusqu'a `son_avance` (40 ms, comme avant). Boucle de jeu (`son_attente`, dans l'attente de la VBL de
  plaine.cpp) : un tick de plus tant que l'avance est sous `son_avance_max` (`SON_AVANCE` ms, `_son_avance_ms` ; borne :
  la moitie de l'anneau moins un tick). `son_occupe` (tas) : la VBL ne produit pas pendant ce temps.
- Prix : les demandes (bruitages, morceaux) partent apres le son deja mixe : jusqu'a `SON_AVANCE` ms au lieu de 40.
- **Defaut corrige au passage** : la position du DMA lue en 3 octets ($ff8909/0b/0d) pouvait etre fausse si le compteur
  changeait entre deux lectures : faux retard, l'ecriture repartait de la lecture (saut et retard dans le son). Rare avant,
  frequent avec `son_attente` (appelee sans cesse) : relue jusqu'a deux valeurs egales (`_son_retards` : compteur).
- Verifie (SONTESTL / SONTESTA : `-DSON_AVANCE=100`, 12517 Hz, `scripts/son.sh` 1800 VBL) : enveloppes par tranches de 3 s
  **identiques** avec et sans avance (decalage 0, correlation 1,00) ; production par tick contre l'ancien code : meme
  musique a un tick pres (20 ms, correlation 0,99).

| plaine entiere en combat (son) | a l'heure | 4 VBL |
|---|---|---|
| `PLAINE2S` (sans avance de plus) | 84.9 % | 218 |
| `PLAINEA6` (60 ms) | 85.9 % | 189 |
| `PLAINEA8` (80 ms) | 86.1 % | 144 |
| `PLAINEAX` (100 ms) | **87.1 %** | **139** |

**Retenu : 100 ms** (choix du proprietaire, 2026-11-26, a l'ecoute de `shots/film/ecoute_bruitages.mp4` : `PLAINEJ0` /
`PLAINEJX`, sauts sur place toutes les 2 s, sans musique (`-DSANS_MUSIQUE`) ni ennemis ; retard mesure entre le decollage a
l'image et le debut du bruitage : **48 ms** sans avance, **87 a 109 ms** avec). `SON_AVANCE` = 100 par defaut dans la
plaine, l'ecran de titre et les souterrains (`son_attente` dans leur boucle aussi). `PLAINEA0` : la plaine sans avance ;
`SOUTERZD` / `SOUTERZE` / `SOUTERZG` : `SOUTERD1` / `E1` / `JE` sans avance.

| parcours (images a 2 VBL) | sans avance | 100 ms |
|---|---|---|
| plaine entiere en combat (`PLAINEA0` / `PLAINE2S`) | 84.9 % | **87.1 %** |
| boule du griffon (`SOUTERZE` / `SOUTERE1`) | 91.3 % | **94.9 %** |
| jetpack zone 8 (`SOUTERZG` / `SOUTERJE`) | 52.7 % | 53.9 % |
| gouttes (`SOUTERZD` / `SOUTERD1`) | 79.9 % | 78.9 % (bruit de mesure) |

Films pour juger le retard des bruitages : `shots/film/combat_son40.mp4`, `combat_son100.mp4` (`scripts/avi.sh`).
Piege rencontre : les regles des variantes (`SONTEST%`, `PLAINE%`) ne dependent pas de `son.s` : effacer `build/src/son.o`
et le `.prg` de la variante pour relier le nouveau son.

## Mixeur prepare (2026-11-27)
Idee venue de LSPlayerSTE (shazz, MIT, novembre 2026 : MOD ProTracker converti hors ligne, mixage par mots longs, ~5 %
a 12517 Hz en mono). Son format (MOD) ne convient pas au lecteur de Whittaker ; la methode, si.

**Etude** (lecteur dans un emulateur 68000, beast-falcon `sound_ref.py`) : la musique a du vibrato (periode +-2, +-0,6 %,
sur la moitie des ticks), 70 a 400 couples echantillon x periode par morceau, jusqu'a 16 volumes (enveloppes). Plaine,
morceaux 2-4 (le titre, morceau 1, garde le mixeur d'origine), octets reellement joues a 6258 Hz :

| preparation | taille |
|---|---|
| hauteur de base (sans vibrato), volume a l'execution | 341 Ko (estimation ; fichier reel : 311 Ko) |
| + volumes dans les donnees (16 / 8 / 6 / 4 niveaux) | 1100 / 782 / 651 / 549 Ko |
| periodes exactes (vibrato garde) | 1,6 Mo |

Memoire libre apres le chargement de la plaine (EmuTOS, 4 Mo, `MEM_TAS`, 2026-11-27) : BEASTSTE ~468 Ko, BEAST2P ~312 Ko ;
le titre (TITREL, TITRE2D, ARBRE2P, bandeaux, menu, palettes) en prend 172 488 de plus, charge avec la plaine et garde
pendant la partie. Choix du proprietaire (a l'ecoute de `shots/son/plaine2_actuel.m4a` / `plaine2_simplifie.m4a`) :
**sans vibrato, volumes en puissances de 2 : acceptable**.

**Principe** (`tools-py/make_sonprep.py` -> `SONPREP.BIN`, `src/son.s` : `son_prep`, `prep_classer`, `pm_cote`) :
- Hors ligne : chaque note est rangee par sa cle (segment de depart, segment de boucle = registres de Paula a la fin de son
  premier tick) ; pour chaque cle et hauteur de base (periode la plus frequente de la note), le son est reechantillonne
  d'un seul tenant a 6258 Hz (attaque puis boucles), en octets non signes (+128). Note bouclee : attaque + un nombre
  entier de boucles (multiple de 4 trames a 0,5 % pres), retour en arriere a la fin ; tout l'echantillon boucle : ses
  donnees seules ; boucle = silence du lecteur : l'attaque seule. Table directe periode -> variante (pmin..pmax) : le
  vibrato change la periode presque a chaque tick (une recherche coutait 5 % du processeur).
- STE : trames par 4 (`son_dette` : 124 ou 128 par tick ; tick du lecteur inchange). Volume -> decalage d
  (`vol_dec` : 64 -> 1 comme la table d'origine / 2, 32 -> 2...). 4 trames par mot long : `lsr.l d`, masque
  ($ff >> d par octet), somme des deux voix d'un cote + (128 - biais), `eor.l #$80808080`, `movep.l` (un octet sur deux
  de l'anneau stereo) : 120 cycles pour 4 trames a deux voix. Changement de hauteur de base en cours de note : position
  x base nouvelle / ancienne.
- Notes absentes du fichier (bruitages, titre) : mixeur d'origine ; un cote mixte : le mixeur d'origine ecrit sa voix,
  la voix preparee est ajoutee par dessus (`bouclepa`). Sans `son_prep` (autres niveaux) : le code d'origine seul.

**Mesures** (`SONTESTZ` / `SONTESTQ` / `SONTESTY` : boucle etalon de 300 VBL, morceau 2, 6258 Hz) :

| | mixeur d'origine | mixeur prepare |
|---|---|---|
| son complet | 17,0 % | **11,2 %** |
| mixage seul (sans le lecteur) | 12,5 % | 8,5 % |
| lecteur de Whittaker | 3,5 % | 3,5 % |

Verifie : enregistrement du STE (`SONTESTW`, `scripts/son.sh`) contre le rendu Python du meme mixeur (`make_sonprep.py
... --wav ref.wav 2 60`) : enveloppes correlees a 0,958 ; avec les bruitages de la plaine (cote mixte) : son normal
(0,914 contre le mixeur d'origine, qui garde le vibrato). Ecoute : `shots/son/sontest_ste_orig6.m4a` / `sontest_ste_prep.m4a`.

**Frottement** (entendu par le proprietaire, une voix de gauche, absent du rendu "simplifie" de l'ecoute) : deux defauts.
1. *La vraie cause* : la boucle d'une note etait relevee a la fin de son premier tick ; le lecteur ne met le silence en
   boucle qu'au tick suivant (comme sur l'Amiga). La percussion de la voix 3 (`$12404`, 760 mots) bouclait donc sur
   tout son echantillon au lieu de s'eteindre : un bruit continu. La boucle est maintenant celle des registres au tick
   ou l'attaque finit (comme Paula) ; une cle par debut de note ; a la fin de l'attaque (`VA_ATT`), le STE verifie que
   les registres sont la boucle preparee, sinon la note s'arrete (`pm_avance`). Au passage, la note `$1d72` a une vraie
   boucle a part (`$3a6c`).
2. Hauteurs de base voisines (225 / 226, 358 / 359... : le vibrato deplace la periode la plus frequente d'une note) :
   deux variantes, et le vibrato passait de l'une a l'autre a chaque tick (un saut de position a chaque fois). Bases a
   2 % pres regroupees (`regrouper`, `GROUPE`).
Fichier : 66 variantes, 297 Ko de donnees (308 Ko). Son complet : **10,6 %** (17,0 % avec le mixeur d'origine).
Outils : `SONTESTC` (`-DCAPTURE` : trames produites recopiees dans `SONCAP.BIN`) contre le rendu Python (`Mixeur` de
make_sonprep.py, memes tailles de tick) : identiques (1 octet sur 150 000 trames, au tick 879, non explique) ; rendu par voix
(`Mixeur.jouer(rendu="voix")`) contre un reechantillonnage direct de chaque note : morceaux 2-4, enveloppes de chaque voix
correlees a 0,98-1,0. L'enregistrement de Hatari ne se compare pas a l'echantillon pres (meme avec le mixeur d'origine :
correlation de l'onde ~0,25) : comparer les octets. Ecoute : `shots/son/sontest_ste_prep3.m4a`.

Reste a faire : le brancher dans la plaine (`charger_son` : `SONPREP.BIN`, 308 Ko ; BEAST2P : ne tient qu'avec le titre
charge a part), et le faire produire par le convertisseur PC/Mac et INSTALL.PRG (il faut faire tourner le lecteur :
machine68k cote PC/Mac, le 68000 lui-meme cote STE).

### Branche dans la plaine (2026-11-27)

- `plaine.cpp` : `SON_PREP` (1 par defaut). Haut du tas partage (`tas_jeu`, `zone_prep` / `zone_titre`) : `SONPREP.BIN`
  en jeu, les fichiers du titre (TITREL.BIN, TITRE2D.BIN, ARBRE2P.BIN : `titre_donnees`) sur l'ecran de titre. Le titre
  part pendant l'ecran de chargement CHMARAIS (`ecran_chargement`) ; au retour des souterrains, pendant l'ecran de la
  sortie ; `titre_entrer` coupe le mixeur prepare (`son_prep_arret` : notes preparees en cours coupees) et relit le
  titre. Sans `SONPREP.BIN` (absent, memoire pleine) : mixeur d'origine, sans erreur.
- D'abord pas sur l'ecran de titre : le morceau 1 n'etait pas prepare, mais ses notes qui commencent comme une note
  preparee (meme debut, meme longueur) etaient jouees par le mixeur prepare, avec la boucle et les hauteurs des
  morceaux 2-4 : notes fausses (entendu par le proprietaire).
- **Ecran de titre (2026-11-28)** : `SONPREP1.BIN` (morceau 1 seul : 3 cles, 24 variantes, 224 486 octets ; Makefile)
  lu par `zone_titre` apres les fichiers du titre, `son_prep` dessus ; `zone_prep` l'arrete avant de l'ecraser
  (`son_prep_arret`). Chaque fichier n'a que ses morceaux : pas de note d'un autre morceau prise pour une des siennes.
  `TITRE_PREP` (1 par defaut ; 0 : le titre garde le mixeur d'origine). But : de la marge pour un dirigeable mobile.
  Enregistrements (`scripts/avi.sh BEASTT2 / BEASTT2O`) : enveloppes correlees a 0,997 / 0,993 (gauche / droite) avec le
  mixeur d'origine ; ecoute : `shots/son/titre_prep_v2.m4a`, `titre_orig_v2.m4a`. Memoire : titre + `SONPREP1.BIN` =
  317 160 octets (9 Ko de plus que `SONPREP.BIN`) : marge sur le titre `BEASTSTE` 248 Ko, `BEAST2P` 88 Ko.

  | titre, 2000 ticks, cycles ajoutes par image (`TITRE_CHARGE`) | 0 | 10 000 | 30 000 | 40 000 | 50 000 | 60 000 | 70 000 |
  |---|---|---|---|---|---|---|---|
  | mixeur d'origine (`BEASTT2O`, `BEASTTKO`, `BEASTTO3`-`TO7`) | 100 % | 100 % | 96,1 % | 93,7 % | 90,6 % | 86,7 % | 80,8 % |
  | mixeur prepare (`BEASTT2`, `BEASTTK`, `BEASTTM2`-`TM7`) | 100 % | 100 % | 100 % | **100 %** | 98,8 % | 97,0 % | 94,5 % |

  Marge du titre : ~20 000 cycles par image avec le mixeur d'origine, ~40 000 avec le mixeur prepare (20 000 a +20 000 :
  100 % aussi). Le titre a gagne depuis les mesures de `docs/ecrans-ste.md` (`BEASTTGJ`, + 10 000 : 99,3 %).
- Combat, plaine entiere (meme seance Hatari) :

| | `PLAINEOR` (origine) | `PLAINE2S` (prepare) |
|---|---|---|
| images a 2 VBL | 83.5 % | **88.6 %** |
| images de 4 VBL et plus | 150 | **67** |
| moyenne | 2.11 VBL | **2.05 VBL** |

- Memoire (Hatari, EmuTOS 4 Mo ; `BEASTMM`, `BEAST2M`) : titre 92,7 Ko, `SONPREP.BIN` 308 Ko, a la meme place.
  Marge en jeu (SONPREP lu) : `BEASTSTE` **257 Ko**, `BEAST2P` **97 Ko** (avant : 165 Ko et 5,7 Ko).
- `SONPREP1.BIN` fait aussi par le convertisseur PC/Mac et `INSTALL.PRG` (2026-11-28, docs/byod-ste.md).

### Chateau et jetpack (2026-11-28, version 0.7.2)
`SONPREPC.BIN` (banque SONCHAT, morceaux 1-3 : 7 cles, 57 variantes, 183 152 octets) et `SONPREPJ.BIN` (SONJET,
morceaux 1-3 : 9 cles, 54 variantes, 247 444 octets), lus avec le souterrain (`charger_son`, souter.cpp ; `SOUT_PREP`, 1
par defaut ; absents : mixeur d'origine), `son_prep` apres `son_init`, `son_prep_arret` avant le jingle de mort (morceau
0, pas prepare) et `son_fin`. L'arbre et le puits (SONPUITS, morceaux 1-4 : 362 Ko) ne tiendraient pas d'un seul fichier
(317 Ko libres au plus haut du tas). Memoire du jeu complet (`MEM_TAS`, `BEASTCM`, `BEASTJM`) : plus haut du tas au
chateau 3 105 120 (629 Ko libres), au jetpack 3 433 132 (309 Ko libres). Essai : `JET_TIR_MUET` (tirs des zones 8-9 sans
bruitage `$185`) : 1 par defaut depuis le meme jour (choix du proprietaire, zones 8 et 9 par coherence ; `SOUTERTE` /
`SOUTERTF` : avec le bruitage).

| parcours (images a 2 VBL, VBL / image) | mixeur d'origine | mixeur prepare | + tirs muets |
|---|---|---|---|
| Chateau zone 5 (`SOUTERSC` / `SOUTERMC`) | 85.0 %, 2.15 | **96.7 %, 2.03** | |
| Chateau zone 6 (`SOUTERSU` / `SOUTERCU`) | 78.6 %, 2.22 | **93.4 %, 2.07** | |
| Chateau zone 7 : hydre (`SOUTERSY` / `SOUTERCY`) | 76.2 %, 2.30 | **85.1 %, 2.19** | |
| Jetpack zone 8 (`SOUTERSE` / `SOUTERJE` / `SOUTERTE`) | 62.8 %, 2.43 | **73.6 %, 2.29** | **82.7 %, 2.19** |
| Jetpack zone 9 : boss (`SOUTERSF` / `SOUTERJF` / `SOUTERTF`) | 83.7 %, 2.24 | **89.0 %, 2.17** | 89.8 %, 2.16 |

Son enregistre (Hatari, 48 s) contre le mixeur d'origine : enveloppes correlees a 0,984 / 0,993 (chateau zone 5) et
0,978 / 0,946 (jetpack zone 8). Ecoute : `shots/son/chateau_orig.m4a`, `chateau_prep.m4a`, `jetpack_orig.m4a`,
`jetpack_prep.m4a`, `jetpack_prep_sans_tir.m4a`. Le convertisseur PC/Mac et INSTALL.PRG les font (`sonprep(r, nom,
banque)` de recette_ste.py : source SONCHAT `$38698`, SONJET `$386F8`) ; memes fichiers en NTSC et en PAL (SONCHAT
identique, SONJET : 2 octets a `$1D2B2`, dans aucune note preparee). Valeurs par defaut (`SOUTERMC`, `CU`, `CY`, `JE`,
`JF`) : 96.7 %, 93.4 %, 85.1 %, 82.7 %, 89.8 % d'images a 2 VBL.

### Arbre et puits (2026-11-28)
Banque SONPUITS, morceaux 1-4 (1 l'arbre, 3 la zone 2 jusqu'au monstre, 2 la zone 3 et apres les combats, 4 le puits) :
362 Ko prepares, pour 317 Ko libres au plus haut du tas. Un instrument (`$9d9a` : tout l'echantillon de 20 Ko boucle, 21
hauteurs) prend 202 Ko a lui seul. `make_sonprep.py --sauf ADR` : ses notes laissees au mixeur d'origine (le cote ou il
joue passe par le chemin mixte). Essais (images a 2 VBL, `-Ofast`, variantes d'essai retirees ensuite) :

| fichier (taille) | L1 | D1 | G1 | E1 | Z5 | M1 | X1 | R1 | gain total |
|---|---|---|---|---|---|---|---|---|---|
| mixeur d'origine | 84.4 | 83.3 | 97.6 | 95.3 | 93.0 | 67.8 | 89.3 | 65.3 | |
| morceaux 1, 2, 4 (282 Ko) | 90.3 | 90.2 | 99.4 | 95.8 | 93.0 | 66.9 | 90.5 | 66.7 | + 17.0 |
| morceaux 3, 4 (208 Ko) | 84.4 | 83.3 | 97.6 | 95.1 | 97.9 | 74.2 | 89.3 | 64.9 | + 10.8 |
| 1-3 sans `$162e` (274 Ko) | 88.5 | 83.9 | 98.3 | 95.6 | 96.6 | 70.8 | 90.5 | 65.9 | + 14.2 |
| 1-3, 3 cles seulement (273 Ko) | 82.4 | 82.4 | 97.0 | 95.3 | 97.6 | 70.5 | 88.9 | 64.6 | + 2.8 |
| **1-4 sans `$9d9a` (153 Ko)** | **90.3** | **90.2** | **99.4** | **95.8** | **96.6** | **69.2** | **90.5** | **66.9** | **+ 23.0** |

Retenu : `SONPREPA.BIN` = morceaux 1-4 sans `$9d9a` (8 cles moins une, 153 308 octets), lu en dernier au chargement du
souterrain, dans ce qui reste (memoire pleine : mixeur d'origine ; `PREPA_FICHIER`, `PREPA_MORCEAUX`). Le mixeur prepare
ne tourne que pendant un morceau du fichier (`prep_suivre`, appele par `musique()` : bit n de `son_prep_morceaux`).
Ailleurs dans l'arbre et le puits : teleporteur (`SOUTERJ1`) 99.2 -> 98.4 %, bas du puits (`SOUTERU1`) 98.8 -> 97.9 %,
puits (`SOUTERMP`) 100 -> 99.8 % (chemin mixte un peu plus cher quand `$9d9a` joue). Memoire du jeu complet (`BEASTAM`,
`BEASTPM`, `BEAST2U`) : plus haut du tas 3 578 672, 167 Ko libres ; allers-retours verifies par captures. Son
(`SOUTERSL` / `SOUTERSM` : mixeur d'origine) : enveloppes correlees a 0,976 / 0,990 (arbre), 0,874 / 0,972 (zone 2 :
l'ecart est pendant le combat, 9-13 s, niveaux egaux) ; ecoute : `shots/son/arbre_orig.m4a`, `arbre_prep.m4a`,
`zone2_orig.m4a`, `zone2_prep.m4a`. SONPUITS identique en NTSC et en PAL. Convertisseur PC/Mac et INSTALL.PRG
(`sonprep(r, "SONPREPA", 0x38630)`) : `SONPREPA.BIN` identique au Makefile ; `install_test.sh whd` : 47 fichiers sur
47 identiques, 30,2 min.

# Fichiers compresses et chargement pendant les ecrans (2026-10-15)

But : reduire la taille du jeu sur le disque (11,8 Mo) sans allonger les chargements, comme beast-falcon
(`docs/optimisation.md` de beast-falcon : compression lzb, versions decalees recalculees au chargement).

## Resultat
| | taille du jeu (36 fichiers lus par BEASTSTE.PRG) |
|---|---|
| avant | 11,82 Mo |
| apres | **3,42 Mo** |

| fichier | avant | apres |
|---|---|---|
| SOUTERR6.BIN | 2 867 668 | 565 438 |
| CHATEAU.BIN | 2 520 036 | 483 170 |
| JETPACK.BIN | 2 554 312 | 483 176 |
| PLAINM8.BIN | 1 624 448 | 252 918 |
| OBJETS.BIN | 774 680 | 214 974 |
| OBJFIN.BIN | 451 472 | 128 374 |
| PSY / REFL / TITRE / TABLEAU.PCS | 4 x 65 908 | 19 630 / 29 400 / 37 692 / 51 826 |
| TITREL.BIN | 29 512 | 9 760 |

Restent tels quels : banques son (les echantillons ne se compressent pas : 124 -> 118 Ko), ecrans de chargement
(~18 Ko), CRANE / FELIC (lus par `lire_dans`), BEASTSTE.PRG, et les fichiers des variantes de test (PLAINE.BIN,
SOUTER*.BIN...). Rendu identique au pixel pres (PLAINEW1, PLAINEW2, SOUTERO1, SOUTERN1, SOUTERN3 : captures avec les
fichiers compresses et non compresses) ; donnees identiques octet par octet (sommes, `-DVERIF_LECTURE`).

## Format
- **Versions decalees du fond retirees** (`tools-py/compacte.py`) : le bloc FOND (plaine : `[ligne 200][version 16]
  [groupe 40]` ; souterrains, chateau, jetpack : `[version 16][ligne 184][groupe 40]` apres 25 lignes de marge) garde la
  version 0, les versions 1-15 sont mises a zero (la compression les reduit a presque rien). `compacte.py` verifie
  d'abord que le calcul du jeu retrouve les donnees d'origine.
- **Compression lzm** (`tools-c/lzm.c`, `build/lzm`) : variante "en mots" de lzb (beast-falcon `tools-c/lzb.c`) : jetons,
  longueurs et distances comptes en mots de 16 bits (le 68000 ne lit pas de mot long a une adresse impaire : toutes les
  copies sont alignees). Jeton = un mot (octet haut : mots litteraux ; octet bas : copie de M + 2 mots ; 255 : mots
  ajoutes). Fichiers ~10 % plus gros qu'en lzb, decompression 2,4 fois plus rapide sur 68000. En-tete "LZM1", taille,
  ecart ; decompression sur place (le flux lu en destination + ecart : 16-18 octets de plus que les donnees).
- Makefile : `$(HD)/PLAINM8.BIN` (plaine), `SOUTERR6/CHATEAU/JETPACK.BIN` (souter), `OBJETS/OBJFIN/TITREL.BIN` et
  les `.PCS` (brut) passent par `compacte.py` ; les autres `.BIN` sont copies.

## Lecture (`src/fichier.h`, `src/lzm.s`)
- `lire_fichier` (plaine.cpp et souter.cpp) : un fichier "LZM1" est lu en destination + ecart puis decompresse
  (`lzm_depack`), sinon lu tel quel. Les deux formats marchent partout (variantes de test avec les fichiers non
  compresses).
- `lzm_depack` (68000) : jeton lu en deux octets ; copies de 32 mots au plus par saut dans une chaine de `move.w`
  (le recouvrement, distance 1 mot comprise, marche mot par mot) ; plus longues par mots longs deroules par 8 (entree au
  milieu de la boucle pour le reste), distance 1 mot (remplissage) par mots longs.
- `fond_versions` : versions 1-15 du fond depuis la version 0 (version s, groupe j, plan p = `(w[j] << s) |
  (w[j + 1] >> (16 - s))`, `w[40] = w[0]`) : groupes 0-38 par le Blitter (decalage 16 - s, lecture d'avance FXSR,
  sans HOG, relance par `bset #7` jusqu'a la fin), groupe 39 par le 68000. Toujours appele (fichier compresse ou non).

## Durees (Hatari, STE 8 MHz ; la lecture du disque GEMDOS de Hatari ne coute rien)
`PLAINELZ.PRG`, `SOUTERLZ.PRG`, `SOUTERLC.PRG` (`-DCHRONO_LECTURE` : BENCH par `scripts/bench.sh`, temps par `_hz_200`) :

| | decompression | fond (Blitter) |
|---|---|---|
| plaine (PLAINM8.BIN) | 1,67 s | 0,71 s |
| arbre, puits (SOUTERR6.BIN) | 3,40 s | 0,65 s |
| chateau (CHATEAU.BIN) | 3,04 s | 0,65 s |

Etapes : lzb (format du Falcon, octets, copies alignees quand c'est possible) 8,3 s pour SOUTERR6 ; lzm (mots) 4,3 s ;
chaines de `move.w` pour les copies courtes 3,4 s. Le cout restant est surtout par sequence (68 000 sequences pour
SOUTERR6, ~39 octets chacune).

`plaine_charger` complet (relecture de la plaine) : ~12,4 s, dont la preparation des tables (`preparer_*`) ~7,7 s
(deja la avant la compression), donnees 2,6 s, objets 1,3 s. Depuis : **6,6 s**, preparation 2,15 s (ci-dessous).

## Chargement pendant les ecrans de chargement (comme l'original et beast-falcon)
Avant : l'ecran de chargement, puis la lecture sur ecran noir. Maintenant le texte defile par l'interruption VBL
(`charg_vbl`, appelee par `liste_vbl` via `vbl_texte` de `src/liste.s`, avant le son) pendant que le jeu lit :
`charg_debut` (montre l'ecran, lance le texte), lecture, `charg_fin` (attend la fin de l'ecran : bouton, Echap ou fin
du texte). Les ecrans durent 10 a 28 s (533 a 1381 VBL) : la lecture y tient, sauf si le joueur passe l'ecran tout
de suite (il reste alors sur l'image, texte arrete, jusqu'a la fin de la lecture).
- **Entree d'un souterrain** (`niveau_souterrain`) : l'ecran est en haut du tas (`CHARG_ZONE` = 53,5 Ko, retires du tas
  par `tas_limite` pendant la lecture) ; le module lit ses donnees puis appelle `souter_param_t::attente`
  (`souter_attente` : fin de l'ecran, tas rendu) avant de prendre l'affichage ; Echap : sortie `SO_SORTIE_ECHAP` (la
  plaine relue sur ecran noir, puis l'ecran de titre). Pic de l'arbre et du puits : 3 611 468 octets pour un tas de
  3 710 712 (Hatari, 4 Mo, EmuTOS) : ~45 Ko de marge avec l'ecran (99 Ko sans) ; chateau : 400 Ko de moins.
- **Sortie** : `plaine_charger(ecran)` alloue d'abord `fond0b_bloc` (192 Ko), y montre l'ecran de la sortie
  ("That wasn't a very valiant effort !", "You step outside again...", "The castle door slams shut..."), puis lit la
  plaine ; `charg_fin` recopie ensuite fond0 dans fond0b. Mort, Echap : ecran noir (pas d'ecran de chargement).
- Sans ecran (comme avant) : le lancement (plaine apres l'intro, ~3 s de plus), chateau -> jetpack (JETPACK.BIN :
  ~7,4 s de noir au lieu de ~4,2 s), fin de la zone 10. Piste pour le jetpack : CHATEAU.BIN et JETPACK.BIN ne
  different que par la carte et le fond ; ne relire que ces deux blocs.

## Preparation des tables de la plaine (2026-10-16)
`plaine_charger` passait ~8,2 s (STE 8 MHz, Hatari) dans les preparations apres la lecture : plus de la moitie de
l'ecran noir au lancement et de la relecture de la plaine. Mesure par `PLAINELZ.PRG` (`CHRONO_PAS` entre les fonctions,
puis entre les parties de chacune).

| | avant | apres |
|---|---|---|
| `preparer_tables_code`, `preparer_suites` | 15 ms | 15 ms |
| `preparer` (enregistrements des tuiles, densite d'arbres, bandes, fond0) | 1 205 ms | 735 ms |
| `preparer_lignes` (plans des lignes 0-174) | 6 525 ms | 1 435 ms |
| `preparer_trous_mur` | 505 ms | 215 ms |
| **total des preparations** | **~8,2 s** | **~2,4 s** |
| `plaine_charger` complet (`PLAINELZ.PRG` tel quel) | 12,4 s | **6,6 s** |

(Chaque `CHRONO_PAS` coute ~15 ms : affichage sur la console du TOS. Calibrage : une boucle de 1 M x `subq.l`/`bne`
prend 2,57 s pendant le chargement, ~12 % de plus que le calcul : interruptions et attentes de la memoire du ST.)

Ce qui coutait :
- `preparer_lignes` : 175 lignes x 768 colonnes, deux passes (compter, puis remplir), et a chaque couple un
  `genres[t * 25 + ly]` : gcc fait un `mulu.w #25` (~50 cycles sur 68000) par colonne. Or il n'y a que 14 401
  entrees pour 134 400 couples. Maintenant les 25 lignes d'une rangee de la carte sont traitees ensemble : par tuile,
  deux masques de 25 bits (`masques[t]` : lignes X, lignes S ; E = ni l'un ni l'autre), et pour une colonne le mot
  "lignes qui commencent une entree" = `~((E & E_prec) | (S & S_prec))` (une tuile X commence toujours une entree).
  1re passe : compteurs "verticaux" (bit ly du mot i = bit i du compteur de la ligne ly : une addition sur 32 bits
  compte les 25 lignes) ; 2e passe : seules les lignes de ce mot sont visitees (`bit_bas` : rang du bit le plus bas
  d'un octet), une entree garde sa colonne de depart dans `n` jusqu'a la suivante (n = 2 x colonnes), l'adresse de
  suite est prise dans `suites` (deja preparee). Le reste (~300 cycles par entree : ecritures) ne gagnerait plus
  que ~0,3 s en assembleur.
- `preparer` : indices 32 bits et `1UL << ly` (decalage variable sur 32 bits) par ligne de tuile ; densite d'arbres :
  un comptage de bits par groupe du monde et par rangee (10 752) au lieu d'un par demi-tuile (708).
- `preparer_trous_mur` : somme de 21 groupes a chaque changement de fenetre (fenetre glissante maintenant), et la
  boucle continuait jusqu'au bout du monde alors qu'apres `MUR_CHATEAU` rien ne change.

Resultats identiques octet par octet (variante de verification : anciennes fonctions executees apres les nouvelles,
enregistrements, lignes d'arbre, densites, 14 401 entrees et `lg`, trous du mur compares) ; captures PLAINEW1 et
PLAINEW2 identiques au pixel pres. Memoire : `genres` (8 850 octets) remplace par `masques` (2 832) et `bit_bas`
(256) : 5,7 Ko de BSS en moins, donc un tas plus grand d'autant (`BEASTMJ` : marge 70 852 -> 75 956 octets ; memes
allocations).

Piste : `tdata` n'est lu que pour etre recopie dans `recs` (430 ms) ; si `make_plaine.py` ecrivait directement les
enregistrements (32 octets par ligne de tuile) dans PLAINM8.BIN, la copie disparaitrait et le tas gagnerait ~210 Ko
(`recs` serait dans les donnees), pour un fichier un peu plus gros.

## A mesurer sur vraie machine (`docs/tests-materiel.md`)
Debit du disque (ACSI / SD, disquette), texte qui defile pendant les lectures GEMDOS, `fond_versions` au Blitter.

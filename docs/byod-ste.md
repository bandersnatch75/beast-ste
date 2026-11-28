# Le joueur apporte ses disques (BYOD), version STE

Modele : beast-falcon (`docs/sources-inventory.md`, `src/convert.i`, `INSTALL.PRG`). Les fichiers de donnees du jeu ne sont
pas fournis : ils se fabriquent depuis la copie du joueur. Choix du proprietaire (2026-11-06) : d'abord une conversion
sur PC/Mac, puis `INSTALL.PRG` sur le STE ; **les deux restent disponibles, au choix du joueur**.

Sources acceptees : les 2 IPF (edition US ou europeenne SPS 1357) ou une installation WHDLoad (`Init`, `Disk.1`, `Disk.2`).
Tout autre disque est refuse (empreinte, `disques.py` `EMPREINTES`).

## Conversion sur PC/Mac
`scripts/byod-kit.sh [dossier]` fait le dossier du convertisseur (defaut `build/byod/beast-ste-convert`) : les outils de
beast-ste et ceux de beast-falcon qu'ils utilisent, cote a cote. Le joueur lance, avec numpy, pillow et capstone :

    python3 tools-py/install_ste.py <dossier des disques> <dossier du jeu> [image du tableau]

| etape | outil |
|---|---|
| disques -> `assets/extracted`, `assets/etat` (28 etats) | `tools-py/disques.py` : `convert.i` transcrit en Python, sans emulateur |
| donnees non compressees (comme le Makefile) | `make_assets.py sound`, `make_plaine.py`, `make_objets.py`, `make_ecrans.py`, `make_souter.py`, `make_intro.py` |
| format du disque | `compacte.py` (`compacter`), `tools-py/lzm.py` (`tools-c/lzm.c` en Python, meme resultat) |

Depuis le 2026-11-26 (2 + 2 plans, docs/decisions.md) : `make_mur2p.py`, `make_titre2p.py` (`DEVANT=1`) et `make_arbre2p.py`
font `MUR2P.BIN`, `TITRE2D.BIN`, `ARBRE2P.BIN` (compresses comme `TITREL.BIN`) ; verifie : identiques a ceux du Makefile
(WHDLoad NTSC), jeu lance depuis le dossier converti. Le kit copie aussi `recipe_engine.py` de beast-falcon (importe par son
`make_assets.py` depuis peu : le kit ne tournait plus).
Depuis le 2026-11-27 (docs/son-ste.md, "Mixeur prepare") : `make_sonprep.py` fait `SONPREP.BIN` (morceaux 2-4 de la banque
de la plaine du joueur, son lecteur dans machine68k, `sound_ref.py` de beast-falcon copie par le kit), copie tel quel (pas
de LZM : echantillons, peu compressibles). machine68k est facultatif (`pip install machine68k`, paquets prets pour Mac,
Windows et Linux) : sans lui, l'etape est sautee avec un message et le jeu prend le mixeur d'origine.
INSTALL.PRG le fait aussi (`sonprep` de `recette_ste.py`) : en-tete, cles, table des periodes et variantes en clair (3,3 Ko
de nos decisions : adresses et longueurs dans la banque, hauteurs de base, longueurs, retours), puis chaque variante par une
operation nouvelle, **`reech`** (op 58) : la note rééchantillonnée depuis la banque de la plaine du joueur (source
`fichier($385D0)` : l'image du lecteur depuis $500), trame f = octet f * CLOCK // (base * 6258), en entiers (q = CLOCK / D
et le reste par trame : sans division ; `make_sonprep.reechantillonner` passe au meme calcul, fichier inchange). Le meme
`SONPREP.BIN` en NTSC et en PAL : les 2 octets de la banque PAL qui different ne sont dans aucune note preparee (verifie avec
la banque PAL de `beast-ste/build/byod/game_palw`). Verifie : `recette_ste.py check` 43 / 43 identiques ; `install_test.sh whd` : **43 fichiers sur 43
identiques**, 29,9 min (temps de `SONPREP.BIN` negligeable). Pas d'IPF ni de PAL sur cette machine pour l'essai sur STE.
Depuis le 2026-11-28 : aussi `SONPREP1.BIN` (morceau 1, ecran de titre ; `make_sonprep.py ... 1`), par le convertisseur
(`sonprep` d'`install_ste.py`) et INSTALL.PRG (`sonprep(r, "SONPREP1")`) ; meme fichier en NTSC et en PAL (ses notes
n'utilisent pas non plus les 2 octets qui different). Convertisseur (kit, `beast-falcon/orig/ShadowOfTheBeastNTSC`) :
`SONPREP.BIN` et `SONPREP1.BIN` identiques a ceux du Makefile, 31 s en tout. Depuis la 0.7.2 : aussi `SONPREPC.BIN` et `SONPREPJ.BIN` (chateau,
jetpack ; docs/son-ste.md) : identiques au Makefile, conversion en 39 s ; `install_test.sh whd` : **46 fichiers sur
46 identiques**, 30,1 min. `install_test.sh whd` : **44 fichiers sur 44 identiques**, 30,0 min (3613 Ko libres au depart).
INSTALL.PRG les fait aussi (2026-11-26, `deux_plus_deux` de `recette_ste.py`) : les images viennent des sources comme pour les
autres fichiers (fond et mur de `chip`, logo par les operations de `TITREL.BIN`, sprites du dirigeable et du grand arbre), le
tramage par une operation nouvelle, **`trame`** (op 55 : par ligne et par index, `va | vb << 4 | k << 8` ; le pixel devient
`vb` si la matrice de Bayer 4 x 4 en (y + y0, x + x0) est sous `k`) : les generateurs passent par `make_mur2p.choix`, la
recette transmet ces decisions (trios, seuils : des nombres), les palettes par renvoi aux sources (796 octets en clair pour
toute la recette). `op_plans` du moteur ignorait son nombre de plans (toujours 4) : il ecrit maintenant 2 ou 4 plans. Formats
ajustes pour la recette : plans du mur de `MUR2P.BIN` ligne par ligne, dirigeable de `TITRE2D.BIN` sans masque (plan 2 | plan
3) et sans objets derriere les nuages. Verifie : `recette_ste.py check` 39 / 39 identiques ; `install_test.sh whd` (WHDLoad
NTSC) : **39 fichiers sur 39 identiques**, 30,8 min (30,4 avant), jeu lance depuis la sortie (titre). Pas d'IPF ni de PAL sur
cette machine pour le test : les operations lisent les memes octets que celles de `PLAINM8.BIN` et `TITREL.BIN`.

Version performance `BEAST2P.PRG` (2026-11-26, docs/plaine-ste.md) : `PP2P.BIN`, `OBJ2P.BIN`, `OBJF2P.BIN`.
- Convertisseur PC/Mac : `make_pp2p.py` puis `PP2P=1 make_objets.py [--finale]` (le kit copie `make_pp2p.py`) ; `PP2P.BIN`
  non compresse (comme dans `emu/hd`), les objets compresses ; verifie : identiques a ceux du Makefile (WHDLoad NTSC), 29 s.
- INSTALL.PRG : `OBJ2P.BIN` / `OBJF2P.BIN` par la recette des objets (`objets(r, fin, pp2p=True)` : memes operations,
  tables des places deduites) ; `PP2P.BIN` juste apres `PLAINM8.BIN`, avant la liberation de ses tuiles : en-tete et LUT du
  fond en clair (decisions), palettes par renvoi, puis une operation nouvelle, **`pp2p`** (op 56) : la carte de rendu de
  `PLAINM8.BIN` (colonnes >= `COL_B` renumerotees vers les tuiles de la region B) et les tuiles en 2 plans, faites depuis
  les tuiles d'origine en memoire (paire -> tuile ; couleur f -> `va | vb << 4 | k << 8` de la region, matrice de Bayer
  d'`op_trame`). Rien de l'original en clair (la carte vient de celle que le moteur a deja faite).
- Defaut du moteur trouve en chemin : `op_flip`, `op_crop`... echangent `rc_img` et `rc_img2`, qui n'ont pas la meme
  taille ($40000 et $24000) ; selon la parite des echanges, le tableau de l'intro (640 x 400) tombait dans le petit, la
  palette du chargeur ecrasait la fin de l'image (lignes 332 et suivantes) et `TABLEAU.PCS` ne passait plus sa somme
  ("these disks are not the expected ones"). `rc_vide` prend maintenant le grand tampon (`rc_img_g`) pour une image qui ne
  tient pas dans le petit (deux tampons de $40000 : "not enough memory" aux souterrains, la marge de `CI_NEED_MEM` est
  mince). `RC_RVB` aussi corrige ($38400 : 320 x 240 x 3 ; il debordait de 1 Ko). Piege de `install_test.sh` : il copie la reference du tableau
  dans le dernier `Rnnn.BIN` de `build/byod/refs` (effacer le dossier si le nombre de sorties baisse).
- Verifie : `recette_ste.py check` 42 / 42 identiques ; `install_test.sh whd` : **42 fichiers sur 42 identiques**.

`assets/` et les donnees intermediaires sont retires a la fin ; les fichiers du jeu sont deplaces a la fin seulement. Le
programme refuse de tourner dans un depot (il efface `assets/` a cote de lui). `BEAST_FALCON` : dossier des outils et
d'`assets/` de beast-falcon (defaut `~/Projets/beast-falcon`) ; `BEAST_TABLEAU` : image du tableau (`make_intro.py` ; sans
image : celle de 16 couleurs des disques, `$69220`).

## INSTALL.PRG sur le STE
`build/INSTALL.PRG` (`src/install/`), a cote de `BEASTSTE.PRG`, des disques et, en option, de `PAINTING.BMP` (640 x 400,
24 bits). Les deux chemins donnent le meme jeu ; les fichiers d'INSTALL.PRG sont ~4 % plus gros (3,52 Mo contre 3,22) :
compresseur leger `lz68.i`, meme format lzm, contenu decompresse identique.

| morceau | role |
|---|---|
| `conv.i`, `convio.i` | `convert.i` de beast-falcon en 68000 : disques (IPF compris) -> 28 etats, gardes dans `BEASTTMP\` |
| `tools-py/recette_ste.py` -> `recette_data.i` | les recettes : un bytecode a nous (aucun pixel ni couleur de l'original), en morceaux lzm |
| `recette.i` | le moteur : tuiles compilees, sprites, sons, reductions, PhotoChrome, BMP |
| `lz68.i` | compression lzm (hachage 12 bits, profondeur 16, fenetre glissante) |
| `install.s` | le programme : verifications, textes, somme de chaque sortie, fichiers mis en place a la fin seulement |

`recette_ste.py` compile les recettes **en les executant** dans le modele Python, sortie comparee a `build/data`
(`check` ; `refs <dossier>` : les references). Les copies ne prennent que des octets identiques en NTSC et PAL
(`Sources.permis`). Les images passent par nos algorithmes en entiers (`make_pcs.py`, `reduire.py`), sur PC comme sur STE.

Essais : `scripts/conv_test.sh [whd|ipf|pal|ipfpal]` (`CONVT.PRG`, sorties intermediaires dans `shots/conv/CONV`),
`scripts/install_fat.sh [whd|ipf|none|corrupt|frename|relire|disque]` : INSTALL.PRG sur une vraie image FAT16 (EmuTOS, IDE, sans le disque GEMDOS de Hatari, qui passe par le
systeme de fichiers du Mac et cache les erreurs de chemin et de `Frename`) ;
`scripts/install_test.sh CAS` (`whd`, `bmp`, `badbmp`, `again`, `ipf`, `pal`, `ipfpal`, `corrupt`, `none` ; `DOSSIER`, `TOS`,
`MEMSIZE`, `RESERVE=n` : n Ko de moins, seuil de memoire retire). `-DINSTALL_AUTO` (`INSTALA.PRG`) : sans touche, `MESURE`
= memoire libre puis duree (1/200 s, hexa).

Besoins mesures sous Hatari (STE 8 MHz, 4 Mo) :
- **Memoire : 3 525 Ko libres passent, 3 500 non** (IPF NTSC) ; seuil `CI_NEED_MEM` = 3 525 Ko, verifie au depart, memoire libre
  affichee. Une machine de 4 Mo offre 3 675 Ko (EmuTOS) ou 3 689 Ko (TOS 1.62) sans rien d'autre : **~150 Ko de marge**, a voir avec
  un vrai pilote de disque dur. Sinon : retirer accessoires et programmes AUTO, ou convertir sur PC/Mac.
- **Duree : 30,4 min** (WHDLoad ; 30,8 avec les fichiers des 2 + 2 plans, 2026-11-26), 31,5 min (IPF), **16,1 min sur Mega STE** ; Hatari ne compte pas le temps du disque dur en mode GEMDOS.
- **Disque :** pic de 21,2 Mo dossier compris (IPF, jeu) ; le programme demande 24 Mo libres.

## Comment la duree est passee de 69 a 30 min (2026-11-07)
| etape | avant | apres | comment |
|---|---|---|---|
| Psygnosis, Reflections, titre | 3 x 7,8 min | **3 x ~20 s** | `make_pcs.convertir_exact`, `op_pcsx` : couleurs de l'Amiga = 12 bits, comme le STE ; chaque couleur prend une variable libre, en un passage |
| Tableau | 9 min | 6,5 min | abandon d'un candidat des que sa distance depasse la meilleure (`pc_dist_ab`), table de carres signee ; resultat identique |
| Etats | 15,6 min | ~3 min | `plan_etats` : les 19 etats utiles sur 28, debuts de recettes partages, 6 sauvegardes `Tnn` : 46 decompressions au lieu de 522 ; resultat identique |
| Mega STE | - | x 0,5 | 16 MHz et cache pendant l'installation (`ci_mste_vite`), remis a la sortie |

Duree par fichier (2026-11-26, `INSTALA.PRG` sous Hatari, 42 sorties, 33,4 min) : tableau 6,7 min ; compression des gros
fichiers a l'ecriture (`lz68.i`) 12,5 min en tout (sans compression : 20,8 min) ; souterrains, chateau, jetpack hors
compression ~6 min ; plaine 1,9 ; lecture des disques et etats 1,9 ; objets (4 fichiers) 1,8 ; le reste < 2.

Tableau des disques precalcule (2026-11-26) : il est le meme chez tous les joueurs ; la recette donne les valeurs finales
des 63 variables de chaque ligne (`make_pcs.convertir`, `VALS` ; 25 Ko de nombres, comme les trios des 2 + 2 : des
decisions, pas des pixels), l'operation **`pcsp`** (op 57) ne fait que le dernier passage (choix des pixels, diffusion
d'erreur : `pc_ligne_p`, puis la fin de `pc_ligne`) ; fichier identique. Tableau 6,7 -> 2,8 min (reduction 640 x 400 ->
320 x 240 : 1,3 min ; dernier passage et ecriture : 1,5 min) ; **installation 33,4 -> 29,5 min**. Le BMP du joueur garde
la conversion complete (`op_si_bmp` saute maintenant `OP_BMP`, `OP_PCS` et `OP_SAUTE` : 9 mots).

Images exactes : Psygnosis 2 pixels differents de l'original sur 81 192, Reflections 60, titre 10, sans tramage ; fichiers bien plus petits
(`PSY.PCS` 16 Ko). Le tableau et le BMP du joueur gardent les k-moyennes : leur reduction cree des milliers de couleurs. Non retenu :
moins d'iterations sur le tableau (~3 min de plus a gagner, image changee), compression moins poussee (fichiers plus gros).

## Verifie (2026-11-07)
- `disques.py` : 56 fichiers extraits et 28 etats identiques aux references depuis WHDLoad NTSC ; 28 etats PAL. `CONVT.PRG` :
  28 etats identiques depuis IPF NTSC.
- **PC/Mac** (kit de `byod-kit.sh`, ~25 s) : 36 fichiers sur 36 identiques aux recettes apres decompression, WHDLoad NTSC, IPF US,
  WHDLoad PAL, IPF PAL ; PAL : `SONPLAIN.BIN`, `SONJET.BIN` different (2 octets en fin d'echantillons, comme sur Falcon).
  Un octet change dans `Disk.2` : refuse, rien d'ecrit. 
- **INSTALL.PRG** : 36 sur 36 apres decompression (memes tolerances) : WHDLoad et IPF, NTSC et PAL, `PAINTING.BMP`, BMP invalide (ignore),
  installation deja presente, TOS 1.62 ; disque corrompu : refuse, rien d'ecrit ; pas de disques : message. Jeu lance depuis la sortie
  (WHDLoad NTSC) : intro, tableau des disques, titre, plaine. Mega STE sous Hatari : 36 sur 36.
- **Sur image FAT16** (`install_fat.sh`, 2026-11-07) : 36 sur 36 depuis WHDLoad et depuis IPF, dossier `BEASTTMP` retire ; disque corrompu : refuse, dossier retire ; `Frename` ou
  relecture d'un fichier de travail refuses : arret avec message, `BEASTTMP` garde. Avant : `vasm` garde `"\\"` en deux octets, chemins invalides sur un vrai TOS (trouve sur le vrai
  Falcon, memes chaines ici) : les chemins s'ecrivent `"BEASTTMP",92,"C000.BIN"`. Duree sur cette image, temps du disque emule compris : 47 min (WHDLoad), 48 min (IPF), contre 30-31 min en mode GEMDOS.

Limites : pas essaye sur un vrai STE (`docs/tests-materiel.md`), ni sous Windows ou Linux. Une image du joueur sur PC/Mac qui n'est
pas en 640 x 400 passe par `resize` de Pillow, donc peut varier d'une version a l'autre (sans effet sur le jeu).

**A valider a l'oeil et a l'oreille** : logo, arbre du titre, tableau des disques (passes aux entiers), Psygnosis, Reflections, titre (couleurs exactes) ; sons PAL.

## Programme
`BEASTSTE.PRG` : les petites tables copiees de l'original (`fosse_marche`, `m_chute8`, `eb_chute_*`...) sont sorties du programme :
`TABLES.BIN`, fait par `make_tables.py` depuis les disques, lu par `tables_lire()`. Restent dans le code `guer_marche`,
`guer_attaque` : nos propres rangs, pas des copies. Traces tick par tick identiques a l'ancien programme sur 7 parcours.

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

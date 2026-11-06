# Le joueur apporte ses disques (BYOD), version STE

Modele : beast-falcon (`docs/sources-inventory.md`, `src/convert.i`, `INSTALL.PRG`). Les fichiers de donnees du jeu ne sont
pas fournis : ils se fabriquent depuis la copie du joueur. Choix du proprietaire (2026-11-06) : d'abord une conversion
sur PC/Mac, puis `INSTALL.PRG` sur le STE ; **les deux restent disponibles a la fin, au choix du joueur**.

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

`assets/` et les donnees intermediaires sont retires a la fin ; les fichiers du jeu sont deplaces a la fin seulement. Le
programme refuse de tourner dans un depot (il efface `assets/` a cote de lui). `BEAST_FALCON` : dossier des outils et
d'`assets/` de beast-falcon (defaut `~/Projets/beast-falcon`) ; `BEAST_TABLEAU` : image du tableau (`make_intro.py` ; sans
image : celle de 16 couleurs des disques, `$69220`).

## Verifie (2026-11-06)
- `disques.py` : 56 fichiers extraits et 28 etats identiques aux references depuis WHDLoad NTSC (`assets/extracted`,
  `shots/static`, zone 10 : `shots/static_colours`) ; extraits aussi depuis IPF US ; 28 etats PAL (`shots/static_pal`).
- Fichiers du jeu contre `emu/hd` : 35 sur 35 identiques (WHDLoad NTSC et IPF US, avec `tableau.png`) ; sans image :
  `TABLEAU.PCS` seul differe ; PAL : en plus `SONPLAIN.BIN`, `SONJET.BIN` (2 octets en fin d'echantillons, comme sur Falcon).
  IPF PAL et WHDLoad PAL : 35 fichiers identiques entre eux.
- Refus : un octet change dans `Disk.2`, dossier sans disques ; rien n'est ecrit.
- Jeu lance depuis ces fichiers sous Hatari (intro et tableau des disques, titre, plaine, fin de partie).
- Duree : environ 25 s sur le Mac de developpement.

Limites : les k-moyennes des images PhotoChrome (`make_pcs.py`) sont en virgule flottante : d'une machine a l'autre, un
`.PCS` pourrait differer de quelques pixels (sans effet sur le jeu). Pas essaye sous Windows ni Linux.

## INSTALL.PRG sur le STE (a faire)
Essai 68000 du 2026-11-06 : `convert.i` adapte (`bfset`, `divul`, `movec` retires) redonne les 28 etats, identiques, sous
Hatari STE 8 MHz au cycle pres : **14 min 26 s de temps STE** (23 s reelles), ecriture des etats comprise. Hatari ne compte
pas le temps du disque dur en mode GEMDOS. Une cinquantaine d'endroits propres au 68020+ dans tout `convert.i`.

Reste a ecrire en 68000 : les recettes des fichiers du STE, tuiles compilees (`morceau`, `tuile_code`, recherche des
morceaux identiques), PhotoChrome (`make_pcs.py` en entiers), compression lzm. Les reductions et la quantification faites
par Pillow (logo, arbre du titre, crane, tableau) passeront a nos algorithmes : **ces images changeront un peu, a valider a
l'oeil** ; `make_*.py` devra faire pareil pour rester le modele de reference. Les etats gardes en fichiers sur le disque de
travail evitent de les refaire (~30 s chacun).

## Programme
`BEASTSTE.PRG` : 607 octets en sequences de 12 octets ou plus communes avec les disques (recherche du 2026-11-06), dont
84 de zeros autour d'un `rts` : petites tables du jeu ecrites en C++ (`fosse_marche`, `m_chute8`, `eb_chute_*`...). Le
Falcon n'a plus de telle sequence (tables dans `RESIDENT.DAT`) : voir s'il faut faire pareil ici.

# Mesure de tous les niveaux (2026-10-15)

Cible : **2 VBL par image** (25 img/s, mode Quality, logique a 50 Hz). Mesure : histogramme de la duree d'affichage
reelle de chaque image (`liste_hist`, compte par le VBL de `src/liste.s`), dans la vraie boucle de jeu, **avec le son,
les ennemis et la logique**, sur des parcours scriptes (Hatari STE 8 MHz au cycle pres, 4 Mo, Blitter). Une image a
3 VBL ou plus est en retard ; la moyenne donne la cadence effective. Variantes : voir CLAUDE.md ("Mesure de tous les
niveaux") ; `NOMAKE=1 scripts/bench.sh PROG.PRG VBL` (souterrains : histogramme imprime avec la trace, `TRACE`).

| Niveau, parcours | Variante | Images | a 2 VBL | 3 VBL | 4+ VBL | VBL / image | img/s |
|---|---|---|---|---|---|---|---|
| Plaine, depart (cam. 640-3600 : grand arbre, foret) | `PLAINEZ1` | 1459 | 53 % | 39 % | 7 % | 2.54 | 19.6 |
| Plaine, foret dense et lac (3600-6600) | `PLAINEZ2` | 1687 | 81 % | 17 % | 3 % | 2.23 | 22.4 |
| Plaine, fin de la zone 0 (6600-10100) | `PLAINEZ3` | 1997 | 78 % | 20 % | 2 % | 2.25 | 22.2 |
| Plaine, zone 4 (10200 au chateau) | `PLAINEZ4` | 2554 | 86 % | 12 % | 2 % | 2.16 | 23.2 |
| **Plaine entiere** (640 au chateau, en combat) | `PLAINEMS` | 7726 | 76 % | 21 % | 3 % | 2.28 | 21.9 |
| Arbre : script 1 (echelle, sortie) | `SOUTERL1` | 396 | 87 % | 13 % | 0 % | 2.14 | 23.4 |
| Arbre : couloir des guerriers | `SOUTERG1` | 532 | 95 % | 5 % | 0 % | 2.06 | 24.3 |
| Arbre : gouttes | `SOUTERD1` | 470 | 69 % | 30 % | 1 % | 2.32 | 21.5 |
| Arbre : boule du griffon (coups, projectiles) | `SOUTERE1` | 362 | 18 % | 62 % | 20 % | 3.03 | 16.5 |
| Arbre : teleporteur | `SOUTERJ1` | 242 | 98 % | 0 % | 1 % | 2.05 | 24.3 |
| Zone 2 : a droite | `SOUTERZ5` | 262 | 74 % | 24 % | 2 % | 2.29 | 21.8 |
| Zone 2 : monstre | `SOUTERM1` | 120 | 69 % | 25 % | 6 % | 2.39 | 20.9 |
| Zone 3 : a droite | `SOUTERX1` | 261 | 73 % | 26 % | 1 % | 2.29 | 21.9 |
| Zone 3 : gardien (20 coups, explosion) | `SOUTERR1` | 494 | 67 % | 4 % | 28 % | 2.72 | 18.4 |
| Zone 3 : porte du bas, puis le bas du puits | `SOUTERU1` | 270 | 20 % | 3 % | 77 % | 3.83 | 13.0 |
| **Puits** : descente, remontee | `SOUTERMP` | 323 | **0 %** | 0 % | **100 %** | **4.38** | **11.4** |
| Chateau zone 5 (torche) | `SOUTERMC` | 458 | 84 % | 16 % | 0 % | 2.16 | 23.1 |
| Chateau zone 6 | `SOUTERCU` | 265 | 77 % | 23 % | 0 % | 2.23 | 22.5 |
| Chateau zone 7 : hydre (16 tirs, explosion) | `SOUTERCY` | 827 | 60 % | 24 % | 15 % | 2.56 | 19.5 |
| Jetpack zone 8 : vol, tirs | `SOUTERJE` | 561 | 58 % | 36 % | 6 % | 2.48 | 20.2 |
| Jetpack zone 9 : boss | `SOUTERJF` | 403 | 45 % | 28 % | 26 % | 2.84 | 17.6 |
| Zone 10 : plaine finale jusqu'au boss | `BEASTPX` | 3685 | 83 % | 16 % | 1 % | 2.19 | 22.8 |

(Images de 7 VBL ou plus exclues : chargement et fin du parcours.)

## Version 0.7.1 (2026-11-28)
Memes parcours, programmes de la 0.7.1 : plaine en 2 + 2 plans (herbe et mur ; BEAST2P : premier plan aussi), mixeur
prepare (plaine, titre), dirigeable mobile sur le titre. Variantes nouvelles : `PLAINEI1`-`I4` (= `PLAINEZ1`-`Z4` comme
BEASTSTE, `MUR2P`), `PLAINEI5`-`I8` (comme BEAST2P, `PP2P`). Souterrains : moteur commun aux deux programmes (variantes
de `souter.cpp`, mixeur d'origine). Lancees 8 a la fois (`bench.sh`, 42 s en tout). Images de 7 VBL et plus exclues.

| Niveau, parcours | Version | Variante | Images | a 2 VBL | 3 VBL | 4+ VBL | VBL / image | img/s |
|---|---|---|---|---|---|---|---|---|
| Plaine, depart (640-3600) | BEASTSTE | `PLAINEI1` | 1785 | 92.9 % | 6.6 % | 0.5 % | 2.08 | 24.1 |
| idem | BEAST2P | `PLAINEI5` | 1846 | 99.3 % | 0.6 % | 0.1 % | 2.01 | 24.9 |
| Plaine, foret dense et lac (3600-6600) | BEASTSTE | `PLAINEI2` | 1831 | 96.2 % | 3.2 % | 0.6 % | 2.04 | 24.5 |
| idem | BEAST2P | `PLAINEI6` | 1855 | 98.2 % | 1.7 % | 0.1 % | 2.02 | 24.8 |
| Plaine, fin de la zone 0 (6600-10100) | BEASTSTE | `PLAINEI3` | 2195 | 96.1 % | 3.6 % | 0.3 % | 2.04 | 24.5 |
| idem | BEAST2P | `PLAINEI7` | 2208 | 96.9 % | 3.1 % | 0.0 % | 2.03 | 24.6 |
| Plaine, zone 4 (10200 au chateau) | BEASTSTE | `PLAINEI4` | 2688 | 95.7 % | 3.8 % | 0.5 % | 2.05 | 24.4 |
| idem | BEAST2P | `PLAINEI8` | 2708 | 96.8 % | 3.0 % | 0.2 % | 2.03 | 24.6 |
| **Plaine entiere** en combat | BEASTSTE | `PLAINE2S` | 8568 | 95.3 % | 4.3 % | 0.4 % | 2.05 | 24.4 |
| idem | BEAST2P | `PLAINE2T` | 8688 | 97.8 % | 2.0 % | 0.1 % | 2.02 | 24.7 |
| Zone 10 jusqu'au boss | BEASTSTE | `BEASTPX` | 3941 | 95.9 % | 3.9 % | 0.3 % | 2.04 | 24.5 |
| idem | BEAST2P | `BEAST2X` | 3927 | 95.0 % | 4.8 % | 0.2 % | 2.05 | 24.4 |
| Ecran de titre (dirigeable mobile) | BEASTSTE | `BEASTT2` | 998 | 100 % | 0 % | 0 % | 2.00 | 25.0 |
| idem | BEAST2P | `BEAST2T` | 998 | 100 % | 0 % | 0 % | 2.00 | 25.0 |
| Arbre : echelle, sortie | les deux | `SOUTERL1` | 383 | 81.2 % | 18.3 % | 0.5 % | 2.19 | 22.8 |
| Arbre : couloir des guerriers | les deux | `SOUTERG1` | 537 | 96.5 % | 3.4 % | 0.2 % | 2.04 | 24.5 |
| Arbre : gouttes | les deux | `SOUTERD1` | 493 | 79.7 % | 18.5 % | 1.8 % | 2.23 | 22.5 |
| Arbre : boule du griffon | les deux | `SOUTERE1` | 524 | 94.3 % | 2.7 % | 3.1 % | 2.09 | 23.9 |
| Arbre : teleporteur | les deux | `SOUTERJ1` | 241 | 98.8 % | 0.4 % | 0.8 % | 2.04 | 24.5 |
| Zone 2 : a droite | les deux | `SOUTERZ5` | 280 | 88.9 % | 9.6 % | 1.4 % | 2.14 | 23.4 |
| Zone 2 : monstre | les deux | `SOUTERM1` | 117 | 65.8 % | 23.9 % | 10.3 % | 2.48 | 20.2 |
| Zone 3 : a droite | les deux | `SOUTERX1` | 279 | 88.9 % | 9.0 % | 2.2 % | 2.14 | 23.4 |
| Zone 3 : gardien (20 coups, explosion) | les deux | `SOUTERR1` | 496 | 64.3 % | 12.3 % | 23.4 % | 2.64 | 19.0 |
| Zone 3 : porte du bas, bas du puits | les deux | `SOUTERU1` | 481 | 99.0 % | 0.2 % | 0.8 % | 2.03 | 24.6 |
| Puits : descente, remontee | les deux | `SOUTERMP` | 645 | 100 % | 0 % | 0 % | 2.00 | 25.0 |
| Chateau zone 5 (torche) | les deux | `SOUTERMC` | 449 | 79.7 % | 20.0 % | 0.2 % | 2.20 | 22.7 |
| Chateau zone 6 | les deux | `SOUTERCU` | 259 | 72.2 % | 27.4 % | 0.4 % | 2.28 | 21.9 |
| Chateau zone 7 : hydre (16 tirs, explosion) | les deux | `SOUTERCY` | 902 | 72.5 % | 22.0 % | 5.5 % | 2.34 | 21.4 |
| Jetpack zone 8 : vol, tirs | les deux | `SOUTERJE` | 544 | 53.5 % | 37.3 % | 9.2 % | 2.56 | 19.5 |
| Jetpack zone 9 : boss | les deux | `SOUTERJF` | 499 | 79.4 % | 14.4 % | 6.2 % | 2.30 | 21.8 |

Depuis le 2026-10-16 : la plaine est passee de 84 % (`PLAINEMS`, 4 plans) a 95,3 % (BEASTSTE) et 97,8 % (BEAST2P) ;
zone 10 : 88 -> 96 / 95 %. Les plus loin de la cible : jetpack zone 8 (53,5 %, la camera avance toujours), gardien de la
zone 3 (23 % d'images de 4 VBL et plus : l'explosion), monstre de la zone 2, hydre, chateau zones 5-6, arbre (echelle,
gouttes) : 65 a 80 %. Quelques parcours des souterrains un peu en dessous des mesures d'octobre (chateau zone 6 :
77 -> 72 %, zone 5 : 84 -> 80 %, echelle : 87 -> 81 %, boss de la zone 9 : 83 -> 79 %).

**Cause de la baisse des souterrains (2026-11-28) : `-O2` au lieu de `-Ofast`** (`OPT` du Makefile, passe a `-O2` les
15-16 octobre pour que le jeu complet tienne en 4 Mo). Les programmes du 7 novembre (`~/Projets/beast-ste/emu/hd`, avec
leurs donnees) donnent deja les chiffres d'aujourd'hui (chateau zone 6 : 190 images a l'heure contre 187 ; echelle : 311
et 311) : rien depuis (liste refaite, mixeur prepare...). Les memes variantes recompilees avec `make OPT=-Ofast` :

| parcours | `-O2` (0.7.1) | `-Ofast` | octobre |
|---|---|---|---|
| Chateau zone 6 (`SOUTERCU`) | 72.2 % | 78.6 % | 77 % |
| Chateau zone 5 (`SOUTERMC`) | 79.7 % | 85.0 % | 84 % |
| Arbre : echelle (`SOUTERL1`) | 81.2 % | 84.9 % | 87 % |
| Arbre : gouttes (`SOUTERD1`) | 79.7 % | 83.6 % | 69 % (avant le saut de composition) |
| Jetpack zone 9 : boss (`SOUTERJF`) | 79.4 % | 84.3 % | 83 % |
| Chateau zone 7 : hydre (`SOUTERCY`) | 72.5 % | 76.3 % | 71 % |
| Jetpack zone 8 (`SOUTERJE`) | 53.5 % | 62.6 % | 56 % |
| Zone 3 : gardien (`SOUTERR1`) | 64.3 % | 65.1 % | 65 % |

Le moteur des souterrains seul (`souter_mod.o`, lie au jeu complet) : code 46 384 octets en `-O2`, 67 304 en `-Ofast`
(+ 21 Ko : la marge de BEAST2P sur le titre passerait de 75 a ~54 Ko).

**Fait le 2026-11-28 : souterrains en `-Ofast`** (Makefile : `OPT := -Ofast` pour `souter.o`, `souter_mod.o`, les
variantes `SOUTER*` et les modules `SOUTMOD*` ; la plaine reste en `-O2`). Programmes : BEASTSTE 252 -> 279 Ko, BEAST2P
256 -> 283 Ko. Memoire (`BEAST2M`, `BEASTMM`) : marge sur le titre BEAST2P **55 Ko** (en jeu : 76 Ko), BEASTSTE 216 Ko.
Allers-retours verifies par captures : puits (`BEASTPM`, `BEAST2U` pour BEAST2P), arbre (`BEASTAM`), chateau
(`BEASTCM`), chateau -> jetpack (`BEASTJM`).

| Parcours | Variante | avant (`-O2`) | Images | a 2 VBL | 3 VBL | 4+ VBL | VBL / image | img/s |
|---|---|---|---|---|---|---|---|---|
| Arbre : echelle, sortie | `SOUTERL1` | 81.2 %, 2.19 | 390 | **84.4 %** | 15.4 % | 0.3 % | 2.16 | 23.2 |
| Arbre : couloir des guerriers | `SOUTERG1` | 96.5 %, 2.04 | 540 | **97.6 %** | 2.2 % | 0.2 % | 2.03 | 24.6 |
| Arbre : gouttes | `SOUTERD1` | 79.7 %, 2.23 | 503 | **83.3 %** | 15.7 % | 1.0 % | 2.18 | 22.9 |
| Arbre : boule du griffon | `SOUTERE1` | 94.3 %, 2.09 | 528 | **95.3 %** | 2.3 % | 2.5 % | 2.08 | 24.1 |
| Arbre : teleporteur | `SOUTERJ1` | 98.8 %, 2.04 | 241 | **99.2 %** | 0.0 % | 0.8 % | 2.03 | 24.6 |
| Zone 2 : a droite | `SOUTERZ5` | 88.9 %, 2.14 | 285 | **93.0 %** | 5.6 % | 1.4 % | 2.10 | 23.8 |
| Zone 2 : monstre | `SOUTERM1` | 65.8 %, 2.48 | 118 | **67.8 %** | 23.7 % | 8.5 % | 2.43 | 20.6 |
| Zone 3 : a droite | `SOUTERX1` | 88.9 %, 2.14 | 280 | **89.3 %** | 9.3 % | 1.4 % | 2.13 | 23.5 |
| Zone 3 : gardien (20 coups, explosion) | `SOUTERR1` | 64.3 %, 2.64 | 502 | **65.3 %** | 13.1 % | 21.5 % | 2.59 | 19.3 |
| Zone 3 : porte du bas, bas du puits | `SOUTERU1` | 99.0 %, 2.03 | 483 | **98.8 %** | 0.0 % | 1.2 % | 2.05 | 24.4 |
| Puits : descente, remontee | `SOUTERMP` | 100 %, 2.00 | 645 | **100 %** | 0 % | 0 % | 2.00 | 25.0 |
| Chateau zone 5 (torche) | `SOUTERMC` | 79.7 %, 2.20 | 461 | **85.0 %** | 15.0 % | 0.0 % | 2.15 | 23.3 |
| Chateau zone 6 | `SOUTERCU` | 72.2 %, 2.28 | 266 | **78.6 %** | 21.1 % | 0.4 % | 2.22 | 22.5 |
| Chateau zone 7 : hydre | `SOUTERCY` | 72.5 %, 2.34 | 922 | **76.1 %** | 19.1 % | 4.8 % | 2.30 | 21.8 |
| Jetpack zone 8 : vol, tirs | `SOUTERJE` | 53.5 %, 2.56 | 573 | **62.8 %** | 31.8 % | 5.4 % | 2.43 | 20.6 |
| Jetpack zone 9 : boss | `SOUTERJF` | 79.4 %, 2.30 | 510 | **83.7 %** | 10.6 % | 5.7 % | 2.24 | 22.3 |

Restent loin de la cible : le jetpack de la zone 8 (63 %), le gardien de la zone 3 (explosion : 21,5 % d'images de 4 VBL
et plus), le monstre de la zone 2 (68 %), l'hydre (76 %), le chateau zone 6 (79 %).

Puis (0.7.2, docs/son-ste.md) : mixeur prepare au chateau et au jetpack, tirs du jetpack sans bruitage : chateau zone 5
**96.7 %**, zone 6 **93.4 %**, hydre **85.1 %**, jetpack zone 8 **82.7 %**, boss de la zone 9 **89.8 %**.

## Ou l'on diverge de la cible
**Corrige le 2026-10-16** : le puits (et le bas du puits) a **100 % a 2 VBL** (`SOUTERMP` : 645 images a 2 VBL ;
`SOUTERU1` : 477), voir docs/souterrains-ste.md ("Puits"). Analyse d'avant :
1. **Le puits** (et le bas du puits par la porte de la zone 3) : **4,4 VBL** par image, aucune a l'heure. Profil
   (`SOUTERQP`, centiemes de VBL par image) : composition 144, objets 158, pleins 49, effacement 45, son 108 (le son
   coute par VBL : plus l'image est longue, plus il pese). Causes : le puits est en mode A sur toutes ses lignes (fond
   noir : pas de mode B, `nb_b = 0`) et ses deux marges noires de 16 x 200 px (`SO_MARGE`, la fenetre de 288 px de
   l'original) sont dessinees comme des objets a chaque image (sauvegarde, dessin, effacement).
   Pistes : un tampon de mode B noir (les lignes sans tuile ne coutent plus rien) ; marges noires par la liste
   d'affichage ou ecrites une fois dans le ruban (la camera du puits ne bouge pas en x) au lieu de deux objets.
2. **Combats a beaucoup d'objets** : boule du griffon (3,0 : coups + projectiles + la boule), boss de la zone 9 (2,8 :
   12 objets du systeme B ; profil `SOUTERQF` : objets 87, logique 44, composition 68), gardien de la zone 3 (2,7 :
   l'explosion de 15 eclats), hydre (2,6), jetpack zone 8 (2,5 : profil `SOUTERQJ` : logique 56 dont systeme B 16,
   objets 67). Le cout des objets (sauvegarde + dessin + effacement au Blitter) domine.
3. **Depart de la plaine** (cameras 640-3600 : 2,5) : le grand arbre et la foret du depart (arbres 0.51 VBL par
   image en moyenne sur la plaine, `PLAINEMP`), plus les ennemis. Le reste de la plaine et la zone 10 sont a 2,2.

Profil de la plaine entiere (`PLAINEMP`, VBL par image, interruptions et son compris) : arbres 0.51, heros 0.29,
ennemis 0.25, mur (composition) 0.23, effacement des objets 0.15, liste 0.13, bandes 0.07, retouches 0.04, mur
(preparation) 0.04, bord 0.03, plans 0.02 ; 18 entrees de liste par image.

Ailleurs (arbre, zones 2-3 en marche, chateau zones 5-6, zone 10) : 70 a 98 % des images a l'heure, 2,05 a 2,3 VBL.

(Les profils `SOUTERP1` et `SOUTERQY` de cette serie sont incoherents, compteurs debordes ; les histogrammes sont
justes.)

## Apres l'optimisation "camera immobile" (2026-10-16)
Le moteur des souterrains ne recompose plus les lignes deja justes dans le ruban d'un tampon : camera, colonne du fond
et ligne du haut identiques a la derniere image de ce tampon (heros immobile : combats), ou le puits (lignes
nouvelles seulement). Sauf : carte changee (`decor_ver`), teleporteur, explosion ; les rangees des tuiles animees
changees sont composees (`composer_fenetre`, souter.cpp ; `-DSANS_SAUT` : tout recomposer, pour verifier). Rendu
identique au pixel pres (images figees de la boule du griffon, du boss de la zone 9 et du puits, avec et sans).

| Parcours | Avant (a 2 VBL, VBL / image) | Apres |
|---|---|---|
| Boule du griffon (`SOUTERE1`) | 18 %, 3.03 | **93 %, 2.10** |
| Boss de la zone 9 (`SOUTERJF`) | 45 %, 2.86 | **83 %, 2.25** |
| Gouttes (`SOUTERD1`) | 69 %, 2.32 | 84 %, 2.17 |
| Zone 2 a droite (`SOUTERZ5`) | 74 %, 2.29 | 94 %, 2.09 |
| Zone 3 a droite (`SOUTERX1`) | 73 %, 2.29 | 90 %, 2.12 |
| Hydre (`SOUTERCY`) | 60 %, 2.57 | 71 %, 2.34 |
| Couloir des guerriers (`SOUTERG1`) | 94 %, 2.06 | 97 %, 2.03 |
| Gardien de la zone 3 (`SOUTERR1`) | 67 %, 2.72 | 65 %, 2.56 |
| Jetpack zone 8 (`SOUTERJE`) | 57 %, 2.50 | 56 %, 2.50 (la camera avance toujours) |
| Puits (`SOUTERMP`) | 0 %, 4.38 (avant le 2026-10-16) | 100 %, 2.00 |

Profils (`SOUTERQE`, `SOUTERQF`, centiemes de VBL par image) : composition 112 -> 4 (griffon), 69 -> 11 (boss) ; il
reste les objets (~90 : sauvegarde, dessin, effacement) et la logique (~22-34).

## Plaine : meme optimisation (2026-10-16)
`composer` (plaine.cpp) : camera identique a la derniere image du tampon (et ruban, modes et mur inchanges) : ni
lignes en mode A, ni bord, ni mur recomposes (`cam_prec`, `mur_prec` ; `-DSANS_SAUT` pour comparer). Rendu identique
(images figees en combat a 4 endroits, avec et sans ; seul ecart : 1 pixel a la ligne 22, gigue du changement de
palette du bandeau, deja vue entre deux versions du programme). Profil (`PLAINEMP`) : arbres 0.51 -> 0.31, mur 0.23
-> 0.14 VBL par image.

| Parcours (combat) | Avant (a 2 VBL, VBL / image) | Apres |
|---|---|---|
| Plaine, depart (`PLAINEZ1`) | 53 %, 2.54 | **70 %, 2.37** |
| Foret dense et lac (`PLAINEZ2`) | 81 %, 2.23 | 88 %, 2.16 |
| Fin de la zone 0 (`PLAINEZ3`) | 78 %, 2.25 | 85 %, 2.17 |
| Zone 4 (`PLAINEZ4`) | 86 %, 2.16 | 90 %, 2.12 |
| Plaine entiere (`PLAINEMS`) | 76 %, 2.28 | **84 %, 2.20** |
| Zone 10 (`BEASTPX`) | 83 %, 2.19 | 88 %, 2.14 |

(En marche continue, la camera avance a chaque image : pas de gain ; le gain vient des coups et des arrets.)

## Mega STE a 16 MHz (2026-10-16)
AGT (`SYS_Configure`) remet le Mega STE a 8 MHz sans cache : le jeu y allait exactement comme sur un STE. Maintenant
`liste_mste` (src/liste.s, appelee juste apres) le passe a 16 MHz avec le cache (`$ffff8e21` = 3 ; `-DMSTE16=0` : 8 MHz
comme avant). Les changements de couleur et de registres video en cours d'image (entrees de la liste du Timer B,
plaine et souterrains) attendaient le debut de leur ligne sur le compteur d'adresse video, mais a 16 MHz l'attente
finissait trop tot (la moitie droite de la ligne precedente prenait les nouvelles couleurs : traits dans le ciel) :
sur Mega STE, chaque entree attend ensuite 43 tours de `dbra` (`_liste_delai` ; images figees identiques au STE de 36 a
50 tours sous Hatari). L'intro PhotoChrome repasse a 8 MHz (`pcs_ouvrir` / `pcs_fermer`). Images figees (PLAINEW1/W2,
SOUTERN1/N3/O1) identiques au pixel pres a celles du STE ; STE inchange.

| Parcours (Hatari, a 2 VBL, VBL / image) | STE 8 MHz | Mega STE 16 MHz |
|---|---|---|
| Plaine entiere (`PLAINEMS`) | 84 %, 2.20 | **98 %, 2.02** |
| Plaine, depart (`PLAINEZ1`) | 70 %, 2.37 | **97 %, 2.04** |
| Arbre : echelle (`SOUTERL1`) | 84 % | **99 %** |
| Arbre : guerriers (`SOUTERG1`) | 97 % | **100 %** |
| Arbre : gouttes (`SOUTERD1`) | 82 % | **99 %** |
| Arbre : boule du griffon (`SOUTERE1`) | 92 % | **98 %** |

Mesures : `MACHINE=megaste HATARI_EXTRA="--cpuclock 16" scripts/bench.sh PROG.PRG VBL`. A confirmer sur un vrai Mega STE
(fidelite du cache sous Hatari, `docs/tests-materiel.md`).

**2026-10-30 : 8 MHz par defaut** (`MSTE16` = 0). Retour d'un beta-testeur (vrai Mega STE, TOS 2.06, 4 Mo, V0.5) : le jeu
tourne, avec le son, mais l'image clignote et saccade au point qu'on ne voit rien ; ecran de titre et texte de
l'ecran de chargement aussi. Suspect principal : l'attente de 43 tours, calee sous Hatari, dont le cache du Mega STE
n'est sans doute pas fidele au cycle pres. Le Mega STE revient donc au rythme du STE (premiere colonne) ; `-DMSTE16=1`
garde la version 16 MHz pour la recaler sur le vrai materiel.

**2026-12-15 : cause probable trouvee.** Hatari 2.6.1 ne convertit pas la position dans la ligne a 16 MHz quand il calcule le
compteur d'adresse video (`video.c`, `Video_CalculateAddress`) : fin de ligne vue a la moitie de la ligne. Le delai de 43
tours corrigeait l'emulateur. Retire (`MSTE16=3`, variantes `BEAST16`, `BEAST162`, `BEAST16N`) ; test `MSTEST.PRG`. Le
tableau ci-dessus (mesures sous Hatari, delai compris) reste une estimation : a relever sur la vraie machine.

**2026-12-15 : 16 MHz par defaut** (`MSTE16` = 3). `BEAST16` et `BEAST162` bons sur le vrai Mega STE (variantes retirees). `compteur_faux` (src/liste.s) mesure le compteur video au lancement : juste
(vraie machine), pas de delai ; faux (Hatari a 16 MHz), 43 tours. Images figees du Mega STE identiques a celles du STE.

## Repartition de la charge dans la plaine (2026-11-26, herbe et mur en 2 + 2 plans)
Profil complete : postes `logique (ticks)` (les ticks de logique de l'image) et `attente` (VBL, tampon libre, `montrer`),
`PROF(13)` / `PROF(14)` de la boucle de jeu. `PLAINE2P` (plaine entiere en combat, son), `PLAINE2Q` (idem sans le son :
le son est reparti dans tous les postes, interruptions comprises ; sa part : par difference). VBL par image :

| poste | sans le son (cout propre) | avec le son |
|---|---|---|
| heros (dessin) | 0.22 | 0.30 |
| ennemis, creatures, explosions (dessin) | 0.20 | 0.27 |
| effacement des objets | 0.12 | 0.15 |
| **objets en tout** | **0.54** | **0.72** |
| premier plan (arbres 0.25, retouches 0.03, bord 0.02, plans 0.01) | 0.31 | 0.41 |
| logique (2 ticks) | 0.16 | 0.20 |
| liste d'affichage | 0.11 | 0.15 |
| bandes du fond, mur | 0.11 | 0.14 |
| **travail par image** | **1.30** | **1.69** (son : ~0.39) |
| attente | 0.72 | 0.52 |
| images a l'heure | **97 %** | 84 % |

### Le heros en detail (2026-11-26)
`PROFIL` : detail du dessin du heros (`prof_heros`, `ph_*` : objet_e pendant son dessin). `PLAINE2Q` (sans le son), cycles
par image : **total ~38 500** ; passes du Blitter 24 700 (64 % ; 3,1 passes, 50 lignes par image : ~500 cycles par ligne,
moitie le processeur qui programme le Blitter a chaque ligne (masques de fin = masque decale de la ligne, adresses), moitie
la copie des 4 plans) ; sauvegarde du decor sous le heros (lignes en mode A) 4 100 ; le reste en C ~9 800 (dont ~2 000 de
la mesure elle-meme : `prof_temps`), le heros et son poing (2 objets quand il frappe).
- Essai sans effet : segment de la premiere ligne par une table (au lieu de parcourir la liste) : 38 700 -> 38 500, retire.
- Essai abandonne : sauvegarde et remise du decor des objets au Blitter (`copie_rect_b`, transferts de ~20 mots, un par
  ligne au moins) : plus lent (effacement 0.12 -> 0.13 VBL, sauvegardes du heros 4 100 -> 4 500 cycles) : rectangles
  etroits (heros : 12 mots par ligne), le Blitter copie un mot en 8 cycles contre 10 pour `move.l` deroule, moins le
  reglage de chaque transfert.
- Cout du C seul (`PLAINE2C` : `-DMESURE_SANS_BLIT`, objet_e sans sauvegarde ni dessin, image fausse) : heros 0.05 VBL
  (7 700 cycles dont ~2 000 de mesure), ennemis 0.05 : ~0.08 VBL en tout. `objet_e` en assembleur en gagnerait peut-etre
  la moitie (~0.04 VBL).
- Bilan : le dessin est pres de la limite de la methode (masque different a chaque ligne : un transfert du Blitter par
  ligne). Pistes chiffrees, petites : `objet_e` en assembleur (~-4 000 cycles), restaurations au Blitter (effacement 0,12
  -> ~0,09 VBL). Les leviers qui comptent : le son (~0,39 VBL), le premier plan (0,31).

### Les postes en C (2026-11-26, `PLAINE2Q` : sans le son, VBL par image)
Logique detaillee (`PL(k)` de `logique()`, jeu.inl, `PROFIL`), centiemes de VBL par image (2 ticks) : heros, coeur,
explosions 2 ; passages 1 ; zones 0 ; ennemis 4 ; obstacles 2 ; creatures 4 ; evenements, piege, pic, guerriers 0 (13 en
tout ; le poste `logique (ticks)`, 0.16-0.18, compte aussi la boucle, les commandes et la mesure). Aucun point chaud : une
reecriture en assembleur serait toute la logique (jeu.inl) pour ~0.05-0.07.
- `liste` 0.11 : `preparer_liste` (chemin rapide : ~20 entrees retouchees par image) recalcule `registres` ~50 fois par image
  (`cible_de` : la ligne precedente, puis les registres video) : a revoir en C (adresses par structure, seule la part de la
  camera a refaire).
- `bandes (C)` 0.06 : decalages des 11 bandes et preparation de la composition (`divu16`, `decalage16`) ; ~0.03 a gagner.
- `objet_e` ~0.08 (heros et ennemis, voir plus haut) ; ~0.04 en assembleur.
- `plans (C)` 0.01 en moyenne, 0.11 sur les images ou la fenetre avance (avec `retouches`, deja en assembleur : ce sont
  ces images-la qui sont en retard).

### Liste d'affichage : chemin rapide sans `registres()` (2026-11-26)
`preparer_liste`, chemin rapide (la liste du tampon gardee, ~21 entrees retouchees par image) : avant, `registres()` deux fois
par entree (ligne y - 1 pour la cible de l'attente, ligne y pour les registres video), ~750 cycles par entree (fonction non
integree, 6 arguments). Maintenant les parts fixes sont notees a la construction de la liste (`retouche_noter` : genre du
tampon de la ligne `RG_*`, decalage, bande) et la part de la camera calculee une fois par image (`base[]`). Verifie :
`-DVERIF_LISTE` (compare a `registres()`, ecarts comptes) : **0 ecart** sur la plaine entiere en combat (`PLAINE2V`), l'ecran
de titre et la zone 10. Mesures : `preparer_liste` 0.11 -> 0.08 VBL (sans le son), poste liste 0.12 -> 0.09 (0.15 -> 0.12
avec le son) ; `PLAINE2S` 84.2 -> **85.4 %** d'images a l'heure (2.19 VBL). Reste : les listes refaites en entier (~130 fois
sur le parcours, quand les modes des lignes changent) coutent 190 000 a 240 000 cycles chacune (plus d'une VBL : autant
d'images en retard) ; c'est le chemin lent, en C (generation du code de chaque entree).

### Liste refaite en entier : 185 000 -> 77 000 cycles (2026-11-26)
Mesure seule (`PLAINE2R` : `-DMESURE_REFAITE`, la reconstruction forcee 10 fois sur une image sur 64, sans effet) : ~185 000
cycles, dont ~100 000 pour parcourir les 198 lignes (le test d'une ligne : ~130 cycles avec gcc, bien plus dans le corps de
la vraie boucle) et ~60 000 pour les 21 entrees. Etalon de la mesure : intervalle vide 173 cycles, boucle de 12 000 cycles
mesuree 13 800 (interruptions).
- Lignes a entree cherchees une fois par disposition (`le_y` : `structure_ver`, `pal_ver` de `preparer_palette`, bandeau,
  titre) au lieu d'une fois par tampon ; `entree`, `fin_entree`, `couleurs`, `registres`, `ligne_fixe` integrees
  (`always_inline` : +2,8 Ko de programme). Mesure seule : **~77 000 cycles** ; en jeu, ~88 000 (la recherche : le premier
  des 3 tampons).
- Verifie : `-DVERIF_LISTE` compare aussi les lignes gardees a une recherche refaite : 0 ecart (plaine entiere, titre,
  zone 10).
- `PLAINE2Q` (sans le son) : 96.8 -> **97.4 %** a l'heure, images de 4 VBL ou plus 42 -> 16. `PLAINE2S` (son) : 85.4 ->
  85.5 %, 2.19 -> **2.17 VBL**, images de 5 VBL ou plus 17 -> 2. Titre inchange (996 / 997).

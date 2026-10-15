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

# La plaine sur STE : analyse et choix du moteur

## Ce que montre l'original (une image, couleurs par ligne)
`tools-py/couleurs_plaine.py` (etat `chip.bin` de beast-falcon) :

| lignes | bande | vitesse (px/pas) | couleurs du fond par ligne |
|---|---|---|---|
| 0-96 | nuages (5 bandes) | 1, 1/2, 1/3, 1/4, 1/5 | 4-7 (gris) |
| 97-169 | montagnes (pitons) | 1/2 | 7 (degrade d'une couleur par ligne) |
| 170-199 | herbe (5 bandes) | 1, 2, 3, 4, 5 | 3-4 |

Par-dessus : premier plan (arbres, tuiles 32x25, lignes 0-174, 2 px/pas, **7 couleurs**), mur et
barriere (lignes 179-199, 7 px/pas), heros (sprites, ~13 couleurs), lune, dirigeables, ennemis.

## Pourquoi pas la solution du Falcon
Sur le Falcon : plans 0-4 = fond, 5-7 = premier plan, priorite par la palette. Le STE a 4 plans
(16 couleurs) : il faudrait 3 plans pour le fond (7 couleurs) + 3 pour le premier plan (7).
Impossible sans diviser les couleurs par deux. Il faut **composer** fond et arbres par logiciel.

## Architecture proposee
- **Lignes 0-174** : un ecran dont le defilement materiel (STE : adresse + `HSCROLL`) suit les
  arbres. Les groupes de 16 px **pleins** (arbre opaque) ne coutent rien : ils defilent avec
  l'ecran. Le fond est recompose a chaque image dans les groupes **vides** (copie) et
  **melanges** (masque).
- **Ligne par ligne**, un des deux modes, le moins cher : (A) ci-dessus ; (B) la ligne montre le
  tampon du fond de sa bande (son propre defilement materiel, gratuit) et les arbres y sont
  dessines puis effaces. Une ligne sans arbre (65 % de la carte en moyenne) ne coute rien.
  Necessite de changer adresse video et `HSCROLL` en cours de trame (Timer B, comme les
  displayports d'AGT), seulement aux lignes ou la source change.
- **Lignes 175-199** (herbe, mur) : une bande a defilement materiel par vitesse d'herbe (5),
  mur compose par-dessus.
- **Palette par bande** (AGT : `NE_ColourBurst`) : ciel 7 gris + 7 arbres = 14 couleurs ;
  zone du heros (montagnes + arbres + heros) : depasse 16, couleurs a partager (CryptoChrome).
- Largeur : 320 px affiches (le defilement materiel montre toute la largeur ; l'Amiga en montre
  288). Cadence : 25 img/s comme l'original (2 VBL par image).

## Mesures des primitives (BENCHC.PRG, 2026-10-11)
Hatari 2.6.1, STE 8 MHz au cycle pres (`--cpu-exact`), 175 lignes x 21 groupes x 40 fois, duree
en VBL (resolution ~3 %) : `scripts/bench.sh`.

| primitive (un groupe de 16 px, 4 plans) | cycles |
|---|---|
| vide (A) : `move.l (a0)+,(a1)+` x2 | 41 |
| vide (A) : `movem.l` par 6 groupes | 38 |
| vide (A) : `move.l d16(a0),d16(a1)` (code compile qui saute les groupes pleins) | 58 |
| vide (A) : Blitter, mode HOG | 32 |
| melange (A) : `(fond & masque) | arbre`, masque et arbre en memoire | 111 |
| melange (A) : idem en code compile (immediats) | 114 |
| melange (B) : arbre dessine sur le fond (lecture, masque, ecriture) | 114 |
| plein (B) : arbre ecrit en immediats | 41 |
(une VBL = 160256 cycles ; restauration du fond en B : ~32 par groupe au Blitter)

## Cout de la composition sur toute la carte (lignes 0-174, par image)
`tools-py/groupes_plaine.py` (comptage des groupes) et `tools-py/trous_plaine.py` (couts mesures,
mode hybride par ligne). Le feuillage est tramee : beaucoup de groupes melanges, c'est le cout de
la foret. **Trous figes** : un groupe melange qui n'a que quelques pixels transparents n'est
plus recompose ; ses trous gardent le fond du moment ou l'arbre est entre a l'ecran (ils avancent
avec le feuillage au lieu du ciel). Ecart visible seulement en mouvement, a juger a l'oeil.

| variante | moyenne | pire | carte > 1 VBL | foret (camera 576) |
|---|---|---|---|---|
| tout recompose, mode A seul | 1.16 | 1.98 | 100 % | 1.33 |
| A + lignes sans arbre gratuites | 0.45 | 1.98 | 27 % | 1.33 |
| hybride A/B par ligne | 0.37 | 1.83 | 22 % | 1.20 |
| + trous <= 4 px figes | 0.23 | 1.19 | 3 % | 0.65 |
| + trous <= 6 px figes | 0.19 | 0.90 | 0 % | 0.47 |
(deux premieres lignes : couts estimes avant mesure, 44/120 cycles ; les suivantes : couts mesures)

Budget a 25 img/s : 2 VBL par image pour le decor, le mur (~0.3), le heros (~0.15), les
ennemis, 2 ticks de logique et le son (Paula imitee par le 68000 : a mesurer). Tenable avec les
trous figes ; sans eux, la foret depasse.

## Decisions (2026-10-11)
- 320 px de large (le defilement materiel montre toute la largeur ; 288 coute plus qu'il ne
  rapporte : bords noirs a repeindre, arbres du bord plus gratuits).
- Deux modes comme sur Falcon : **Quality** (25 img/s, comme l'original) d'abord,
  **Performance** (50 img/s) ensuite.

## Prototype de rendu (PLAINE.PRG, 2026-10-11)
`src/plaine.cpp` (organisation, C++) + `src/compo.s` (composition, RMAC) ; donnees
`tools-py/make_plaine.py` -> `PLAINE.BIN` (1,2 Mo : fond en 16 versions decalees, tuiles, carte,
vitesses des bandes, palettes par ligne).
- **Ruban** : lignes de 21 groupes (168 octets) qui se suivent en memoire ; le groupe du monde w de
  la ligne y est a `ruban + 168 y + 8 w`, quelle que soit la camera. Defiler de 16 px = avancer
  l'adresse de 8 octets ; toute la carte (24576 px) tient dans 46 Ko par tampon, sans jamais
  reboucler. Deux rubans (double tampon) ; un groupe plein deja dessine dans ce ruban (colonne
  presente dans sa fenetre precedente) ne coute rien ; les colonnes qui entrent :
  `_composer_bord`.
- **Affichage** : Nickel (AGT) : changement d'ecran a la ligne 28 (une ligne avant la zone
  standard : a 29 l'evenement arrive trop tard ; la ligne -1 du ruban est effacee), arret a 228
  (229 declenche l'ouverture de la bordure basse d'AGT). Palette par zone (ciel, montagnes,
  herbe haute, herbe basse ; les couleurs qui ne coexistent pas partagent une place) : **10
  changements de couleurs par image**, espaces d'au moins 4 lignes (Nickel ne sait pas changer
  a chaque ligne : il se cale quelques lignes avant chaque evenement).
- Piege AGT : `g_vbl` **decroit** a chaque VBL.
- **Verifie au pixel pres** contre le rendu de reference Python (`make_plaine.py --ref CAMERA`,
  `compare_ref.py`) : images figees en plaine (3136) et en foret (576), marches de 37 et 45 images
  a droite (3210, 666) et de 41 a gauche (3054) : 0 pixel different.

### Mesures (BENCH : 50 images de 2 ticks, sans attente ; Hatari STE au cycle pres)
| | plaine 3136 | foret 576 | pire 14720 |
|---|---|---|---|
| composition en C (reference) | 11.4 VBL | 13.8 VBL | |
| composition en assembleur (mode A, tout recompose) | **2.48 VBL** | **3.74 VBL** | **3.98 VBL** |
| dont lignes 0-174 | 1.98 | 3.20 | |
| dont herbe (lignes 175-199) | 0.14 | 0.14 | |
| reste : decalages des bandes en C (divisions 32 bits), colonnes du bord, Nickel | ~0.36 | ~0.40 | |
- Interruptions (VBL d'AGT, Nickel, clavier) : 0 a 3 % seulement. Piege de mesure : une boucle
  `dbra` coute 12 cycles et non 10 sur le bus du ST (acces cales sur 4 cycles) : un etalon "par
  le calcul" surestime les interruptions.
- Lignes 0-174 : 86 cycles par groupe en plaine (copie 38-41 + aiguillage par tuile ~45),
  140 en foret (feuillage : groupes melanges).

### Optimisations (2026-10-11), chaque etape identique au pixel pres (seuil 0)
| etape | plaine 3136 | foret 576 | pire 14720 |
|---|---|---|---|
| assembleur, aiguillage a chaque tuile | 2.48 | 3.74 | 3.98 |
| decalages des bandes en `divu.w` + plans de rangee (groupes vides consecutifs copies sans aiguillage) | 1.90 | 3.54 | 3.76 |
| + **tuiles compilees** (code 68000 genere par make_plaine.py, 2863 morceaux uniques, 130 Ko) | 1.72 | 2.54 | 2.90 |
| + plans refaits seulement quand la fenetre avance d'un groupe | 1.64 | 2.40 | 2.78 |
| idem, trous figes <= 4 px (PLAINE4.BIN) | 1.70* | 1.92* | 2.36* |
| idem, trous figes <= 6 px (PLAINE6.BIN) | **1.58** | **1.60** | **1.86** |
(* avant la mise en cache des plans.) En VBL par image (2 ticks).
- **Tuiles compilees** : chaque ligne de tuile est un morceau de code (copie, masque + arbre en
  immediats, `lea` pour les groupes pleins/figes) qui finit par le saut au morceau suivant du plan
  (`move.l (a2)+,a5 ; move.l 0(a5,d6.w),a5 ; jmp (a5)`) : ni `jsr`/`rts`, ni table de cas. Une
  paire pleine passe de ~136 a ~46 cycles.
- **Trous figes** (type 3 des donnees) : composes une seule fois, a l'entree de la colonne dans la
  fenetre du ruban (`_composer_bord`) ; verifie : apres 45 images de marche en foret (seuil 6),
  les seuls pixels differents de la reference (1940) sont des trous figes (3188).
- **Juge a l'oeil (proprietaire, seuil 6, tous trous)** : scintillement du feuillage acceptable,
  mais beaucoup d'artefacts autour des troncs : les bords de tronc sont des trous **contigus**
  (bande de ciel le long de l'ecorce) qui, figes, avancent avec le tronc (surtout devant les
  montagnes). Critere retenu : un groupe n'est fige que si tous ses trous sont **isoles
  horizontalement** (voisins gauche et droite opaques ; bord de tuile : non isole). Apres 45
  images en foret : 281 pixels differents (points epars du feuillage) au lieu de 1940 (bandes
  le long des troncs). Seuils 4 et 6 alors equivalents.

  | trous figes | plaine | foret | pire |
  |---|---|---|---|
  | aucun | 1.64 | 2.40 | 2.78 |
  | <= 6 px, tous (artefacts aux troncs) | 1.58 | 1.60 | 1.86 |
  | <= 6 px, isoles haut/bas/gauche/droite | 1.64 | 2.24 | 2.72 |
  | **<= 6 px, isoles gauche/droite (retenu)** | 1.64 | **2.10** | **2.60** |
- Frais mesures : hors composition 0.00 VBL ; preparation des plans en C 0.10-0.18 (avant cache) ;
  colonnes du bord 0.06-0.14.

### Suite : afficher directement les bandes du fond (mode B)
La plaine degagee reste a ~1.6 VBL : c'est la recopie du ciel (40 cycles par groupe). Les lignes
sans arbre pourraient montrer directement le fond (une copie de la version 0, 320 octets par
ligne : `LINEWID` tient sur 8 bits) avec le defilement de leur bande : gratuit. Il faut changer
d'ecran et de decalage fin a chaque limite de bande ET de rangee, en plus des 10 changements de
couleurs : Nickel ne le permet pas (evenements espaces d'au moins 4 lignes : 22/25, 97/100,
125/127, 148/150 sont trop proches). Prochaine etape : **notre propre liste d'affichage par
Timer B** (une interruption aux seules lignes qui changent quelque chose : adresse, `HSCROLL`,
`LINEWID`, couleurs), qui servira aussi au heros et au mur.

### Plan d'optimisation initial (budget Quality : ~1.2 VBL pour le decor, le reste pour le heros, les
ennemis, le mur, le son et 2 ticks de logique)
1. Decalages des bandes en assembleur (`divu.w` : les valeurs tiennent sur 16 bits) : ~-0.3.
2. Tuiles vides consecutives d'une rangee (la meme pour ses 25 lignes) : copie par `movem` sans
   aiguillage (38 cycles par groupe au lieu de ~60-86).
3. Trous figes (seuil 4 ou 6 : `-D`, a juger a l'oeil) : la foret passe de melanges a pleins.
4. Mode B par rangee de 25 lignes (Nickel : changements d'ecran espaces de >= 4 lignes, 16 au
   plus) : une rangee sans ou avec peu d'arbres montre les tampons des bandes du fond (defilement
   materiel) et les arbres y sont dessines puis effaces.
Ensuite : mur (lignes 179-199), heros, couleurs du heros (zone 97-174 deja a 15 couleurs).

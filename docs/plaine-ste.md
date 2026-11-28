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

### Liste d'affichage par Timer B et mode B (2026-10-11)
- `src/liste.s` + `preparer_liste` (plaine.cpp) remplacent Nickel. AGT en mode `STLow200` (sans
  Nickel) regle la ligne 0 au VBL et appelle `VBServiceVec` ($a0) : `_liste_vbl` arme le Timer B
  (comptage d'evenements, fins de ligne) sur la premiere entree. **Chaque entree est un morceau
  de code genere** (ecritures immediates : adresse video, HSCROLL, LINEWID, puis couleurs ;
  rearmement ; vecteur $120 sur l'entree suivante ; rte) : la bordure entre deux lignes ne
  laisse que ~192 cycles, une routine generique (lecture de table, boucle) ecrivait trop tard.
- Mesures du Timer B sous Hatari (test synthetique `LISTE_TEST`) : **AER bit 3 = 0** ; arme sur
  n depuis le VBL, l'interruption suit la ligne n - 1 ; rearmee sur n dans une interruption,
  elle tombe n lignes plus loin. Exact a la ligne, ecarts de 2 lignes compris (avec bit 3 = 1 :
  au debut de la partie affichee, couleurs en retard de quelques pixels).
- **Synchronisation (2026-10-11, apres essai du proprietaire : "image instable, beaucoup de
  sauts")** : en jeu, la composition tourne pendant l'affichage (instructions longues : `divu`
  140 cycles, `movem`) et l'interruption commencait parfois apres la bordure ; comme le Timer B
  etait arrete puis relance dans chaque interruption, le retard decalait toute la suite. Les
  captures, prises sur des images figees, ne le montraient pas. Corrections :
  - chaque entree est declenchee **une ligne plus tot** et attend que le compteur d'adresse video
    (`movep.w` sur $ff8207/$ff8209) atteigne le debut naturel de la ligne de l'entree (~1 ligne
    d'attente, ~3 % du processeur) ;
  - le **Timer B n'est jamais arrete** : le MFP recharge le compteur depuis son registre de
    donnees a chaque interruption ; l'entree k y ecrit l'ecart entre les entrees k+1 et k+2
    (arreter/ecrire/relancer ne rechargeait pas toujours le compteur sous Hatari : entree en
    avance de plusieurs lignes, vue avec `LISTE_DUMP`) ;
  - regles : rien a la ligne 1, entrees espacees de 2 lignes au moins (`espacer_entrees` : une
    ligne libre qui creerait un conflit repasse en mode A).
  Verifie : test synthetique exact, F1-F5 identiques, et 6 captures **pendant la marche**
  (`tools-py/verif_marche.py` : retrouve la camera puis compare) identiques au pixel pres.
- **Dechirement** (vu par le proprietaire) : apres une image en retard, la suivante dessinait dans
  le tampon encore affiche jusqu'a la VBL suivante. La boucle attend maintenant que ce tampon ne
  soit plus arme (`liste_armee`) : une image en retard devient un simple a-coup. Remede de fond :
  plus de vitesse, ou un troisieme tampon. (Hatari a 50 Hz dans une fenetre d'un ecran a 60 Hz
  ajoute ses propres a-coups.)
- **Triple tampon** (2026-10-11) : affiche (arme), en attente, en cours de dessin. `liste_vbl`
  montre l'image en attente 2 VBL au moins apres la precedente (`liste_rythme`, Quality), et
  ecrit lui-meme la palette et les registres video de la ligne 0 (en-tete de la liste : la file
  d'ecrans d'AGT ne connait que deux tampons). Une image en retard n'empeche plus de commencer la
  suivante. Duree reelle a l'ecran (`liste_hist`, PLAINEQ6, toute la plaine) : **87 % a 2 VBL**,
  11 % a 3, 2 % a 4 (double tampon : ~63 / 31 / 6 %). Sans trous figes (PLAINEQ0) : 86 / 10 / 4 %.
  Memoire : un ruban de plus (46 Ko).
- Piege : ne pas reecrire le code d'une liste encore armee (mesures sans attente : plantage,
  instruction illegale en $30) : `liste_armee`, ecrite par le VBL.
- **Mode B** : une ligne sans pixel d'arbre dans la fenetre montre `fond0` (version 0 du fond,
  320 octets par ligne : LINEWID 76/80 mots) avec le decalage de sa bande ; elle n'est pas
  composee. L'herbe (175-199) : toujours en mode B (en attendant le mur).
- Changements de palette precalcules (une comparaison des 16 couleurs par ligne a chaque image
  coutait ~0.6 VBL).
- Identique au pixel pres (F1-F5).

| VBL par image (2 ticks) | plaine 3136 | foret 576 | pire 14720 |
|---|---|---|---|
| Nickel, tout compose, trous isoles | 1.64 | 2.10 | 2.60 |
| liste Timer B + mode B, trous isoles | **1.34** | 2.18 | 2.66 |

**Toute la plaine** (`PLAINET0`/`PLAINET6` : camera 640 -> 24000, 5840 images de 2 ticks) :

| | moyenne | 1 VBL | 2 VBL | 3 VBL | 4 VBL |
|---|---|---|---|---|---|
| trous composes (PLAINE.BIN) | 1.41 | 72 % | 15 % | 13 % | 0.7 % |
| trous isoles figes (PLAINE6.BIN) | 1.36 | 73 % | 18 % | 9 % | 0.1 % |
(decor seul ; resolution 1 VBL : une image courte compte 1.)

**Boucle Quality reelle** (`PLAINEQ0`/`PLAINEQ6` : 25 img/s, marche automatique sur toute la
plaine ; duree de chaque image en VBL, 2 = a l'heure) :

| | moyenne | 1 | 2 | 3 | 4 VBL |
|---|---|---|---|---|---|
| PLAINE.BIN | 2.17 | 1070 | 2471 | 1640 | 187 |
| PLAINE6.BIN | 2.13 | 1086 | 2622 | 1650 | 100 |
| idem, sans dechirement (attente du tampon libere) : PLAINE.BIN | 2.26 | 975 | 2275 | 1465 | 433 |
| idem : PLAINE6.BIN | 2.23 | 975 | 2339 | 1617 | 291 |
(une image en retard est suivie d'une image "a 1 VBL" qui rattrape ; ~32 % des images en retard,
decor seul. Les mesures BENCH sans attente sont desormais arrondies a la VBL : une liste armee ne
se reecrit pas.)

### Foret : trous remplis (2026-10-11, idee du proprietaire)
Les groupes melanges (feuillage, bords de tronc) font le cout de la foret (576 : 1090 par image,
~0.76 VBL ; 14720 : 2129, ~1.5 VBL). **Remplir les trous** d'un groupe d'au plus N pixels
transparents avec la couleur du fond la plus frequente de sa ligne d'ecran : le groupe devient
plein, donc gratuit. La couleur depend de la ligne : une tuile de rendu par couple (tuile,
rangee) utilise (326 ; carte de rendu `CARTER` en mots). Exact par rapport au rendu de reference
rempli de meme (`make_plaine.py --ref CAMERA png N Y`). La couleur n'est juste qu'environ 55-60 %
du temps : liseres de couleur fixe.
- Feuillage et troncs distingues par la couleur : un trou est "du feuillage" si les pixels
  d'arbre les plus proches a gauche et a droite sont verts (couleurs 1-4 du premier plan ; troncs
  et branches : 5-7, bruns et gris).
- Juge par le proprietaire : feuillage rempli sans artefact visible ; bords de tronc remplis ou
  figes visibles, surtout devant les montagnes (fond contraste). **Retenu : PLAINM8.BIN**
  (defaut) : trous remplis (groupes d'au plus 8 trous) dans le ciel (lignes 0-96) ; devant les
  montagnes, feuillage seul ; trous isoles figes (seuil 6) ; bords de tronc composes.

| donnees (duree a l'ecran, PLAINEQ*/G*/H*/N8, toute la plaine) | a l'heure (2 VBL) |
|---|---|
| PLAINE6 (trous isoles figes) | 87 % |
| PLAINV8 (feuillage rempli, troncs exacts) | 89 % |
| **PLAINM8** (ciel : tout rempli ; montagnes : feuillage seul) | **90.5 %** |
| PLAINM8 + bords de tronc d'au plus 3 trous remplis (essai, `BORD_FIN=3`) | 92 % |

**2026-11-26, PLAINM8.BIN revu** (demande du proprietaire : la forêt du depart, 71 % d'images a l'heure en combat, gachait
la version 4 plans). Tous les trous remplis (`PLAINF8`) : 90 % en foret, 92 % sur la plaine, mais des blocs couleur sable
autour des troncs devant les montagnes (lignes 141-168 : trois tons, sable a98 ~40 %, ombre 766 ~27 %, 876 ~20 % ; la
couleur dominante ne s'y fond pas ; le fond defilant moins vite que les arbres, changer la forme des montagnes ne
suffirait pas). Essais (`make_plaine.py 6 8 Y`, captures `PLAINEWM` / `PLAINEWF`) : Y = 127 (ciel dominant a 75-95 % au-dessus)
80,9 % / 89,4 % sans blocs ; Y = 141 84,3 % / 90,2 % avec quelques taches (lignes 127-140, moitie ciel moitie sable) ;
trame des deux couleurs dominantes de la ligne dans leurs proportions (`TRAME_TROUS`, `trous_trame`, tramage ordonne fixe
a la tuile) : taches fondues. **Retenu : Y = 141 et trame** (`make_plaine.FEUILLES`) ; meme performance que 141 (seule la
couleur des trous change). INSTALL.PRG : `op_ttp` recoit les places 1, 2 et le seuil de chaque ligne (`rc_dom`,
`rc_dom2`, `rc_domk`), la trame dans `rc_groupe_fin` ; 42 / 42 identiques ; convertisseur PC/Mac : identique.
| PLAINF6 / PLAINF8 (tout rempli) | 93 % / 96 % |
Le cout restant est dans les bords de tronc devant les montagnes. Decor seul : le heros, le mur,
les ennemis et le son restent a loger.

### Mur et heros (2026-10-11)
- **Mur** (lignes 179-199, playfield 1 de l'original, motif de 320 px, 7 couleurs dans les places
  9-15 des lignes >= 175, 7 px par pas : `(base * 7 + 45) mod 320`) : meme technique que les
  arbres, un **ruban du mur** par tampon qui defile en materiel avec lui ; ses 10 tuiles (colonnes
  de 32 px du motif) sont compilees comme les arbres, l'herbe est composee dans ses trous ; mode
  de ligne M dans la liste d'affichage. Exact (pas de trou rempli ni fige).
- **Heros** (32 x 52, x 140, y 122 : comme beast-falcon) : 16 versions decalees de chaque image
  (debout, course 1-6, et retournees), masque + 4 plans ; dessine en dernier dans le ruban (lignes
  en mode A) ou dans une **copie du fond propre au tampon** (`fond0b`, lignes en mode B : le fond
  original est partage) ; efface a la prochaine image de ce tampon (lignes B : recopie depuis
  fond0 ; lignes A : depuis une copie des 24 octets faite avant le dessin, voir la voie 1
  ci-dessous ; avant : recomposees, la passe du bord reecrivant les groupes pleins et figes de ses
  colonnes, rangees 4-6). Logique comme beast-falcon (images de course toutes les 5
  ticks), **sans le demi-tour anime** pour l'instant.
- **Couleurs du heros** (2026-10-11) : en marche il utilise 9 couleurs (767 717 px, 545 699, 656
  697, 434 496, 323 403, 777 307, 348 157, ddd 63, a00 50) ; ses lignes avaient deja 15 couleurs.
  Palette partagee (`make_plaine.py` : `ZONES_MAX`, `FUSIONS_FOND`, `HEROS_PLACES`, `TRONCS`) :
  montagnes 987 -> a98 et 6 places au plus (2 places libres : yeux a00, pagne 348), 765 -> 766 et
  654 -> 655 (partagees avec 767, 656, 545, 777) ; herbe haute (170-174) : 777, 348, a00, ddd.
  Troncs : couleurs d'origine (essais 544/433/322, 554/443/332, 543/432/321 compares par le
  proprietaire : l'original prefere ; le heros reste gris-mauve, ses ombres 434/323 prennent les
  bruns 442/331). Reste : 777 -> 876 et ddd -> ba9 dans les montagnes (reflets un peu beiges).
  Contrepartie : pitons un cran plus froids, deux beiges fusionnes.
- Verifie : images figees et marches (F1-F5, avec l'image d'animation attendue du heros) et
  captures pendant la marche (`verif_marche.py` essaie les 14 images du heros) : identiques.
- Couts : heros ~0.23 VBL par image (dessin 0.13, effacement 0.05, preparation 0.03 ; mesure
  `BENCH_PARTIE=7` : 20 dessins de plus par image). Images a l'heure (PLAINEN8, toute la plaine) :

| | a l'heure | 3 VBL | 4 VBL | 5 VBL |
|---|---|---|---|---|
| decor seul | 90.5 % | | | |
| + mur | 85 % | | | |
| + heros | 74.5 % | 16 % | 9 % | 1 % |
| + trous du mur remplis (groupes d'au plus 8 trous, couleur d'herbe de la ligne ; fichiers remplis) | **77.3 %** | 13 % | 9 % | 1 % |

### Son dans la plaine (2026-10-12)
Musique du depart (morceau 2) a 6258 Hz, `son_vbl` appele par `liste_vbl` (`vbl_suite`) apres
l'armement du Timer B. `-DSON=0` : muet. Rendu inchange (F1-F5, marches : identiques).
- Part du processeur prise par les interruptions, image figee (`-DETALON_PLAINE`, `PLAINEE0/E1`) :
  **6 % sans son** (VBL d'AGT, liste d'affichage : ~1 ligne d'attente par entree), **23 % avec**.
- Boucle Quality reelle sur toute la plaine (PLAINEN8 avec son, PLAINEN9 sans) :

| | a l'heure | 3 VBL | 4 | 5 | 6+ | moyenne |
|---|---|---|---|---|---|---|
| sans son | 77 % | 13 % | 8 % | 1 % | 0 | 2.34 VBL |
| **avec son** | **20 %** | 50 % | 17 % | 11 % | 3 % | **3.26 VBL** (~15 img/s) |
Pas d'interaction cachee : le travail d'une image (~2.2 VBL de processeur sans son) depassait deja
un peu les 2 VBL ; avec 17 % du processeur en moins, il en faut ~2.7, arrondies a 3 ou plus.

### Voie 1 : alleger le rendu, resultat identique (2026-10-12)
Profil par poste (`-DPROFIL=1`, `PLAINEP.PRG` : tour de la plaine dans la vraie boucle Quality avec
son ; Timer A du MFP en compteur libre, prediviseur 200 = 651 cycles par tic, une interruption par
tour de 256 tics ; VBL par image, interruptions comprises). Biais : une image commence juste apres
une VBL (tampon libere), le mixage de la VBL suivante (~0.16 VBL d'un coup) tombe donc surtout sur
le mur et le heros.

| poste | avant | apres | changement |
|---|---|---|---|
| liste d'affichage (C) | 0.73 | 0.12 | code genere une fois par tampon tant que `mode_l` ne change pas (`structure_ver`) ; sinon seules les valeurs variables sont reecrites (`retouches` : cible de l'attente, registres video) ; decalages des lignes en tables (`off_ruban`, `off_fond0`) |
| plans (C) | 0.30 | 0.13 | pointeurs avances dans la carte ; masque des lignes d'arbre decale d'un bit par ligne (au lieu de `1UL << ly`) ; `espacer_entrees` ne regarde que les lignes ou le mode change |
| bord | 0.64 | 0.18 | sous le heros (lignes A) : 24 octets par ligne sauves avant son dessin et remis au debut de l'image suivante du tampon (`sauver_heros`/`restaurer_heros`) au lieu de recomposer ses 3 colonnes |
| arbres | 0.61 | 0.50 | (effet des interruptions mieux reparties) |
| mur | 0.53 | 0.46 | compo 0.22, reste 0.24 (prep. C, ~3 colonnes neuves par image) |
| heros | 0.29 | 0.34 | (+ copie ; biais du mixage) |
| **total** | **3.28** | **2.33** | |

16 entrees de liste par image en moyenne ; plans refaits une image sur trois environ.
Boucle Quality reelle, toute la plaine avec son (PLAINEN8) :

| | a l'heure | 3 VBL | 4 | 5 | 6+ | moyenne |
|---|---|---|---|---|---|---|
| avant | 20 % | 50 % | 17 % | 11 % | 3 % | 3.26 VBL |
| **apres** | **79 %** | 10 % | 9 % | 2 % | 0 | **2.33 VBL** |

Suite (meme jour) :
- **Mur** : entierement recompose a chaque image (l'herbe derriere defile a une autre vitesse) ; ses
  groupes pleins sont maintenant ecrits par le code compile de ses tuiles (`move.l #p,(a1)+`,
  `make_plaine.py`, `morceau(..., pleins)`) au lieu d'une passe du bord (~3 colonnes neuves par
  image, ~6300 cycles chacune) : compo 0.20 -> 0.24, bord 0.11 -> 0 (sans son).
- `decalage16` : `mulu.w` (`mulu16`) au lieu de la routine 32 bits de gcc, decalages des bandes
  calcules une fois par image (gain negligeable).
- `PLAINEP0` : profil sans son (sans le biais du mixage). Travail moyen par image sans son : ~1.45
  VBL (arbres 0.48, mur 0.28, heros 0.25, bord 0.11, plans 0.10, liste 0.09, bandes 0.06, effacement
  0.05) ; le mixage ajoute ~0.37 VBL par image.
- Boucle Quality avec son (PLAINEN8) : **80 %** a l'heure, 12 % a 3 VBL, 8 % a 4, moyenne 2.30.

Ou sont les images en retard : dans les forets. Modele de cycles des arbres (`make_plaine` +
carte, camera par pas de 8) : 0 en plaine degagee, ~1.45 VBL dans la foret dense (cameras 13760-
14720 : 175 lignes composees, 11 entrees par ligne : enchainement 74 000 cycles, groupes melanges
108 000 (bords de troncs, ~9 par ligne aux lignes 97-174), recopie du ciel 24 000). Le fond n'a
qu'exceptionnellement une seule couleur par ligne (lignes 21 et 62) : pas de raccourci par la.
Piste chiffree : plans par ligne (au lieu de par rangee) avec fusion des tuiles qui ne font que
copier ou sauter sur cette ligne : 1960 -> 1470 entrees de 20 cycles au lieu de 38 (~45 000
cycles, ~0.28 VBL en foret), mais reconstruction couteuse a chaque avance de la fenetre (~87 000
cycles sur une image) sauf mise a jour incrementale aux deux bouts.

Verifie : F1-F5 et captures de marche (`verif_marche.py`) identiques. Pistes restantes : la
composition des arbres (enchainement des tuiles : `move.l (a2)+,a5 ; move.l 0(a5,d6.w),a5 ; jmp
(a5)` = 38 cycles par tuile et par ligne, recopie du ciel 40 cycles par groupe vide), heros en
sprite compile (sauter les mots transparents), multiplication 32 bits de `decalage16`.

### Plans par ligne et mur cache en foret (2026-10-12)
- **Plans du monde par ligne** (`preparer_lignes`, `composer_lignes`, `retoucher_lignes` en
  assembleur) : pour chaque ligne 0-174, la liste des morceaux de toute la largeur du monde (19 075
  entrees en tout, ~150 Ko), les tuiles qui sur cette ligne ne font que recopier (E) ou sauter (S)
  fusionnees ; enchainement `move.l (a2)+,a5 ; jmp (a5)` (20 cycles au lieu de 38). Le plan d'une
  fenetre est une tranche : entrees de gauche et de droite rognees et fin de ligne apres (3 mots
  retouches, remis a la fenetre suivante). Les morceaux du mur gardent l'ancien enchainement.
  Arbres 0.48 -> 0.36 VBL (sans son). Cout : les retouches, ~530 cycles par ligne (memes entrees :
  seules les valeurs rognees changent) a ~730 (entrees changees), toutes les lignes A a chaque
  avance de la fenetre (foret : ~0.6-0.8 VBL sur cette image). En C : ~1700 cycles par ligne.
- Essai abandonne : deux copies, la suivante preparee par tranches dans l'attente de `montrer`
  (prevision juste 1460 fois sur 1461) : pas de temps libre en foret (images en retard) et chaque
  copie avance de 2 groupes (chemin lent) : moins bon.
- Aucune ligne n'a le meme plan qu'une autre (pas de partage possible).
- **Mur cache en foret** (essai, `-DMUR_FORET=0`, touche **M** en jeu : bascule) : foret = au
  moins 120 lignes 0-174 avec un arbre dans la fenetre ; lignes 179-199 en mode B (herbe directe).

Boucle Quality avec son, toute la plaine (PLAINEN8 ; PLAINENM : mur cache en foret) :

| | a l'heure | 3 VBL | 4 | 5 | 6+ | moyenne |
|---|---|---|---|---|---|---|
| avant (f02c401) | 80 % | 12 % | 8 % | 1 % | 0 | 2.30 |
| plans par ligne | 82 % | 10 % | 5 % | 2.6 % | 0.2 % | 2.29 |
| + mur cache en foret | **84 %** | 9 % | 6 % | 1.1 % | 0 | **2.23** |

Les plans par ligne gagnent en moyenne mais l'image ou la fenetre avance coute plus (pics a 5 VBL).

### Ancienne note : afficher directement les bandes du fond (mode B)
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

### Foret avec les ennemis (2026-10-13)
Profil de la foret dense seule (`PLAINEPF` avec son, `PLAINEPG` sans ; cameras 13400-15200, ennemis,
heros invincible ; postes separes pour les images ou la fenetre avance d'un groupe : `prof_av`).
Sans son : 3.1 VBL par image en moyenne, arbres 1.17 ; sur les images ou la fenetre avance (39 % a
cette lenteur) : retouches +0.86 (127 000 cycles, ~700 par ligne), plans (C) +0.38.
- **Plans** : `preparer_plans` compare d'abord les masques des lignes d'arbre de chaque rangee a ceux de
  la fenetre precedente ; s'ils n'ont pas change (foret dense : presque toujours), modes, espacement
  des entrees et liste restent les memes. Comparaison des modes en mots longs (`memcmp`/`memcpy` de la
  bibliotheque d'AGT : octet par octet). Plans sur ces images : 0.38 -> 0.14 VBL.
- **Retouches** : adresses des suites par une table (`suites`, sans sous-programme) : -3 % seulement ;
  le cout est reparti sur beaucoup de branchements.
- **Essai abandonne : cohortes** (lignes composees sur 22 groupes a partir de W = w0 ou w0 - 1 selon la
  parite de la rangee de tuiles, fond a 41 groupes : seule la moitie des lignes est retouchee a chaque
  avance). Exact (F1-F5, marches), retouches sur ces images 0.86 -> 0.65 (les lignes retouchees
  avancent de 2 groupes : entrees changees plus souvent), mais le groupe compose en plus coute a chaque
  image (+0.08 VBL d'arbres) : toute la plaine 70.8 % -> 69.7 % a l'heure, images de 4 VBL 839 -> 1117.
- **Mur cache en foret par defaut** (`MUR_FORET=0`, choix du proprietaire ; touche M retiree en 0.3.3 ; visible dans les
  variantes comparees au rendu de reference).

| boucle Quality, son, ennemis | a l'heure | 3 VBL | 4 | 5+ | moyenne |
|---|---|---|---|---|---|
| toute la plaine (PLAINEKP), avant | 70.1 % | 19.8 % | 6.9 % | 3.1 % | 2.43 |
| + plans (masques par rangee) | 70.8 % | 19.9 % | 6.8 % | 2.6 % | 2.41 |
| + mur cache en foret | **71.2 %** | 23.0 % | **4.4 %** | 1.4 % | **2.36** |
| foret dense (PLAINEPF), avant | 3 % | 33 % | 25 % | 39 % | 4.13 |
| + plans, mur cache | 9 % | 46 % | 26 % | 19 % | **3.58** |

### Bandeau noir fixe en haut (2026-10-13, idee du proprietaire, comme le mode Performance de beast-falcon)
`-DBANDEAU=22` (defaut du jeu ; 0 dans les variantes comparees au rendu de reference) : les lignes 0-21
sont un mode de ligne de plus (H) qui montre un petit tampon fixe par image (`bandeau`, 22 x 160
octets, rempli du bleu du ciel) : ni ciel ni arbres a composer, objets coupes a la ligne 22. Le compteur d'energie y est dessine
seulement quand il change (`dessiner_bandeau`, signature par tampon), en image fixe (image 4 du cadran,
`COMPTEUR_IMAGE` : la trace magenta vive au milieu, choix du proprietaire ; `COMPTEUR_ANIME=1` : cadran
anime) ; sa propre palette (places 1-8 : fond du cadran 005, contour 660, fond du bandeau 678 (ciel),
aiguille 66b, trace b0b/606, points c00 ; chiffres : degrade de 8 bruns (places 8-15, une toutes les 2
lignes : 321 a a98), suggestion du proprietaire (le bandeau ne montre pas d'arbres : leurs places 9-15 y
sont libres). La ligne 0 recoit la palette du bandeau ; les couleurs des arbres (9-15, qui changent :
position, eclair, explosion) sont ecrites par l'entree de la liste a la ligne 22, ses immediats reecrits a
chaque image (`arbres_imm`). Plus de changement de couleur a la ligne 8 (une entree de moins).
Nuages en 2 couleurs (autre idee de Performance) : aucun gain sur STE (4 plans toujours, ciel sans arbre
affiche directement).

| boucle Quality, son, ennemis | a l'heure | 3 VBL | 4+ | moyenne |
|---|---|---|---|---|
| toute la plaine (PLAINEKP), mur cache en foret | 71.2 % | 23.0 % | 5.8 % | 2.36 |
| + bandeau | **82.3 %** | 15.1 % | **2.6 %** | **2.20** |
| foret dense (PLAINEPF), mur cache | 9 % | 46 % | 45 % | 3.58 |
| + bandeau | 31 % | 43 % | 25 % | **2.99** |

Mur absent en foret, transition (2026-10-13, demandes du proprietaire : pas de mur au depart, puis il
apparaissait d'un coup ; "faire defiler le mur jusqu'a ce qu'il disparaisse") : le grand arbre du depart
couvre presque toutes les lignes (151 sur 153), d'ou l'ancien critere (lignes avec un arbre) trompait.
Densite = groupes de 16 px avec un arbre, ligne par ligne, dans la fenetre (`arbre_groupe`) : depart 710,
150 px a gauche 1945, foret dense 2600-2900, foret de la camera 576 ~3000. Au chargement
(`preparer_trous_mur`) : forets = bases ou la densite depasse 1500 (clairieres de moins de 46 pas
fusionnees) ; pour chacune, un **trou dans le mur**, dans ses coordonnees (il defile 3.5 fois plus vite que
les arbres) : [mu(Bs) + 320, mu(Be) + 320[ (mu : pixel du mur au bord gauche de l'ecran). En entrant dans la
foret, la fin du mur est au bord droit puis defile jusqu'a disparaitre (~46 pas) ; en sortant, son debut
entre par la droite ; l'inverse en marchant a gauche. Groupes du trou : herbe recopiee (`tab_herbe`, au
groupe de 16 px pres) ; ecran entierement dans un trou : lignes du mur en herbe directe (mode B, gratuit).
Bords des trous cales sur des colonnes vides du motif du mur (colonnes de 16 px 2, 3 et 19 du motif de
320 px ; la coupe tombait au milieu de la barriere) : fin du mur avant une colonne vide, reprise juste
apres. Variante `PLAINEKL` : gauche depuis le depart.
Bandeau couleur du ciel (678, demande du proprietaire ; les deux bleus de l'aiguille en un) ; chiffres en
bruns (les bleus de l'original se confondaient avec le ciel).

### Correction des mesures (2026-10-13) : la "foret dense" n'en etait pas une
Les cameras 13760-14720 (`PLAINEPF`, et la fin des tours de `PLAINEKP`/`PLAINEN8`) sont dans la **zone 4**
(au-dela de la base `$13de`, camera ~10170) : l'original y recharge les tuiles 101-200 (fin de la plaine,
abords du chateau, beast-falcon `ZONE4_TUILES`) ; le prototype STE garde celles de la zone 0, d'ou une
grille de tuiles repetees (tuile 107, troncs) sans logique de decor. L'original s'arrete d'ailleurs au
chateau (base `$1c86`, camera ~14600) ; les tours a 24000 vont au-dela du niveau (zone peu couteuse : la
moyenne de toute la plaine en etait flattee). **Zone 4 a porter** (avec le chateau).
Vraies forets de la zone 0 (densite > 1500) : cameras 0-2976 (a gauche du depart, jusqu'a la fosse :
feuillage en toit continu) et 6032-6800 (moyenne). Mesures sur le vrai niveau (son, ennemis, bandeau) :

| | a l'heure | 3 VBL | 4+ | moyenne |
|---|---|---|---|---|
| zone 0, cameras 640-10100 (`PLAINEKZ`, droite + coups) | **67.5 %** | 27.8 % | 4.6 % | 2.38 |
| foret de gauche, 2900 -> 400 (`PLAINEPL`, marche a gauche) | 25 % | 49 % | 26 % | 3.05 |
Foret de gauche : arbres 1.31 VBL, retouches +0.87 sur les images ou la fenetre avance. Modele de cout des
lignes d'arbres : lignes de ciel ~0.01 VBL (toit continu : rien a gagner a densifier le feuillage) ; lignes
des troncs devant les montagnes ~0.76 VBL (828 groupes melanges : bords de troncs et de feuillage, 125
vides). Piste notee (a revoir plus tard, proprietaire) : moins de troncs (~-0.06 VBL par tronc a l'ecran).
`BENCH_DEBUT` : fin d'un tour en marchant a gauche.

### Zone 4 : decor (2026-10-13)
Tuiles de la zone 4 (fin de la plaine, chateau) : l'original charge ses tuiles 101-200 par-dessus celles de la zone
0 au passage de la base `$13de` (retour a `$13a6`). La carte n'utilise les tuiles 101-200 de la zone 0 que jusqu'a
la colonne 217, celles de la zone 4 qu'a partir de la 424 : le choix est fait une fois pour toutes par colonne
(`make_plaine.py`, `carte_zones`, a partir de la colonne 318), sans rien changer au moteur (tuiles de rendu et plans
du monde en plus). Palettes du premier plan de la zone 4 (4 passages de plus, `make_objets.py`). Logique
(`jeu.inl`, `zones_logique`) : zone 4 et musique 3 au passage, retour (musique 2) ; plus de pas a droite a la base
`$1c86` (le heros court contre la tour). Variantes automatiques : demi-tour et fin de parcours au chateau (camera
14604 ; avant : 24000, au-dela du niveau).
- Verifie au pixel pres : `PLAINEF7` (12544), `PLAINEF8` (14560, chateau) ; marche `PLAINETZ` (10000 -> chateau ->
  retour : `verif_marche.py`, 0 pixel different, passage dans les deux sens). Rendu de reference : arbres dans la
  palette du premier plan de la position (`make_plaine.py --ref`). `PLAINEKH` : le heros s'arrete contre la tour.
- Memoire : PLAINM8.BIN +39 Ko (jeu : ~165 Ko libres estimes) ; avec PLAINE.BIN (variantes de verification) : 7,9 Ko
  libres (`PLAINEME`).
- Mesure (`PLAINEK4`, cameras 10200 au chateau, son, droite + coups, **sans les ennemis de la zone 4**, pas portes) :
  89 % d'images a l'heure, moyenne 2.13 VBL (murs du chateau : groupes pleins, gratuits).

- Mur absent devant le chateau (idee du proprietaire) : a partir de la base `$19a0` (`MUR_CHATEAU`, camera 13120),
  comme une foret qui va jusqu'au chateau ; le mur finit de defiler juste avant le premier pilier (colonne 424).
  Piliers et ruines (`PLAINEP4`) : mur 0.32 -> 0.08 VBL (transition comprise), moyenne 2.90 -> 2.80, 47 -> 49 % a
  l'heure ; reste : arbres 0.80 (153 lignes composees pour quelques groupes de pilier), retouches, bord, liste.

### Essai abandonne : mode B avec decor (2026-10-13)
Idee : une rangee de tuiles avec peu de groupes de decor dans la fenetre (piliers, ruines, arbres isoles : leurs lignes
etaient toutes composees pour 2 a 6 groupes de decor) en mode B (fond de la bande affiche directement), son decor
dessine dans la copie du fond par le Blitter depuis TDATA, decale au dessin (routine `decor_passe` : masques de fin
calcules par le processeur, 4 plans x 3 mots par ligne), efface a la prochaine image du tampon comme les objets.
Rendu exact (F1-F8, 9 captures de marche a travers les piliers : 0 pixel different), mais pas rentable : une ligne
de tuile coute ~300 cycles a dessiner (le Blitter relit la destination sous les masques partiels) et ~100 a effacer,
autant que ce qu'elle fait gagner en mode A (les groupes pleins des piliers persistent dans le ruban, la recopie du
ciel se fait par `movem`, ~36 cycles par groupe).

| piliers et ruines (`PLAINEP4`) | arbres | decor | effacer | retouches | total | a l'heure |
|---|---|---|---|---|---|---|
| sans (reference) | 0.81 | - | 0.11 | 0.30 | **2.76** | 50 % |
| au plus 2 groupes de decor par rangee | 0.56 | 0.24 | 0.17 | 0.25 | 2.89 | 45 % |
| au plus 4 | 0.43 | 0.43 | 0.22 | 0.20 | 2.88 | 46 % |
| au plus 8 | 0.27 | 0.75 | 0.32 | 0.17 | 3.09 | 44 % |
Code retire (non commite).

### Colonnes du bord plus rapides (2026-10-13)
`composer_bord` (groupes pleins et figes des colonnes qui entrent dans la fenetre d'un ruban, sur les 175 lignes)
suivait le fond ligne par ligne (sous-programme : pointeur, fin de bande) alors qu'il ne sert qu'aux groupes figes,
et parcourait les tuiles vides ligne par ligne. Maintenant : table faite une fois (`bord_lignes` : decalage de la
ligne dans sa bande, adresse de la source de la bande dans cfg), lue seulement pour un groupe fige ; tuile vide
sautee d'un coup. (Premier essai : table des adresses refaite en C a chaque image ou une colonne entre : son cout
mangeait le gain.) Identique (F1-F8 au rendu de reference ; PLAINEF6 et `PLAINEW1`/`PLAINEW2` : images figees
avec les donnees du jeu, foret de gauche et piliers, comparees a la version d'avant).

| | bord | moyenne | a l'heure |
|---|---|---|---|
| piliers et ruines (`PLAINEP4`) | 0.31 -> 0.12 | 2.76 -> 2.64 | 50 % -> 55 % |
| foret de gauche (`PLAINEPL`) | 0.34 -> 0.23 | 3.09 -> 2.93 | 22 % -> 30 % |
| zone 0 (`PLAINEKZ`) | 0.08 -> 0.04 | 2.39 -> 2.36 | 65.5 % -> 67.8 % |

### Essai de la version 1 Mo : fond reduit a 4 versions (2026-10-16, branche `fond-reduit`)
But : juger a l'oeil le compromis qui economise le plus de memoire (le fond decale prend 1 Mo sur les ~3,4 Mo de la
plaine). `-DFOND_V=4` (plaine.cpp) : versions decalees 0, 4, 8, 12 seulement (`PLAINQ8.BIN`, `compacte.py plaine4` ;
`fond_versions_pas`, src/lzm.s) ; le decalage de chaque bande est arrondi pour que sa position par rapport aux arbres
(lignes 0-174) ou au mur (herbe) soit un multiple de 4 px, et les lignes en mode B prennent le meme (pas de dechirure
entre lignes A et B d'une bande). Pas des lignes du fond dans src/compo.s : deplacement des `lea` modifie au chargement.
Variantes : `PLAINEY1` (jeu), `PLAINEY2`/`PLAINEY3`/`PLAINEY7` (figees, a comparer a `PLAINEW1`/`PLAINEW2`), `PLAINEY4`
et `PLAINEY5` (memoire, fond reduit / reference), `PLAINEY6` (profil zone 0, comme `PLAINEKZ`).
- Image figee : une bande sur onze decalee de 2 px (nuages) dans PLAINEY2/Y3, le reste identique ; en mouvement, les
  bandes lentes avancent par a-coups (position par rapport aux arbres par pas de 4 px) : a juger.
- Memoire (Hatari, 4 Mo) : plaine 3 600 640 -> **2 832 640 octets** (-768 000 : le fond). Detail (fond reduit) :
  fichier + fond0b 1 048 Ko, objets + son 924 Ko, preparations 520 Ko, tampons 340 Ko.
- Vitesse : inchangee (zone 0 : 2.24 VBL en moyenne, comme PLAINEKZ).
- 21 groupes au lieu de 40 (encore -122 Ko) : pas fait ; le code compile lit le fond d'une traite (`(a0)+`) a partir
  du groupe j0 (0-19) : il faudrait couper chaque ligne au retour du motif (position variable par bande et par image).
- Bilan : 2,7 Mo pour un tas d'environ 550-600 Ko sur un STE 1 Mo : le fond n'etait que le premier verrou.
- Autres essais (meme branche) : `PLAINEY8` (jeu) / `PLAINEY9` (figee) : ciel exact, seule la bande des montagnes
  arrondie a 4 px (`QUANT_PAS`, `QUANT_Y0`/`QUANT_Y1`) : encore trop saccade (proprietaire). Montagnes ou nuages fixes :
  aucun gain (le fond est compose par rapport aux arbres, qui defilent : 16 versions quand meme).
- **Fond par segment** (chargement des versions des seules lignes boisees du segment) : lignes en mode A (un pixel
  d'arbre dans la fenetre, sous le bandeau) pour chaque fenetre de la zone 0 et 4 (carte de rendu + TTYPES de
  PLAINM8.BIN) : 0 ligne dans les plaines degagees (cameras 3584-5632, 7168-9728, 10752-12800), **151-153 lignes sur 153**
  des qu'un arbre est dans la fenetre (un arbre va du sol au haut du ciel). Un segment boise a donc besoin de presque
  tout le fond : 153 lignes x 5120 octets = 783 Ko (+ 107 Ko pour l'herbe derriere le mur, lignes 179-199, hors des
  forets) ; un segment degage : 107 Ko. Le decoupage ne regle pas le fond des forets.
- Conclusion : la version 1 Mo bute sur le fond des forets ; seul un fond decale a chaque image (Blitter, ~3 VBL,
  etude du 2026-10-15) s'en passe. Arret de la piste propose au proprietaire.

### Herbe et mur en 2 + 2 plans (2026-11-26 ; defaut du jeu complet le meme jour, `MUR2P` = `ECRANS`)
Retenu avec l'ecran de titre en 2 + 2 plans (docs/ecrans-ste.md, docs/decisions.md). Zone 10 : `MUR2P.BIN` porte aussi la
palette des lignes 175-199 pour PALPF (memes places, couleurs de la zone 10). Objets : coupes a la ligne 175 (`objet_e`,
`bas`), pas concernes. Le prototype de la plaine (`PLAINE*`) garde les 4 plans (rendu de reference).
Idee : une autre adaptation STE (Ranx, "Shadow Of The Beast STE+ 512ko", YouTube, 2026) reduit les couleurs de ses
couches (tramage) ; ici, seulement pour le bas de l'ecran. `-DMUR2P=1` (defaut 0 : jeu inchange), donnees
`MUR2P.BIN` (`tools-py/make_mur2p.py build/data/PLAINM8.BIN sortie.bin [apercu.png]`, 2880 octets), variantes
`PLAINE2S` (= PLAINEMS) et `PLAINE2P` (profil).
- Lignes 175-199 : herbe dans les plans 0-1 (valeurs 1-3 ; 0 jamais : couleur de la bordure), 3 couleurs par zone
  (175-178, 179-183, 184-188, 189-199 ; changements de palette aux lignes 179, 184, 189 : places 1-3 seulement) ;
  mur dans les plans 2-3 (0 = transparent), **3 couleurs pour tout le mur** (222 431 444 ; 7 dans l'original),
  tramage ordonne 4 x 4 entre deux couleurs a au plus 2 crans par composante (`TRAME_MAX` ; 3 : 222/542/555, pierres
  granuleuses ; 0 : sans tramage, 333/431/444, pierres plates). Palette : place g = herbe g, places 4 w + g = mur w.
- Au chargement (`mur2p_charger`, fin de `charger`) : herbe de toutes les versions du fond remappee (place -> valeur,
  par mintermes des 4 plans), palettes des lignes 175-199 remplacees.
- Par image (mur visible) : `mur2p_colonnes` ecrit les plans 2-3 des seules colonnes entrees dans la fenetre depuis la
  derniere image du tampon (une colonne restee dans la fenetre garde les siens : le groupe w de la ligne y ne partage sa
  place qu'avec les groupes w +- 21 k d'autres lignes, jamais dans la meme fenetre) ; `herbe_2p` (compo.s) recopie les
  plans 0-1 de l'herbe (21 `move.l d(a0),d(a1)` par ligne). Plus de tuiles compilees du mur (`preparer_plan_mur`).
- Rendu verifie par capture (mur, barriere, herbe en place). Non fait : zone 10 (PALPF), ecran de titre, couleurs des
  objets sous la ligne 175 (OBJETS.BIN garde les places de l'ancienne palette), convertisseur et INSTALL.PRG (BYOD).

| PLAINEMS / PLAINE2S (toute la plaine en combat, son, ennemis) | mur (compo + prep.) | a l'heure | moyenne |
|---|---|---|---|
| 4 plans (actuel) | 0.15 + 0.04 VBL | 82.0 % | 2.22 |
| 2 + 2 plans | **0.06 + 0.02** | **83.7 %** | 2.20 |

Finitions (2026-11-26, mur toujours cache en foret) : herbe recopiee par le Blitter (`herbe_2p_blit`, compo.s : un plan a la
fois, HOG une ligne par transfert ; `-DHERBE_CPU` : l'ancienne copie au processeur, image figee identique au pixel pres) ;
colonnes du mur sans division par colonne (groupe du motif incremente). Mur (composition) 0.06 -> 0.05 VBL ; `PLAINE2S`
83.7 -> **84.2 %** a l'heure (2.20 VBL). Piege rencontre : `RUBAN_LIGNE-20*8` vaut (168 - 20) x 8 pour RMAC (de gauche a
droite) : herbe noire et rayee sur l'image figee, parentheses.

Bilan : le mur coute deux fois moins, mais il ne pesait deja plus que 0,19 VBL (composition sautee camera immobile) :
+1,7 point d'images a l'heure pour un mur a 3 couleurs. Pas retenu pour le jeu (2026-11-26) ; a reprendre seulement
avec une refonte plus large des couleurs (gain de memoire surtout utile en 512 Ko, pas en 4 Mo). Pistes si on y
revient : recopie de l'herbe au Blitter (~0,03 VBL au lieu de 0,06), meme principe pour l'ecran de titre (logo en
2 plans fixe sur des nuages en 2 plans qui defilent : ciel anime sans redessiner le logo).

### Le premier plan (arbres) en 2 + 2 plans : `BEAST2P.PRG`, la version performance (2026-11-26)
Demande du proprietaire apres la maquette (`tools-py/apercu_arbres2p.py`) et un prototype. `BEAST2P.PRG` (`src/var/BEAST2P.cpp` :
le jeu complet avec `-DPP2P=1`, avec `MUR2P`) ; `BEASTSTE.PRG` reste la version de qualite (4 plans). Donnees `PP2P.BIN`
(`tools-py/make_pp2p.py`, 116 Ko), objets `OBJ2P.BIN` / `OBJF2P.BIN` (`PP2P=1 tools-py/make_objets.py [--finale]`, memes
images et memes rangs qu'`OBJETS.BIN` / `OBJFIN.BIN` : `objets2p.h`, `finale2p.h` le verifient).
- Lignes 22-174 : fond dans les plans 0-1, 3 places par zone de palette (ciel 22-96 : le bleu 678 et deux gris, 999 et
  778 ; montagnes : la place du degrade (raster de la place 1, garde), a98, 766 ; herbe haute) ; les couleurs des autres
  places **tramees** entre deux des trois (demande du proprietaire, 2026-11-26 ; avant : la plus proche, sans trame) :
  la version 0 du fond de ces lignes est dans `PP2P.BIN` (plans 0-1), recopiee au chargement avant les versions
  decalees (refaites depuis elle). Zone 10 (`PALPF`) : les couleurs des places gardees, dans sa palette.
- Arbres dans les plans 2-3 : **3 des 7 couleurs f du premier plan de l'original**, pas de moyennes ; la liste ecrit a la
  ligne du bandeau, a chaque image, la couleur 8 + f_w de la palette du premier plan du moment dans les places 4 w + g
  (`arbres_imm`, places 5-15) : position (puits, statue, chateau), eclair, explosion suivent. Les ecritures de palette des
  lignes suivantes sautent ces places (`couleurs(..., sauf_arbres)` : sinon les changements de zone, lignes 76, 97, 170,
  remettaient les couleurs du depart : puits et chateau verts). Deux trios (`COL_B`, `SEUIL_B` de make_pp2p.py) :
  A, les arbres (130 442 462 : f 4, 6, 1), et B, la statue puis le chateau et toute la zone 10 (222 333 444 : f 4, 3, 2,
  les gris du chateau, choisis sans trame : le mur exact ; plantes et porte grises) ; le jeu prend B quand la camera du
  premier plan depasse `SEUIL_B` (13238) : des piliers (colonnes 317-326) a la statue (424), 97 colonnes vides, jamais les
  deux regions a l'ecran (la statue est deja dans la palette du chateau). Les tuiles de B sont des copies (121) :
  `PP2P.BIN` a sa carte. Tramage ordonne fixe au monde pour les couleurs hors du trio ; tuiles de rendu exactes.
- Palette d'une ligne : 0 noir, 1-3 le fond, 4 w + g l'arbre w ; places libres 4, 8, 12 (fond 0, jamais affiche) : 12 le
  rouge a00 (yeux du heros, WELCOME, LIGHT! : `LIGHT_PLACE` 12), 4 et 8 par zone des objets : les couleurs du heros qui le
  rendent le mieux avec celles de la ligne (ecart moyen, pas son carre : le blanc, rare, ne prend pas de place), 8 = son
  pagne bleu 348 sur les lignes 76-169 (zone du flash : place 8 blanchie a la ligne 97, comme avant). Les lignes du flash
  (97) et de la torche (76) ecrivent toujours leur place (`preparer_palette`). Objets : convertis dans cette palette par
  zone (places stables 0-3, 4, 8, 12) ; couleurs f des ennemis A et B, de la porte, des squelettes -> la place de leur arbre
  (ou de l'arbre le plus proche).
- Par image : `pp2p_colonnes` (C) ecrit les plans 2-3 des colonnes qui entrent dans la fenetre du tampon ; `fond_2p_blit`
  (compo.s, Blitter) recopie les plans 0-1 du fond sous les lignes en mode A. Plus de tuiles compilees, de plans par ligne,
  de retouches ni de bord.
- Limites : le puits est trame (ses pierres 444 / 333 entre 555 et 222 : il partage le trio A avec la foret voisine).
- BYOD : le convertisseur PC/Mac et INSTALL.PRG font les trois fichiers (docs/byod-ste.md, operation `pp2p` de la recette).
- **Places liberees pour les creatures** (2026-11-26, demande du proprietaire ; maquette `tools-py/apercu_ennemis.py`) : 53 % des
  cameras des zones 0 et 4 n'ont ni arbre ni batiment a l'ecran. Alors les 6 places des arbres hors 4 w + 1 (celles des
  ennemis A et B, qui gardent les couleurs du premier plan) prennent, par zone des objets, des couleurs pour les creatures
  (`make_objets.py images_riches` : choisies sur leurs pixels, la plus utile d'abord). Seules les creatures qui
  apparaissent en terrain degage (aucune colonne de premier plan des pixels camera + 3 a camera + 640 a leur base : 25
  apparitions sur 43 ; les cas limites, pres des piliers et de la statue, gardent leurs couleurs) ont des images riches
  (45, a la fin de IMG ; bloc `LIBRE` d'`OBJ2P.BIN` : couleurs [4 zones][6 places], rang riche de chaque image ; fiche :
  bit 2 de "derriere"). Le heros ne change pas. Par image (`composer`) : `pp2_libre` = aucune colonne de premier plan dans
  la fenetre (`pp2_col`), ou une creature riche visible (elle garde ses couleurs ; un arbre qui entrerait au bord en
  meme temps : faux tons, rare : le heros revenant en arriere). La liste ecrit ces places a la ligne du bandeau
  (`arbres_imm`) et aux lignes 76, 97, 170 (`libre_imm`, `zone_libre`, `preparer_palette` : ecriture forcee). 4 plans : non
  fait, les ennemis A et B y utilisent les 7 places du premier plan (il faudrait couper le mode libre des qu'ils sont a
  l'ecran). Cout : `PLAINE2T` 96,5 -> 95,6 % d'images a l'heure (ecritures de palette en plus aux lignes 76, 97, 170) ;
  memoire du jeu complet (`BEAST2J`) : marge 330 -> 243 Ko ; INSTALL.PRG : 42 / 42 identiques (images riches comprises).
- **Cairns et statue** (obstacles du systeme A, signales par le proprietaire : rouges et gris) : leur palette de position
  (666 555 444 333 222 800 500) mettait le rouge 800 dans la place de leur gris principal (f 2, 5, 7 -> la place de f 6).
  Sans arbres a l'ecran (`pp2_libre`), les places 4 w + 1 prennent pour chaque palette du premier plan la couleur qui
  rend le mieux les pixels des ennemis A et B qui y tombent (`make_objets.py representants`, bloc `LIBRE` : 444 222 666
  ... pour celle des cairns). Variantes `PLAINE59` / `PLAINE79` (cairns, 2 + 2 / 4 plans), `PLAINE5S` / `PLAINE7S`
  (statue).

| images a l'heure (son, combat) | arbres en 4 plans | arbres en 2 + 2 |
|---|---|---|
| depart : grand arbre, foret (cameras 640-3600 ; `PLAINEO1` / `PLAINEU1`) | 72.4 % (2.32 VBL) | **99.4 %** (2.00) |
| foret dense et lac (3600-6600 ; `PLAINEO2` / `PLAINEU2`) | 89.8 % (2.12) | **97.0 %** (2.03) |
| plaine entiere (`PLAINE2S` / `PLAINE2T`) | 87.1 % (2.15) | **96.5 %** (2.03) |
| zone 10 (`BEASTPX` / `BEAST2X`) | 91.7 % (2.09) | 92.0 % (2.08) |

Zone 10 : peu d'arbres, le gain est ailleurs (boss). Memoire du jeu complet (`BEASTMJ` / `BEAST2J`) : marge 389 -> 330 Ko.
Variantes : `BEAST2A` (sans intro), `BEAST2T` (titre), `BEAST2U` (puits : entree, sortie, plaine relue ; module
`SOUTMODP`), `PLAINE2K` / `PLAINE4K` (zone 4 en combat), images figees `PLAINE51`-`54` / `PLAINE71`-`74` (2 + 2 / 4 plans :
puits 3300, 12544, statue 13300, chateau 14560), `PLAINE55`-`58` (autour de `SEUIL_B`) ; apercu sans le jeu :
`tools-py/apercu_pp2p.py sortie.png cameras...` (premier plan seul, palette de chaque position, 4 plans au-dessus).

## BEAST2P : 400 Ko rendus (2026-11-28)
Avec les arbres en 2 + 2 plans (`PP2P`), ni les tuiles compilees ni `composer_bord` ne servent plus (`if (false)` de
`composer`) ; pourtant `preparer` allouait encore les enregistrements des tuiles (`recs`, 354 x 25 x 28 = 247 800 octets)
et `preparer_lignes` les plans des lignes (149 616 octets). PP2P : `recs` non alloue (seules les lignes d'arbre de chaque
tuile, `lignes_arbre`, servent encore), `preparer_lignes` ne fait rien. Memoire de BEAST2P (`BEAST2M`, EmuTOS, 4 Mo,
avec les objets agrandis du meme jour) : sur le titre 25 -> **422 Ko** libres, en jeu 45 -> 452 Ko. Mesures inchangees a
une ou deux images pres (`PLAINEI5`-`I8`, `PLAINE2T`, `BEAST2X`, `BEAST2T`) ; captures de la plaine, de la zone 10 et
d'un aller-retour au puits (`BEAST2U`) normales.
Essai ecarte le meme jour : alleger `SONPREP.BIN` / `SONPREP1.BIN` (`--sauf` d'un instrument) : 137 a 179 Ko de gagnes,
mais 2 a 5 points d'images a l'heure perdus dans la plaine et le titre sous 100 % (le cote d'un instrument absent passe
par le chemin mixte).

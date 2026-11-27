# Ecrans du jeu complet (BEASTSTE.PRG, 2026-10-13)

`src/beast.cpp` = `plaine.cpp` avec `-DECRANS=1` : ecran du materiel, intro, ecran de titre, partie,
fin de partie, retour a l'ecran de titre (comme beast-falcon). Code : `src/ecrans.inl` ; affichage
PhotoChrome : `src/pcs.s` ; donnees : `tools-py/make_intro.py` (+ `make_pcs.py`), `tools-py/make_ecrans.py`.

## Enchainement
1. **Ecran du materiel** (ajout du portage, avant qu'AGT ne prenne la machine) : en **texte du TOS** sur l'ecran
   du bureau (`Cconws`, sequences VT52, colonnes par la Line-A ; meme disposition que beast-falcon
   `src/materiel.i`, sans changement video : toutes les resolutions du bureau) : machine (cookie `_MCH`),
   processeur (`_CPU`), TOS (en-tete `_sysbase` : version, annee ; EmuTOS : `ETOS` + `OSXH`), moniteur
   (monochrome : `Getrez`, GPIP 7 du MFP ; 50/60 Hz : `$ff820a`), ST-RAM (`phystop`), Blitter (`Blitmode`).
   (Avant la 0.3.2 : dessine dans un ecran a lui, police 5 x 7 du menu.) Sous Hatari STE en monochrome, tout texte
   du TOS sort brouille (un simple `printf` aussi) : Hatari, pas le programme (beast-falcon en monochrome : juste). **Incompatible** (pas STE / Mega STE, monochrome, moins de 4 Mo, pas
   de Blitter) : "SORRY, THIS GAME NEEDS:" + ce qui manque, une touche, retour au bureau (ecran du TOS
   intact). Sinon "LOADING..." : intro chargee et fondus calcules (~5 s sous Hatari), 3 s au moins (une
   touche abrege).
2. **Intro** (beast-falcon `src/intro.i`, instants de l'original depuis le debut de la musique) :
   Psygnosis, Reflections, noir, titre "Beast", puis le tableau ; fondus de 16 paliers de 5 VBL ;
   bouton/Espace/Entree : passe au tableau ; Echap : passe l'intro ; tableau : 10 s sans appui, fondu de
   la musique (`$554` du lecteur : `son_fondu`, `son_fini`). Musique de l'intro (SONINTRO, morceau 0).
3. Chargement de la plaine (ecran noir), puis **ecran de titre**.
4. **Ecran de titre** (beast-falcon `src/attract.i`, attract mode de l'original) : la plaine **sans premier
   plan** (ni arbres ni puits, comme l'original : lignes en mode B, defilement materiel ; mur toujours visible) qui
   defile (camera + 2 par tick, comme une marche a droite ; retour au depart avant la zone 4), le **grand arbre** de
   l'attract mode (sprites `$33ae8`, etat `titre2`, 128 x 105, 3 couleurs dans les places 9-11 ; de droite a gauche,
   2 px par tick, pause de 125 ticks hors de l'ecran, 400 au depart ; son haut passe derriere le bandeau), musique de
   la plaine morceau 1. Bandeau fixe en haut (lignes 0-96 : tout le ciel, `TITRE_BANDE`) : le ciel fige (`fond0`), la **lune**
   (beast-falcon `SPRITES_CIEL`, fixe : dessinee une fois, derriere les nuages : seulement sur le bleu du ciel ;
   couleurs : places 1-8 les plus proches), le **gros dirigeable**, fixe a gauche (meme principe) et le logo BEAST. Menu **place comme sur beast-falcon** : le selecteur au
   centre ligne 150, sur les montagnes, la version a droite 10 lignes plus bas (beast-falcon : en bas a droite, sur
   l'herbe, ou nos objets ne vont pas) : deux objets dessines a chaque image, en gris 999 comme beast-falcon (place
   12, libre sous le bandeau : pas de premier plan ; meme couleur sur toutes les lignes, pas d'entree de liste ;
   avant le 2026-10-15 : la plus claire des places des montagnes, aa9988, plus ocre ; places 13-15 encore libres) : **difficulte** (Normal / Easy / Story = energie + 0 / 10 / 30, comme beast-falcon ; gauche/droite
   ou 1-3) ; pas de mode graphique. Bouton/Espace : fondu de la musique puis la partie ; Echap (relachee depuis
   l'arrivee) : bureau.
5. **Ecran de chargement** (beast-falcon `src/chargement.i`, voir plus bas) : le marais et le texte qui defile ;
   bouton/Espace (relache depuis l'arrivee) ou 360 VBL apres la fin du texte (~32 s en tout) : la partie ; Echap : retour
   a l'ecran de titre.
6. **Partie** ; Echap : abandon, ecran de titre. **Mort** : animation, puis **ecran de fin** (crane du
   Beast, musique de fin SONFIN, fondus de 16 paliers de 4 VBL ; bouton (relache d'abord), Echap, ou fin
   de la musique), puis l'ecran de titre.

## Images PhotoChrome (intro)
- Affichage : module PCS v6 de dml dans AGT (`agtsys/m68k/ste/dispv6.s`, `b416c52.s`), recopie et adapte
  dans `src/pcs.s` (AGT reste intact) : 416 px de large (bordures gauche/droite ouvertes), **zone normale de
  l'ecran** : ligne 63 (synchronisation, noire) puis 199 lignes (`HAUT_OUVERT = 0` ; avec la bordure haute
  ouverte comme dispv6.s, 226 lignes, mais les ~29 du haut sont invisibles dans une fenetre sans bordures et
  sur bien des televiseurs : images coupees en haut, signale par le proprietaire) ; Timer A (120) avant la
  ligne 63, la synchronisation attend le debut de l'affichage ; par ligne, 3 palettes de 14 couleurs (0-13)
  copiees par le Blitter (HOG) et 10 couleurs (6-15) par le 68000 : ~52 couleurs par ligne.
- **Mega STE** (2026-10-16) : un nop de moins entre la longueur et le depart du Blitter a chaque ligne
  (`configure_mste` de `b416c52.s` : dml a prepare cette variante, `pcsv6_timera_mste`, mais AGT installe toujours
  celle du STE) ; sans elle, intro brouillee sous Hatari (Mega STE a 8 et 16 MHz, TOS 2.06 et EmuTOS). `src/pcs.s` :
  la routine est une macro (`pc6_affichage mste`) assemblee deux fois, `pcs_ouvrir` installe `pc6_timera_mste` si
  `bMegaSTE` (AGT : cookie `_MCH` = `$00010010`). Images du Mega STE identiques au pixel pres a celles du STE ; STE
  inchange. (AGT remet le Mega STE a 8 MHz, cache coupe, au lancement : le jeu y tourne comme sur un STE.)
- **Pas de table de conversion pour 416 px dans l'outil `pcs` d'AGT** (il ne connait que 320 x 200 ; son
  format de profil CSV n'est pas documente). D'ou notre convertisseur `tools-py/make_pcs.py`, sur une table
  **mesuree sous Hatari** (`PCSCAL.PRG` : chaque ligne d'une seule couleur, une teinte par palette ;
  `PCSCALM.PRG` : groupes alternes, alignement) : couleur c, palette 0/1/2 du Blitter a x = 5 + 8c (+112,
  +224) ; avant : palette 2 de la ligne precedente (c < 6) ou valeur du 68000 (c >= 6) ; le 68000 ecrit la
  ligne suivante en fin de ligne (couleurs 6-11 visibles des x = 357-409) ; pixel 0 de l'image a x = 8
  (408 px utiles). Conversion : k-moyennes contraintes ligne par ligne + diffusion d'erreur ; couleur 0
  noire la ou elle deborde a gauche (x < 8). Rendu simule (`make_pcs.rendu`) identique a la capture.
- Images calees sur la fenetre normale 320 x 200 (pixel 40 de l'image = x 48 de l'ecran avec bordures,
  mesure : capture identique au pixel pres au rendu simule) : images de l'Amiga a l'identique (sauf leur
  ligne 0 : celle de la synchronisation) ; tableau reduit a 320 x 240, coupe a 199 lignes.
- **Son pendant l'affichage** : la routine d'affichage occupe le 68000 sur ~210 lignes. Le son
  (`son_vbl`) tourne a la fin de l'affichage (fin du Timer A), interruptible et jamais deux fois a la
  fois ; le Timer A est lance en toute premiere instruction de la VBL. La musique de l'intro est plus lourde
  que celle de la plaine : le son n'avait pas fini a temps sur 7 a 14 % des trames des images (tick du
  lecteur perdu : tempo irregulier) ; desormais le tick manque est rattrape a l'appel suivant (20 trames en
  retard sur toute l'intro, aucun tick perdu ; mesure `BEASTI.PRG`). **6258 Hz** : 12517 Hz (aigus) ne tient
  pas (68000 sature : la boucle principale ne tournait plus qu'une VBL sur deux). Musique de l'intro
  pre-calculee (rendu hors ligne, 12517 Hz, joue par le DMA seul : ~1 Mo mono pour ~81 s, 2 Mo en stereo ;
  place en memoire pendant l'intro) : ecartee par le proprietaire (1 Mo de disque de trop ; la musique lui
  convient une fois le retard du son corrige). (Premier essai, son dans la VBL et
  Timer A lance apres la recopie des pointeurs : bordure haute ratee une image sur 5, presque toutes avec
  le son ; mesure image par image.)
- **Fondus** : 16 paliers comme l'original (composante - k). Pendant l'affichage il ne reste au 68000 que
  ~35 lignes par trame : les palettes des 14 paliers intermediaires sont calculees au chargement (table de
  4096 couleurs par palier, `pcs_table`/`pcs_fondu`, ~30 cycles par couleur ; en C : ~20 s, en assembleur :
  ~4 s), 1,3 Mo liberes apres l'intro.
- Clavier et joystick pendant l'affichage : interruption de l'ACIA coupee (elle retarderait le Timer A),
  octets lus par scrutation (`pcs_entree`).
- Pendant l'affichage : pas d'interruption du TOS (Timer C coupe) : ne rien charger.

## Ecran de titre : bandeau et palette
- Le bandeau du jeu (lignes 0-21, mode de ligne H) a une hauteur variable (`bandeau_h`) : 86 lignes au titre, un
  tampon commun aux 3 tampons d'image (`titre_bande`). Sous le bandeau, `titre_ciel` : lignes en mode B jusqu'a
  174 (pas de premier plan).
- Palette du bandeau (lignes 0-96) : places 0-7 du ciel (noir, bleu 678, gris 777-ccc) ; la place 8 (778, quasi
  777) fusionnee avec 777 sur les lignes du gros dirigeable seulement (20-46 ; vers l'horizon, 778 est le bleu du
  ciel : fusionnee partout, le bas du ciel devenait gris ; choisie ligne par ligne selon la couleur dominante, elle
  changeait sur des lignes consecutives : entrees de la liste trop proches, bas de l'image decale d'une VBL de temps
  en temps) ; places 8-10 : les bleus du gros dirigeable (345, 456, 567) ; 11-15 : les
  couleurs 3-7 du logo (couleurs de la copperlist `$27a58`, fixes sur ses lignes). Les couleurs 1 (aaa) et 2 (le
  degrade de la copperlist) du logo, 24 et 36 pixels sur ~8900, prennent le gris aaa du ciel et la plus proche des
  autres : le logo n'a plus de changement de couleur par ligne (avant : jusqu'a une entree de liste toutes les 3 puis
  6 lignes, couteuse). Sous le bandeau, les places 9-11 : les 3 couleurs du grand arbre (palette des lignes 0-174
  sauvee et remise : `pal_origine`, `pal_jeu`). Logo reduit a 70 % (224 x 84). Lune et dirigeable : couleurs les plus
  proches parmi les places 1-10 (sans le bleu du ciel : ils y disparaissaient).
- Objets du titre (`titre_dessiner`) : le grand arbre et le menu par le systeme d'objets (`objet_e` : image hors
  d'OBJETS.BIN, effacee et redessinee a chaque image dans les copies du fond).
- **Gros dirigeable fixe** (`TITRE_GROS_X`, defaut 0 : a gauche, lignes 20-46 ; -1 : sans) : dessine une fois dans
  le bandeau comme la lune, sans cout par image, dans ses bleus d'origine (places 8-10).
- **Dirigeables mobiles : pas pour l'instant.** Ils sont dans le bandeau fixe (lignes 20-68) et derriere les nuages : les
  redessiner a chaque pas (copie propre du ciel, dirigeable sur le bleu seulement, logo par-dessus) coutait 270 000
  cycles (petit) et 630 000 (gros) en C ; en assembleur, ~40 000 estimes pour le gros, qui avance d'un pixel toutes
  les 1,5 image, pour une marge de moins de 20 000 cycles par image (`TITRE_CHARGE`). Pas de temps libre a
  l'attente de la VBL : une image du titre demande toujours plus d'une VBL. Pistes : un pas toutes les 4 images
  (saccade), ou assembleur et un pas toutes les 2 images.
  2026-11-28 : mixeur prepare sur le titre (`SONPREP1.BIN`, docs/son-ste.md) : marge mesuree ~40 000 cycles par image
  (100 % a + 40 000 ; mixeur d'origine : ~20 000).
- **Gros dirigeable mobile** (2026-11-28, `T2_MOBILE`, 1 par defaut depuis le meme jour, choix du proprietaire ; 0 : fixe ; variantes `BEASTTD` (a regarder),
  `BEASTTDM` (mesure, `T2_GROS_VISIBLE` : toujours a l'ecran, le pire cas), `BEASTTDK` / `BEASTTDL` (+ 10 000 / 20 000
  cycles), `BEASTTDO` (mixeur d'origine sur le titre) ; film `shots/film/titre_dirigeable_mobile.mp4`). Comme l'original
  (`sub_2cad8`) : + 1 px tous les 3 ticks vers la droite, boucle de 512 px (hors de l'ecran de 320 a 447, puis repart de
  -64) ; depart a une place au hasard a chaque titre. Par image, apres les nuages : rectangle precedent du tampon remis
  aux plans 2-3 du logo seul (`t2_g_logo`, en C), puis `dirigeable_2p` (compo.s) sur ses groupes : 16 decalages faits au
  chargement (`t2_g_dec`, 8,6 Ko ; avec `t2_g_logo` : 10,8 Ko de plus dans la zone du titre), plans 2-3 = logo | (dirigeable
  hors du logo), plans 0-1 (nuages) mis a zero sous lui ; groupes sans pixel visible sautes. Remplace `masquer_01`.

  | titre (2000 ticks, son, dirigeable toujours a l'ecran) | a 2 VBL | 3 VBL |
  |---|---|---|
  | `BEASTTDM` (mixeur prepare) | **100 %** (998 / 998) | 0 |
  | + 10 000 cycles (`BEASTTDK`) | 100 % | 0 |
  | + 20 000 cycles (`BEASTTDL`) | 99,5 % | 5 |
  | mixeur d'origine (`BEASTTDO`) | 97,2 % | 28 |

  Cout du dirigeable mobile : ~20 000 cycles par image (la marge passe de ~40 000 a ~20 000).
  Par defaut (boucle de 512 px, hors de l'ecran une partie du temps) : `BEASTT2` et `BEAST2T` 100 % (998 / 998). Memoire
  sur le titre (fichiers du titre, `SONPREP1.BIN`, dirigeable : 327 960 octets ; `BEAST2M`, `BEASTMM`) : marge `BEAST2P`
  75 Ko, `BEASTSTE` 231 Ko.
- **Essai abandonne : ciel qui defile sous le logo** (logo en objet redessine sur le ciel en mode B, seulement la
  ou la bande de nuages a bouge) : les bandes bougent presque a chaque image (et le triple tampon compare a 3 images
  plus tot) ; effacer + redessiner le logo coute plus d'une VBL (limite par la memoire : ~32 acces par groupe de
  16 px) : 0 % des images a l'heure avec le logo a 70 %, 31 % a 55 % sans arbres. Choix du proprietaire : ciel fige.
- **25 img/s tenues a 100 %** (`BEASTT2.PRG`, 2000 ticks, `scripts/bench.sh BEASTT2.PRG 5000` : 998 images sur
  998 a 2 VBL ; profil : `BEASTTP`). Etapes : arbre 128 x 105 : 86 % a l'heure (images en retard = son passage,
  clignotement signale par le proprietaire) ; arbre a 80 % : 94 % ; plus de composition du ruban au titre (aucune
  ligne en mode A ; recompose en entier au debut de la partie : `fenetre_prec`) : 97,4 % ; plus de modes ni de
  retouches des lignes quand la fenetre avance (une image sur 4) : 98,8 % ; entrees du bandeau fixe plus
  retouchees a chaque image ; couleurs du logo changees au plus toutes les 6 lignes (`TITRE_ECART`, chaque entree
  de la liste attend le debut de sa ligne) et arbre a 70 % : 100 %. Le menu : deux objets a la largeur des textes.
- **Retenu le 2026-11-26 : titre en 2 + 2 plans, defaut du jeu** (`TITRE2P`, `T2_DEVANT`, `T2_ARBRE`, `MUR2P` valent
  `ECRANS` ; docs/decisions.md). Nuages qui defilent, gros dirigeable devant eux, pas de lune, grand arbre entier, mur en 2 + 2
  plans. Variantes gardees : `BEASTT2` (mesure : 996 / 997 images a 2 VBL), `BEASTTP` (profil), `BEASTT2V` (l'ancien titre :
  997 / 998), `BEASTTK` (+ 10 000 cycles : 99,3 %). Les variantes d'essai citees plus bas (`BEASTT2C` a `BEASTT2J`,
  `BEASTTP*`, `BEASTTK2-4`, `BEASTTG*`) sont retirees : leurs reglages sont dans le texte (`-DT2_OBJETS`, `-DT2_DEVANT=0`
  avec `TITRE2P.BIN`, `-DT2_ARBRE=0`...). Zone 10 apres le titre, boucle titre / partie / mort / titre (`BEASTM`), puits
  aller-retour (`BEASTPM`), fin de la zone 10 jusqu'au titre (`BEASTPT`) : verifies par captures.
  Meme jour (demande du proprietaire) : le dirigeable change de place a chaque affichage du titre (nouvelle partie,
  retour) : premier groupe de 0 a 16 (x = 0 a 256, par 16 px : toujours 4 groupes, meme cout par image ; `BEASTT2` 996 /
  997), tire du compteur de VBL a l'entree (`g_vbl`), jamais deux fois le meme de suite ; pose dans les bandeaux par
  `t2_bandeaux` (derriere le logo la ou il le croise). `TITRE_GROS_X` ne sert plus qu'a l'ancien titre.
- **Essai : bandeau en 2 + 2 plans, nuages qui defilent sous le logo** (2026-11-26, variantes gardees, pas dans le jeu ;
  suite de l'essai du mur, docs/plaine-ste.md). `-DTITRE2P=1`, donnees `TITRE2P.BIN` (`tools-py/make_titre2p.py
  build/data sortie.bin [apercu.png]`, 26 Ko) ; variantes `BEASTT2C` (= BEASTT2), `BEASTTPC` (profil), `BEASTT2D` /
  `BEASTTPD` (avec aussi l'herbe et le mur en 2 + 2 plans, `MUR2P`), `BEASTT2E` / `BEASTT2F` (= T2D sans la lune / sans
  lune ni dirigeable : `-DT2_OBJETS`, 1 lune, 2 dirigeable).
  - Lignes 0-84 (`t2_h` : jusqu'au bas du logo), un bandeau par tampon (`t2_bandeaux`, 3 x 15,5 Ko) : nuages dans les
    plans 0-1, 3 couleurs par bande de nuages (le bleu dominant impose, sinon la bande du haut changeait de bleu ; 4-7
    avant ; les pixels du gros dirigeable comptent dans le choix : bande 22-62 = 456 678 aaa), tramage ordonne fixe au
    motif du ciel ; logo dans les plans 2-3, 3 couleurs (800 b66 ecc ; 5 avant, plus de reflets blancs), ecrit une
    fois. Nuages recopies a chaque image par le Blitter (`ciel_2p`, compo.s : skew + FXSR pour le decalage fin, HOG une
    ligne par transfert, comme objets.s) ; lune et gros dirigeable recomposes derriere eux (`ciel_objet`, compo.s :
    seulement sur les pixels du bleu de la ligne ; lune tramee entre le bleu et 999, sinon invisible : 789/89a).
  - Lignes 85-96 : mode B, le ciel d'origine (couleurs et defilement materiel). Changement de palette a la ligne 85 :
    places 4-8 ecrites d'abord (le ciel d'origine les montre ; c'etait le rouge du logo : premiers pixels de la ligne
    rouges).
  - Le ciel du titre suit sa propre horloge (`t2_ciel_base`, un pas par tick modulo sa periode, 19200 en base : p0 des
    bandes des lignes 0-96 remplace dans `composer`) : pas de saut quand la camera du titre recule (rebouclage).
  - Essai ecarte : zones de palette coupees aux lignes du dirigeable (20-46) : couture visible dans les nuages a 47.

  | ecran de titre (2000 ticks, son) | a 2 VBL | 3 VBL | objets (dont ciel) | mur |
  |---|---|---|---|---|
  | actuel (`BEASTT2`, `BEASTTP`) | **100 %** (997 / 998) | 0 | 0.43 | 0.26 + 0.06 |
  | nuages, bandeau sur 97 lignes, sans lune ni dirigeable (premier essai) | 97.7 % | 22 | 0.83 | 0.27 + 0.06 |
  | idem + herbe et mur en 2 + 2 plans | 99.9 % | 1 | 0.79 | 0.12 + 0.02 |
  | nuages (lignes 0-84) + mur 2 + 2, sans lune ni dirigeable (`BEASTT2F`) | **99.9 %** (996 / 997) | 1 | | |
  | + gros dirigeable (`BEASTT2E`) | 97 % | 29 | | |
  | + lune et dirigeable (`BEASTT2D`, `BEASTTPD`) | 92 % | 75 | 1.11 | 0.13 + 0.02 |
  | lune et dirigeable, mur en 4 plans (`BEASTT2C`, `BEASTTPC`) | 87 % | 123 | 1.09 | 0.28 + 0.06 |

  Couts : nuages ~0,35 VBL par image (Blitter), lune + dirigeable ~0,3 (~120 cycles par groupe de 16 px, ~400 groupes ;
  la lune les deux tiers, pour un croissant a peine visible). Le mur en 2 + 2 plans paie les nuages, pas les objets.
- **Essai : grand arbre a sa taille d'origine en 2 + 2 plans** (2026-11-26, suite de l'essai precedent, demande du
  proprietaire : arbre, mur et ciel anime ensemble). `-DT2_ARBRE=1` (avec `TITRE2P`), donnees `ARBRE2P.BIN`
  (`tools-py/make_arbre2p.py build/data sortie.bin [apercu.png]`, 35 Ko) ; variantes `BEASTT2G` (tout : nuages, lune,
  dirigeable, arbre, mur), `BEASTT2H` (sans lune ni dirigeable), `BEASTTPG` (profil), `BEASTTG1` / `BEASTTG2` (marge :
  10 000 / 20 000 cycles de plus par image).
  - Mesure d'avant (arbre a 70 % en 4 plans) : 0,31 VBL par image en moyenne (`BEASTTP` - `BEASTTPA`, sans l'arbre), ~0,45
    quand il est a l'ecran (64 % du temps) ; a 100 % (surface x 2) : ~+0,45, impossible en 4 plans (marge du titre :
    20 000 cycles, `BEASTTK2` 100 %, `BEASTTK3` 99 %, `BEASTTK4` 97 %).
  - Lignes 85-174 du titre : decor dans les plans 0-1 (copie propre au titre ecrite dans `fond0` en entrant, la version 0
    du fond remise en sortant : `a2_decor`), 3 places de la palette d'origine par zone (85-90, 91-96, 97-169, 170-174 :
    le degrade derriere les pitons garde ses lignes ; les autres places tramees, ecart jusqu'a 3 crans : montagnes 876
    entre a98 et 766) ; arbre 128 x 105 (lignes 70-174, le haut derriere le bandeau du logo) dans les plans 2-3, ses 3
    couleurs (442 331 553). Par image et par bande de lignes, dans le tampon : rectangle precedent a zero, puis l'arbre
    copie au Blitter avec son decalage fin (`plans23`, compo.s : sans masque ni sauvegarde). Menu : place 4 (decor 0 +
    arbre 1 : jamais affichee par eux), objet 4 plans dessine par-dessus.

  | ecran de titre (2000 ticks, son) | a 2 VBL | 3 VBL |
  |---|---|---|
  | actuel (`BEASTT2`) : ciel fige, arbre a 70 % | 100 % (997 / 998) | 0 |
  | **tout en 2 + 2 plans** (`BEASTT2G`) : nuages, lune, dirigeable, arbre a 100 %, mur | **99.9 %** (995 / 996) | 1 |
  | idem sans lune ni dirigeable (`BEASTT2H`) | 99.9 % (996 / 997) | 1 |
  | `BEASTT2G` + 10 000 / 20 000 cycles par image (`BEASTTG1` / `BEASTTG2`) | 99.7 % / 97 % | |

  Profil (`BEASTTPG`) : objets 1,12 VBL (nuages, lune, dirigeable, arbre, menu), effacement 0,04 (menu seul), mur 0,13 +
  0,02. L'arbre en 2 + 2 plans coute moins a 100 % qu'en 4 plans a 70 % : c'est lui qui paie la lune et le dirigeable.
  - **Haut de l'arbre** (lignes 70-84, signale par le proprietaire : coupe net sous le bandeau du logo ; l'original le
    fait passer derriere le titre, visible entre les lettres) : dessine a chaque image dans le bandeau du tampon
    (`a2_haut`, `arbre_haut` de compo.s : la ou le logo est transparent, plans 2-3 = l'arbre, plans 0-1 a zero ; places
    4, 8, 12 du bandeau, jamais affichees par les nuages = ses couleurs ; rectangle precedent : plans 2-3 du logo seul,
    `a2_logo`). Raccord invisible a la ligne 85. Cout : la marge ne suffit plus pour tout garder :

  | avec le haut de l'arbre (2000 ticks, son) | a 2 VBL | 3 VBL |
  |---|---|---|
  | nuages, lune, dirigeable, arbre, mur (`BEASTT2G`) | 92 % (880 / 958) | 78 |
  | sans la lune (`BEASTT2I`) | 97 % (952 / 982) | 30 |
  | sans lune ni dirigeable (`BEASTT2H`) | **99.9 %** (996 / 997) | 1 |
- **Dirigeable devant les nuages** (2026-11-26, choix du proprietaire : plus de lune). `-DT2_DEVANT=1`, `TITRE2D.BIN`
  (`DEVANT=1 tools-py/make_titre2p.py`) ; variantes `BEASTT2J` (nuages, dirigeable devant, arbre entier, mur ; sans la
  lune), `BEASTTGJ` (marge : + 10 000 cycles). Le gros dirigeable est fixe dans les plans 2-3 des bandeaux, comme le
  logo (derriere lui la ou il le recouvre), ses 3 bleus d'origine (345 456 567) dans les places 4, 8, 12 de ses lignes
  (nuages 0 : jamais affichees par eux) ; il ne compte plus dans le choix des couleurs des nuages (bande 22-62 : 678 999
  bbb, comme sans lui). Par image, apres les nuages : ses pixels a zero dans les plans 0-1 (`masquer_01`, compo.s : un
  `and.l` par groupe non vide, liste faite au chargement). Devant les nuages au lieu de derriere (l'original : derriere).
  Optimisations du meme jour : l'arbre n'efface plus de son rectangle precedent que ce que sa nouvelle copie ne recouvre
  pas (elle ecrit tous ses groupes) ; `arbre_haut` saute les groupes sans pixel de l'arbre.

  | titre (2000 ticks, son) | a 2 VBL | 3 VBL |
  |---|---|---|
  | dirigeable derriere les nuages (`BEASTT2I`) | 97 % | 30 |
  | dirigeable devant, effacement en C | 99.0 % | 10 |
  | + `masquer_01` (assembleur) | 99.3 % | 7 |
  | + effacement partiel de l'arbre (`BEASTT2J`) | **99.9 %** (996 / 997) | 1 |
  | `BEASTT2J` + 10 000 cycles par image (`BEASTTGJ`) | 99.3 % | 7 |
- **Rebouclage sans saut** : la camera du titre recule avant la zone 4 (sinon, montagnes qui sautaient a une autre
  position toutes les ~60 s, signale par le proprietaire) d'un multiple de la periode du decor visible sous le
  bandeau (`titre_periode` : decalage d'une bande (base num + P) / den mod 320, periode 320 den / pgcd(num,
  320 den) ; mur : 320 ; ppcm : 640 en base). D'ou le bandeau sur tout le ciel : la bande de nuages des lignes
  86-96 (vitesses 1/4, 1/5) portait la periode a 6400, plus que le parcours disponible (~3100).
- Changement de mode (titre / partie) : modes des lignes refaits meme si la fenetre n'a pas bouge
  (`plans_deja`) : sinon, apres une mort pres du depart, quelques images du titre gardaient la disposition du
  jeu (flash signale par le proprietaire). Apres le crane, la palette reste noire (`liste_pal0`) jusqu'a la
  premiere image du titre.
- Palette de la ligne 0 : une copie par mode (`pal0_jeu`, `pal0_titre`) : sinon une image prete de
  l'autre mode s'affichait une fois avec les mauvaises couleurs au changement.

## Ecran de chargement (avant la partie)
- Original (`loc_2a74e`-`$2aa16`, beast-falcon `docs/analysis.md`) : image du marais 224 x 117 en 32 couleurs,
  et sous elle le texte ("As the mist clears...") en **haute resolution** (lignes 175-190, 1 plan, couleur `$754`), qui
  recule de 2 px par VBL ; l'original charge la plaine pendant ce temps (sur le STE elle est deja en memoire : ecran de
  titre).
- STE : image en basse resolution (x 48, y 20 : centree) ; le texte en **moyenne resolution** (640 px) : la liste
  d'affichage (deux entrees generees comme celles de la plaine) ecrit `$ff8260` = 1 et la couleur 1 du texte a la ligne
  175, `$ff8260` = 0 a la ligne 192 ; la VBL remet la palette de l'image. Sous Hatari, la resolution ecrite par une
  entree (dans la bordure droite de la ligne y - 1) vaut deja pour la ligne y - 1 : avec le retour a la ligne 191, la
  derniere ligne du texte (190) etait en basse resolution (queues des f, g, y en traits decales ; vu par le
  proprietaire). Les lignes 174 et 191 sont vides : le resultat est le meme quelle que soit la ligne qui change. La memoire video a 160 octets par ligne dans
  les deux resolutions ; en moyenne resolution, 2 plans entrelaces : le texte dans le plan 0. Verifie sous Hatari
  (cycle pres) du premier coup ; a confirmer sur vrai STE (`docs/tests-materiel.md`).
- Texte : bande precalculee (`make_ecrans.py chargement`, meme calcul que beast-falcon), 16 lignes de 1 bit par pixel ;
  a la VBL t, les bits 2t + 2 a 2t + 577 recopies par le 68000 aux pixels 32-607 (36 mots par ligne, decalage par un
  `lsr.l` sur deux mots) juste apres la VBL : fini bien avant la ligne 175, un seul ecran suffit.
- Couleurs : l'image en a 20 (jusqu'a 19 sur une meme ligne, autour de la creature : une palette par ligne ne suffisait
  pas). 4 fusions (calcul glouton : pixels x distance au carre, en gardant deux rouges pour l'oeil) : f00 -> a00 (1
  pixel), 700 -> 500 (8), 321 -> 311 (135), b88 -> a77 (66).
- Memoire : fichier `CHMARAIS.BIN` (20 Ko : palette, couleur du texte, largeur de la bande, derniere VBL, image, bande)
  lu a chaque fois dans les copies du fond (`fond0b_bloc`, comme le crane), recopiees ensuite : rien de plus en
  permanence. Les autres ecrans de chargement (puits, arbre, chateau : `CHARG_ECRANS` de `make_ecrans.py`) viendront
  avec leurs niveaux.

## Entree du puits (provisoire)
- Original (`sub_2dccc`, `loc_28b5a`, beast-falcon `docs/analysis.md` "Entrances" et "The well") : haut devant le
  puits du depart (bases `$68e`-`$6a3`) : au lieu du saut, le heros se tourne (image 3/4) pendant 5 ticks, puis de face ;
  une derniere image, puis fondu de la musique et ecran de chargement du puits ("Peering over the edge...", fichier
  `$38650`).
- STE (`entree_test`, `entree_logique`, `retour_plaine` dans `src/jeu.inl` ; `puits_provisoire` dans `src/ecrans.inl`) :
  meme entree ; le souterrain n'etant pas porte, l'ecran de l'entree est suivi directement de celui de la sortie sans la
  cle ("Perhaps a key would have helped ?", `loc_1ebc6`), puis retour a la plaine devant le puits (base `$69e`, regard a
  droite, energie gardee, sans ennemis ni message, musique 2 ; palette grise du puits par la position). Echap sur l'un
  des ecrans : ecran de titre. Fichiers `CHPUITE.BIN`, `CHPUITC.BIN` (image du puits : 16 couleurs, aucune fusion).
- Sans les ecrans (`PLAINE*.PRG`) : le heros se tourne puis reste dans la plaine.
- Arbre-maison (`$147`-`$14e`) et porte du chateau (`$1bb9`-`$1bc6`) : pas encore, on y saute.

## Fin de partie
Crane : 21 couleurs ramenees a 16 (`make_ecrans.py`, sans tramage, l'oeil rouge garde), affiche par la
liste d'affichage (liste sans entree ; palette par `liste_pal0` : le pointeur de palette de l'en-tete
n'etait pas pris, a revoir). **Crane et musique de fin lus a la mort**, dans les trois copies du fond
(`fond0b`, desormais d'un seul bloc de 192 Ko, inutilisees pendant cet ecran, recopiees de `fond0` ensuite) :
ecran noir, lecture (GEMDOS sous AGT), fondu. La banque de fin est neuve a chaque fois (corrigee par
`son_init`) ; la banque de la plaine, deja corrigee, est reprise avec 0 correction (`son.s`).

## Memoire
Plaine seule (`PLAINEMJ`) : 165 Ko libres. Jeu complet (`BEASTMJ`, `scripts/bench.sh BEASTMJ.PRG 1500`) :
**109 Ko libres** (en plus : logo 12 Ko, bandeau du titre 15,5 Ko, palettes 6 Ko, code des ecrans et de
PhotoChrome). Premier essai (crane, musique de fin et ecran du materiel gardes en memoire) : il ne restait
rien (`memoire insuffisante` des que le code grossissait). L'ecran du bureau est rendu au TOS
apres l'intro (ecran du bureau, palette noire jusqu'a la sortie). L'intro (1,9 Mo avec les fondus) est
liberee avant le chargement de la plaine.

## Variantes (`src/var/BEAST*.cpp`)
`BEASTA` (sans intro), `BEASTL` (sans intro, bouton au titre au tick 100 : ecran de chargement), `BEASTPU` (sans intro
ni titre, devant le puits : droite puis haut, entree du puits, ecrans de 150 VBL, retour, et de nouveau), `BEASTM` (sans intro,
bouton au titre au tick 100, chargement de 100 VBL, coup recu au tick 150, mort au 1er coup : titre -> chargement ->
partie -> crane -> titre, en boucle), `BEASTS0` (intro sans son), `BEASTMJ` (memoire
libre, `scripts/bench.sh BEASTMJ.PRG 1500`), `BEASTQ` (Echap simule au titre : retour au bureau). Options :
`-DINTRO=0`, `-DINTRO_AUTO=n`, `-DTITRE_AUTO=n`, `-DMORT_AUTO=n`, `-DECHAP_AUTO=n`, `-DCHARG_AUTO=n` (chargement quitte apres n VBL), `-DMATERIEL_VBL=n`. Mesures du titre : `BEASTT` / `BEASTT2` (1000 / 2000
ticks, `-DTITRE_MESURE` : histogramme des durees d'images), `BEASTTP` (profil par poste), `BEASTT0` (sans le grand
arbre, `-DTITRE_SANS_ARBRE`).
Calibration PhotoChrome : `PCSCAL.PRG`, `PCSCALM.PRG`.
Piege : `scripts/keytest.sh` n'arrive pas a envoyer Echap (code 1 : sans effet, meme dans la plaine) ; si
VBL_A et VBL_B sont trop proches, Hatari (accelere) finit avant l'envoi de la touche et le script reste
bloque sur la FIFO : ecarter les captures (ex. 900 et 3500). Captures de l'intro avec `HATARI_EXTRA="--borders on --crop off"`
(overscan). Incompatibles : `MACHINE=st`, `MEMSIZE=2`, `MONITOR=mono`.

### Place du dirigeable au premier titre (2026-11-26)
Signale par le proprietaire : au lancement, le dirigeable etait toujours au meme endroit (a droite du logo). Le tirage
(`ecrans.inl`, `T2_DEVANT`) prenait le compteur de VBL a l'entree du titre : apres un demarrage et une intro de duree
fixe, il vaut toujours la meme chose (sous Hatari ; sur un vrai STE, a peu pres). Les horloges n'aident pas : sous Hatari
avec EmuTOS, l'heure du GEMDOS (`Tgettime`) et celle du clavier (`Gettime`) partent de la meme valeur a chaque demarrage.
Choix du proprietaire : un fichier `BEAST.RND` (2 octets) dans le dossier du jeu, lu et reecrit a chaque lancement
(generateur congruentiel), melange au compteur et aux horloges (`hasard_depart`, `main` de plaine.cpp ; disque protege en
ecriture : sans lui). Verifie : trois lancements de `BEASTA`, trois places.

### Trait gris de l'horizon (2026-11-27)
Signale par le proprietaire : une bande grise tramee sous le logo du titre (lignes 76-81). La bande de couleurs 63-81 de
`make_titre2p.py` (`ZONES_CIEL`) melait le bleu du ciel (63-75) et le gris de l'horizon (76-81) : ses 3 couleurs (678,
888, aaa) tramaient le gris ; bande coupee a 76. En jeu, ces lignes 76-79 etaient un trait gris (778 d'origine, 777 apres
la fusion de WELCOME) : demande du proprietaire, le bleu du ciel a la place, plus discret (`make_plaine.HORIZON_BLEU` : la
place de 777 y prend 678, ses quelques pixels de nuage aussi ; le titre fait de meme sur son fond). La zone d'objets
76-96 perd une couleur stable (777 : 7 places au lieu de 8).
BEAST2P (0.6.2) : les lignes 76-79 restaient grises (999, pleine largeur). `make_pp2p.py` garde 3 couleurs de fond par zone ;
la zone 22-96 gardait les places 1, 4, 8 et, sur 76-79, le bleu est a la place 6 (la place 1 y vaut 434) : il tombait sur
999. Zones 22-75, 76-79, 80-96 (`GARDEES` : 1, 4, 8 imposees au-dessus et au-dessous, les couleurs d'avant) ; 76-79 prend
ses 3 places les plus vues (678, 999, 888 : le bleu et les nuages).

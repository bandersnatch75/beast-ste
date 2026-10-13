# Ecrans du jeu complet (BEAST.PRG, 2026-10-13)

`src/beast.cpp` = `plaine.cpp` avec `-DECRANS=1` : ecran du materiel, intro, ecran de titre, partie,
fin de partie, retour a l'ecran de titre (comme beast-falcon). Code : `src/ecrans.inl` ; affichage
PhotoChrome : `src/pcs.s` ; donnees : `tools-py/make_intro.py` (+ `make_pcs.py`), `tools-py/make_ecrans.py`.

## Enchainement
1. **Ecran du materiel** (ajout du portage, avant qu'AGT ne prenne la machine, par le TOS : XBIOS
   `Setscreen`/`Setpalette`) : machine (cookie `_MCH`), TOS (en-tete `_sysbase` : version, annee ;
   EmuTOS : `ETOS` + `OSXH`), ecran (moniteur monochrome : `Getrez`, GPIP 7 du MFP ; 50/60 Hz : `$ff820a`),
   memoire (`phystop`), Blitter (`Blitmode`), dans la police 5 x 7 du menu de beast-falcon (completee :
   chiffres 5-9, J, W, X, Z, signes). **Incompatible** (pas STE / Mega STE, monochrome, moins de 4 Mo, pas
   de Blitter) : "SORRY, THIS GAME NEEDS:" + ce qui manque, une touche, retour au bureau (ecran du TOS
   remis). Sinon "LOADING..." : intro chargee et fondus calcules (~5 s sous Hatari), 3 s au moins (une
   touche abrege).
2. **Intro** (beast-falcon `src/intro.i`, instants de l'original depuis le debut de la musique) :
   Psygnosis, Reflections, noir, titre "Beast", puis le tableau ; fondus de 16 paliers de 5 VBL ;
   bouton/Espace/Entree : passe au tableau ; Echap : passe l'intro ; tableau : 10 s sans appui, fondu de
   la musique (`$554` du lecteur : `son_fondu`, `son_fini`). Musique de l'intro (SONINTRO, morceau 0).
3. Chargement de la plaine (ecran noir), puis **ecran de titre**.
4. **Ecran de titre** (beast-falcon `src/attract.i`) : la plaine sans heros qui defile (camera + 2 par
   tick, comme une marche a droite ; retour au depart avant la zone 4), musique de la plaine morceau 1.
   Bandeau fixe en haut (lignes 0-96 = tout le ciel, `TITRE_BANDE`) : le ciel (fige, `fond0`), le logo
   BEAST et le menu. Menu : **difficulte** (Normal / Easy / Story = energie + 0 / 10 / 30, comme
   beast-falcon ; gauche/droite ou 1-3) ; pas de mode graphique. Bouton/Espace : fondu de la musique
   puis la partie ; Echap (relachee depuis l'arrivee) : bureau.
5. **Partie** ; Echap : abandon, ecran de titre. **Mort** : animation, puis **ecran de fin** (crane du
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
- Le bandeau du jeu (lignes 0-21, mode de ligne H) a une hauteur variable (`bandeau_h`) : 97 lignes au
  titre, avec un tampon commun aux 3 tampons d'image (`titre_bande`).
- Le ciel a 7 gris (places 1-7) + 8 ; les places 9-15 (arbres) ne servent pas dans le bandeau : elles
  prennent les **couleurs du logo** (indices 1-7 de l'original + 8), une palette par ligne (degrade de la
  copperlist `$27a58`), changee par la liste d'affichage au plus toutes les 3 lignes et jamais a cote d'un
  changement du ciel (`titre_palette`). Logo reduit a 70 % (224 x 84, centre au pixel pres), menu en blanc
  et gris (places 9-10 sur ses lignes), bordure noire.
- Changement de mode (titre / partie) : modes des lignes refaits meme si la fenetre n'a pas bouge
  (`plans_deja`) : sinon, apres une mort pres du depart, quelques images du titre gardaient la disposition du
  jeu (flash signale par le proprietaire). Apres le crane, la palette reste noire (`liste_pal0`) jusqu'a la
  premiere image du titre.
- Palette de la ligne 0 : une copie par mode (`pal0_jeu`, `pal0_titre`) : sinon une image prete de
  l'autre mode s'affichait une fois avec les mauvaises couleurs au changement.
- Pas de grand arbre, ni lune ni dirigeables pour l'instant (a ajouter dans le bandeau ?).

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
rien (`memoire insuffisante` des que le code grossissait). L'ecran du materiel est rendu au TOS et libere
apres l'intro (ecran du bureau, palette noire jusqu'a la sortie). L'intro (1,9 Mo avec les fondus) est
liberee avant le chargement de la plaine.

## Variantes (`src/var/BEAST*.cpp`)
`BEASTA` (sans intro), `BEASTM` (sans intro, bouton au titre au tick 100, coup recu au tick 150, mort
au 1er coup : titre -> partie -> crane -> titre, en boucle), `BEASTS0` (intro sans son), `BEASTMJ` (memoire
libre, `scripts/bench.sh BEASTMJ.PRG 1500`), `BEASTQ` (Echap simule au titre : retour au bureau). Options :
`-DINTRO=0`, `-DINTRO_AUTO=n`, `-DTITRE_AUTO=n`, `-DMORT_AUTO=n`, `-DECHAP_AUTO=n`, `-DMATERIEL_VBL=n`.
Calibration PhotoChrome : `PCSCAL.PRG`, `PCSCALM.PRG`.
Piege : `scripts/keytest.sh` n'arrive pas a envoyer Echap (code 1 : sans effet, meme dans la plaine) ; si
VBL_A et VBL_B sont trop proches, Hatari (accelere) finit avant l'envoi de la touche et le script reste
bloque sur la FIFO : ecarter les captures (ex. 900 et 3500). Captures de l'intro avec `HATARI_EXTRA="--borders on --crop off"`
(overscan). Incompatibles : `MACHINE=st`, `MEMSIZE=2`, `MONITOR=mono`.

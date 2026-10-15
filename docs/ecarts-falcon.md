# Ecarts d'utilisation avec beast-falcon (a aligner)

Ce que le joueur voit ou fait differemment entre `BEAST.PRG` du STE et celui du Falcon (ecrans, touches,
commandes). Le but est d'aligner les deux versions plus tard. **A tenir a jour** a chaque ecart nouveau.
Colonne "Decision" : **STE -> Falcon** = le comportement du STE est retenu, a porter sur le Falcon ;
**Falcon -> STE** = a porter sur le STE ; **propre** = ecart voulu (machine), a garder.

| Sujet | STE | Falcon | Decision |
|---|---|---|---|
| Ecran du materiel au lancement | machine, TOS, ecran, memoire, Blitter ; machine incompatible : "SORRY, THIS GAME NEEDS:" + ce qui manque, une touche, retour au bureau (`ecran_materiel`, `src/ecrans.inl`) | aucun ecran ; s'adapte sans rien dire (VGA, TT, 4 Mo, memoire rapide) ; pas de refus d'une machine incompatible | **STE -> Falcon** (choix du proprietaire, 2026-10-13) : ecran d'analyse (machine, TOS, moniteur, memoire ST/rapide, DSP, version 4 Mo ou complete) et abandon propre si la machine ne convient pas |
| Echap sur l'ecran de chargement | retour a l'ecran de titre (comme Echap en jeu) | passe a la partie (comme le bouton, `chargement.i`) | **STE -> Falcon** (choix du proprietaire, 2026-10-13) |
| Menu de l'ecran de titre | un selecteur : DIFFICULTY (gauche/droite, ou 1-3) | deux : GRAPHIC MODE (1-3) et DIFFICULTY (4-6), haut/bas pour choisir le selecteur | propre (pas de mode graphique sur STE) ; touches de la difficulte differentes (1-3 / 4-6) |
| Joypad (STE/Jaguar, port A) | non lu : joystick et clavier seulement | A = feu, B = saut, C = saut + coup de pied ; chiffres du joypad au titre | **Falcon -> STE** possible (le STE a les memes ports etendus) |
| Touche M en jeu | bascule le mur dans les forets (cache par defaut) | sans effet (mur toujours visible) | propre (economie de temps sur STE) |
| Intro : touches | bouton/Espace/Entree : passe au tableau ; Echap : passe l'intro | bouton/Espace : abrege l'ecran en cours ; Echap : passe l'intro | a verifier en detail et aligner (Entree) |
| Ecran de titre : contenu | plaine sans premier plan, grand arbre, lune et gros dirigeable fixes, ciel fige | attract mode complet (ciel qui defile, dirigeables mobiles) | propre (budget du STE) |
| Entree du puits | provisoire : ecrans de chargement de l'entree et de la sortie, retour devant le puits | le puits (descente, souterrain, porte du bas) | Falcon -> STE quand les souterrains seront portes |
| Entrees de l'arbre-maison et du chateau | on y saute | on y entre | Falcon -> STE (niveaux a porter) |
| Griffon de l'arbre (rangee `$26`, base `$6a4`) | bloque la marche a gauche, comme l'original (`$2ee64` : sous terre, base `$6a4` rangee `$26`) | absent : le heros traverse le griffon jusqu'au mur de lave (`arbre_marche`, `src/arbre.i`) | **STE -> Falcon** (bug du Falcon, signale par le proprietaire le 2026-10-14). Meme routine : base `$1c2f` rangee 0 (zone 2) bloquee aussi (`$2ee78`), fait sur STE, absent du Falcon |
| Musique de la rangee `$26` de l'arbre (griffon) | apres le bris de la boule, plus de changement de morceau aux bases `$712` / `$7b4` (original `$366a6` : `$382e8`) ; bruitage `$301` seulement si `$37eac` = 0 | la musique repasse au morceau 3 puis 2 en repartant a droite ; `$301` sans condition (`arbre_points`) | **STE -> Falcon** (signale par le proprietaire le 2026-10-14) |
| Couleurs aux points de passage des zones 2-3 | six changements avances de 32 px dans le sens de la marche (`point_t.av`, `arbre.inl`) : l'ecran de 320 px montrait des echelles dans les couleurs d'avant | aux bases de l'original (ecran de 288 px : rien a corriger) | propre (largeur du STE) |
| Numero de version | sur l'ecran de titre (V0.1) | sur l'ecran de titre (V0.3.1) | numerotations separees, a garder ainsi ? |

Comportements deja identiques (pour memoire) : Echap en jeu = abandon et ecran de titre ; Echap sur l'ecran de titre
(relachee depuis l'arrivee) = bureau ; ecran de fin (crane) : bouton/Espace relache d'abord, Echap, ou fin de la
musique ; difficulte Normal / Easy / Story (+0 / +10 / +30 d'energie) ; D = coup recu (test).

## Non porte, ni sur Falcon ni sur STE (releve le 2026-10-15)
- **Piege de sprites `sub_2c59a`** (bloc par tick, avant les gouttes `sub_2a0c8`) : table `$2c572` (base min, base
  max, rangee ; puis couleurs et donnees) : arbre, rangee `$16`, bases `$660`-`$6d0` ; souterrain du puits, rangee
  `$c`, bases `$1dc4`-`$1f24`. Il pose un sprite (x `$37b16` selon `$38308`+7, y `$3c`, `$37d30` / `$37d32` = 1),
  derriere le premier plan (`$37b46` = `$23`), et joue le bruitage `$310`. A analyser (quel objet ?) et a porter.
- **Bombe du dragon (zone 4 de la plaine)** : le proprietaire a remarque l'absence de son a l'explosion. Aucun
  bruitage dans le systeme B de l'original (`sub_29544`, ni dans les VBL) : a verifier dans l'original (FS-UAE).

## Chateau (2026-10-15)
- Points de couleurs deplaces de 32 px (13 sur 19) a cause de la largeur de l'ecran STE (`docs/chateau-ste.md`) : propre
  au STE. Les six points avances de l'arbre ont le meme defaut dans l'autre sens (`tools-py/marges_arbre.py`).
- Test de beast-falcon `-DARBRE_SCRIPT=20` (hydre) : partir avant la base `$217f` (rangee `$3e`, `-DCHATEAU_X=1888`),
  sinon le groupe des tetes de l'hydre (systeme B de la zone 7) ne se declenche pas.

## Jetpack, zone 10, fin du jeu (2026-10-15)
- Apres "Congratulations" : l'ecran de titre (beast-falcon : une nouvelle partie directement). **STE -> Falcon** (choix du
  proprietaire, 2026-10-16 : revenir a l'ecran de titre sur Falcon aussi, `ecran_felicitations` de finale.i).
- Puits : vu 16 px plus a droite (`PUITS_DEC`), la colonne 80 hors de l'ecran, au lieu de marges noires (choix du
  proprietaire, 2026-10-16) ; propre au STE (ecran de 320 px).
- Heros de la zone 10 : couleurs propres (places 5-6 en 999 et 656, `PF_HEROS_PLACES`) ; le Falcon a ses propres index
  (`pfheros8`), le STE partage les 16 couleurs avec le fond.
- Le fond du jetpack (zone 8) dans des couleurs provisoires.

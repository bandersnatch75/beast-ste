# Decisions

## 2026-10-11 : demarrage
- **Pourquoi un portage STE** (en attendant les mesures de beast-falcon sur vraie machine) :
  Hatari emule le STE au cycle pres (rasters, defilement fin materiel, Blitter, son DMA), on peut
  donc construire et verifier par capture les astuces que le Videl du Falcon ne rendait pas.
- **AGT** (Atari Game Tools, dml) comme moteur : playfields en tuiles a defilement materiel,
  sprites precompiles (EMX/EMS), "slabs", Blitter, entites, son. Depot partage
  `~/Projets/agtools` (commit a155d41 du 2026-08-10), non modifie.
- **Compilateur** : gcc 4.6.4 m68k-atari-mint (version de reference d'AGT), paquets macOS de
  Thorsten Otto, installes dans `tools/cross-mint` par `scripts/setup-tools.sh`.
- **Cible : STE 4 Mo** (choix du proprietaire) : place pour les precalculs (sprites compiles,
  versions decalees). Une variante 1 Mo reste possible plus tard (ne pas fermer la porte :
  donnees par niveau).
- **Verifie** : chaine complete (gcc + RMAC + aglib_ste) ; exemple `parallax` d'AGT et squelette
  `BEASTSTE.PRG` lances et captures sous Hatari (STE, EmuTOS 256 Ko).

## 2026-10-12 : ennemis et combat de la plaine (a valider par le proprietaire)
- Objets (heros compris) dessines par le **Blitter, decales au dessin** : pas de versions decalees
  (memoire : 4 Mo ; le heros pre-decale prenait 349 Ko). Transferts courts en mode HOG (une ligne,
  4 plans, masque de fin) pour ne pas retarder la liste d'affichage. Voir `docs/ennemis-ste.md`.
- Logique portee de beast-falcon en C++ (`src/jeu.inl`), tick de 50 Hz, valeurs de l'original.
- Couleurs des objets : la plus proche parmi les places stables de chaque zone de palette.

## A decider (prochaine etape : prototype de la plaine)
- Parallaxe de la plaine sur STE : l'original a ~11 bandes. Pistes : premier plan en playfield
  AGT a defilement materiel ; ciel et bandes lointaines par changements de palette en cours de
  trame (Timer B) et/ou bandes redessinees ; combien de bandes vraiment animees a 50 Hz ?
- Cadence visee (25 img/s comme l'original, ou 50 ?) : a mesurer sur le prototype.
- Point de comparaison : la version ST officielle de 1990.
- 2026-10-13 (plaine) : pas de lune ni de dirigeables (budget, palette du ciel pleine ; a mettre sur l'ecran titre),
  pas d'arbre mort (trop couteux), pas de mode Performance pour le moment (2 VBL deja difficiles a tenir).

## 2026-10-13 : ecrans du jeu complet (BEASTSTE.PRG, a valider par le proprietaire)
- Ecran du materiel avant l'intro (machine, TOS, ecran, memoire, Blitter ; message et retour au bureau si
  incompatible : STF, monochrome, moins de 4 Mo).
- Intro en **PhotoChrome** (affichage de dml repris d'AGT dans `src/pcs.s`, 416 x 226, ~52 couleurs par
  ligne ; notre convertisseur : l'outil `pcs` d'AGT n'a pas de profil 416 px) ; musique pendant l'affichage.
- Ecran de titre (choix du proprietaire) : **plaine animee** comme beast-falcon, logo et menu dans un
  bandeau fixe de 97 lignes (le ciel fige) ; menu : la **difficulte de beast-falcon** (Normal / Easy / Story,
  energie + 0 / 10 / 30 ; choix du proprietaire pour "le nombre de vies") ; pas d'option graphique.
- Fin de partie : crane (16 couleurs) et musique de fin, lus a la mort (memoire).
- Musique de l'intro : 6258 Hz mixee en temps reel (comme la plaine) ; pas de musique pre-calculee
  (~1 Mo de disque, refuse par le proprietaire) : la qualite lui convient depuis le rattrapage des ticks.

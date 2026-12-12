# Tests sur vrai materiel (a faire ; Hatari ne garantit pas tout)

## Fond des souterrains decale (retour du 2026-12-01 ; kit du 2026-12-12)
Beta-testeur, vrai STE 4 Mo, TOS 1.62 : dans les souterrains, le fond est decale entre les plans et scintille ; rien
sous Hatari. Le fond est recalcule en 15 versions decalees au Blitter a l'entree (`fond_versions`, src/lzm.s). Trois
programmes pour trouver le coupable (dans le meme dossier que BEASTSTE.PRG et ses donnees) :
- **FVTEST.PRG** : calcule les versions du fond au Blitter (3 passes) puis au 68000 (1 passe) sur un motif au hasard
  et compte les mots faux (~1 minute). Sous Hatari : 0 partout, "RESULT: OK". Photographier l'ecran ; a faire sur le
  STE et sur le Mega STE (8 MHz, puis 16 MHz avec le cache si possible).
- **BEASTFC.PRG** / **BEAST2FC.PRG** : BEASTSTE / BEAST2P avec les versions du fond calculees par le 68000 (~3,3 s
  de plus a l'entree d'un souterrain). Sous Hatari : images identiques au pixel a celles du Blitter. Entrer dans
  l'arbre avec BEASTSTE.PRG puis avec BEASTFC.PRG : si le fond est juste avec BEASTFC seulement, c'est le Blitter
  (ou son reglage) ; s'il est faux avec les deux, la cause est ailleurs (affichage, pas le calcul).

## INSTALL.PRG (le joueur apporte ses disques, docs/byod-ste.md)
Dans un dossier du kit, sans les fichiers de donnees : `BEASTSTE.PRG`, `INSTALL.PRG`, les disques (`DISK1.IPF`, `DISK2.IPF` ou `INIT`,
`DISK.1`, `DISK.2`).
- **Memoire** : ligne `Memory:` au depart. Le programme refuse sous 3 525 Ko libres (seuil mesure sous Hatari) ; avec AHDI 6.06 et un
  STE de 4 Mo, passe-t-il ? (TOS 1.62 sans rien d'autre : 3 689 Ko.) Sinon noter la memoire libre : c'est la marge qui decide s'il faut
  alleger la conversion.
- **Duree** sur le vrai STE, avec son vrai disque (Hatari : ~30 min sans le temps du disque, 47 min sur image FAT en IDE emule, 16 min sur Mega STE ; disquette non prevue) : relever
  le temps total, et tout blocage ou erreur de disque en cours de route.
- **Mega STE** : 16 MHz et cache pendant l'installation, 36 fichiers justes sous Hatari. Le jeu a echoue a 16 MHz sur vrai Mega STE
  (2026-10-30, `MSTE16`), pour une autre raison sans doute (affichage) : ici, verifier que la conversion arrive au bout et que le disque
  se comporte ; le refus d'une somme fausse (message "not the expected ones") serait le signe d'un probleme de cache.
- **Interruption** : Esc pendant la conversion (dossier `BEASTTMP` retire, rien d'ecrit a cote du jeu ; pas essaye sous Hatari) ;
  extinction en pleine conversion puis relance (`BEASTTMP` restant : l'installation repart-elle ?).
- **Intro** : Psygnosis, Reflections et le titre, desormais sans tramage (couleurs exactes), stables et sans parasite.
- **Resultat** : le jeu complet depuis ces fichiers, chargement un peu plus long qu'avec le kit normal (~4 % de donnees en plus) ?
- **Chemins et noms sur le vrai TOS** (`install_fat.sh` ne couvre qu'EmuTOS) : pendant la conversion, un dossier `BEASTTMP` contenant `S...BIN`, `T...BIN` ; a la fin, les 36 fichiers a cote du jeu
  (le `Frename` d'un dossier a l'autre, sous TOS 1.62), `BEASTTMP` retire. Message "cannot move" ou "cannot read back" : noter le contenu de `BEASTTMP`, il reste expres.
- **Disque FAT16 grand** et carte memoire : place libre affichee correctement (test de 24 Mo, clusters).

## Ecrans du jeu complet (BEASTSTE.PRG, docs/ecrans-ste.md)
- **PhotoChrome (intro)** : bordures haute, gauche et droite ouvertes (module de dml, code au cycle pres),
  sur STE et Mega STE (routine a part pour le Mega STE : un nop de moins avant le depart du Blitter, `pc6_timera_mste` ;
  sous Hatari, sans elle, l'intro du Mega STE etait brouillee). Image stable, pas de lignes decalees, y compris pendant
  les fondus et avec la musique.
- **Positions des changements de couleur** : table mesuree sous Hatari (x = 5 + 8c...). Sur vraie machine,
  une difference d'un cycle se verrait en fines colonnes de mauvaise couleur au bord des segments :
  photographier l'ecran ; sinon refaire la table avec PCSCAL.PRG (capture ou photo).
- Bord gauche (x < 8) : la couleur 0 y est noire ; verifier qu'il n'y a pas de parasites.
- Clavier et joystick pendant l'intro (scrutation de l'ACIA) : bouton, Espace, Entree, Echap.
- **Lecture des fichiers a la mort** (CRANE.BIN, SONFIN.BIN/.COR, sous AGT) : sur disquette et disque dur.
- Ecran du materiel : TOS 1.62 / 2.06 (version, annee), Mega STE, STF (message), moniteur monochrome
  (message en haute resolution, texte du TOS : brouille sous Hatari, a voir sur vraie machine), 1 / 2 Mo (message),
  retour au bureau dans la bonne resolution ; bureau en basse resolution (40 colonnes : bloc de 38).
- **Falcon030 refuse, retour au bureau** (2026-10-24, `bureau_noter` / `bureau_rendre`, src/ecrans.inl) : sur le vrai
  Falcon (TOS 4.04), message "AN ATARI STE OR MEGA STE", puis une touche : 2 bombes au retour au bureau (AGT avait
  passe l'ecran en moyenne resolution ST, le GEM revenait dans un mode qui n'etait plus le sien). Maintenant le mode du
  bureau (VsetMode, ecran, palettes ST et Falcon) est note avant AGT et remis. A verifier : bureau intact, sans bombe,
  dans ses couleurs, en RGB et en VGA, avec un bureau en mode Falcon (16 ou 256 couleurs, chemin VsetRGB : Hatari
  impose un bureau compatible ST avec `--auto`, non teste) et en mode compatible ST ; idem sur STE refuse (1 Mo,
  monochrome) : bureau dans sa resolution d'origine (avant : moyenne resolution, couleurs 1-3 noires).
- **Fin du jeu, retour au bureau** (2026-10-28, Echap sur l'ecran de titre ; aussi un echec au chargement) : meme
  `bureau_rendre` (avant : le bureau revenait en moyenne resolution, dans la geometrie de la basse, deux couleurs ;
  corrige sous Hatari, EmuTOS et TOS 1.62 : `BEASTQ.PRG`). A verifier sur STE et Mega STE : bureau en basse
  resolution, dans ses couleurs, sans bombe.
- **Ecran de chargement** (`BEASTL.PRG`, ou BEASTSTE.PRG : bouton sur l'ecran de titre) : passage en moyenne
  resolution a la ligne 175 et retour en basse a la ligne 192 (sous Hatari, effet des la ligne precedente ; sur vrai
  STE, a confirmer : la queue des f, g, y doit etre entiere sur la ligne 190) (ecriture de `$ff8260` par la liste, dans la bordure
  droite, des que le compteur d'adresse video atteint la ligne) : texte net, sans ligne decalee ni parasite au bord
  gauche, image du dessus intacte ; partie qui suit en basse resolution partout ; STE et Mega STE.
- **Chargements pendant les ecrans** (`docs/fichiers-ste.md`) : texte de l'ecran de chargement qui defile pendant la
  lecture du disque (interruption VBL pendant les Fread du GEMDOS : disque dur ACSI / carte SD, disquette ; pas
  d'a-coup ni de lecture ratee) ; duree de l'entree dans l'arbre (CHARBRE, puis SOUTERR6.BIN : 565 Ko lus, 3,4 s de
  decompression + 0,65 s de fond sous Hatari) en passant l'ecran tout de suite (bouton) : temps sur l'image figee ;
  chateau -> jetpack (sans ecran : noir de ~7,4 s sous Hatari) ; premier chargement apres l'intro. Fond recalcule au
  Blitter (`fond_versions`) : decor des souterrains et de la plaine sans colonnes fausses (Mega STE : cache 16 MHz).
- **Mega STE, retour du 2026-10-30** (beta-testeur, vrai Mega STE, TOS 2.06, 4 Mo, V0.5 a 16 MHz) : intro PhotoChrome
  brouillee (lignes verticales de pixels aleatoires, images decalees) ; ecran de titre qui ne fait que descendre ;
  texte de l'ecran de chargement qui clignote ; partie avec le son, jouable, mais image illisible (clignote,
  saccade). (Le bandeau fixe du haut de l'ecran de titre est voulu.) Selon le testeur, le Blitter du Mega STE prend
  un cycle de plus par blit (4 au lieu de 3) : notre `nop` de moins, cale sous Hatari, ne compense sans doute pas un
  retard qui s'accumule sur les 3 palettes de 14 mots de chaque ligne. Fait : partie a 8 MHz par defaut
  (`MSTE16` = 0). A faire : verifier la partie a 8 MHz sur le Mega STE, puis recaler l'intro (routine STE ?
  `PCSCAL.PRG` sur le vrai Mega STE).
- **Mega STE a 16 MHz** (`-DMSTE16=1` depuis le 2026-10-30, `liste_mste`, docs/mesures-niveaux.md) : le jeu passe le Mega STE a 16 MHz avec le cache.
  Pas de traits ni de lignes coupees aux changements de couleur (ciel de la plaine, bas de l'ecran : mur, herbe ;
  souterrains ; texte des ecrans de chargement) ; sinon ajuster `LISTE_DELAI_MSTE` (src/liste.s : 36 a 50 sous Hatari,
  plage etroite) ou revenir a 8 MHz (`-DMSTE16=0`). Intro PhotoChrome (repassee a 8 MHz) intacte. Fluidite (25 img/s
  presque partout sous Hatari).
- **Memoire libre** (`BEASTMJ.PRG`, message a l'ecran, une touche pour continuer) : taille du tas (toute la memoire
  libre) et marge quand la plaine est chargee. Sous Hatari (EmuTOS 256 Ko, 4 Mo) : tas 3 698 120, marge 64 Ko ; les
  souterrains prennent ~32 Ko de moins que la plaine. A relever sur un STE de 4 Mo avec TOS 1.62 / 2.06, avec et sans
  accessoires et pilote de disque dur : marge negative = la plaine ne se recharge pas en sortant d'un souterrain
  (message "memoire insuffisante"). Decide de la passe d'optimisation de la memoire (apres le chateau).
- **A-coup de l'ecran de chargement (retour du 2026-11-01)** : vrai STE (disque dur, AHDI 6.06) : l'image saute une fois
  au milieu du chargement, et a l'entree d'un souterrain. Hypothese : pendant la lecture, notre VBL arrive en retard ou
  saute ; le materiel recharge alors le compteur video depuis l'adresse de base, qui restait celle d'AGT (autre tampon).
  `liste_vbl` (src/liste.s) ecrit desormais aussi l'adresse de base ($ff8201/03/0d) ; images identiques sous Hatari.
  A verifier : plus d'a-coup ; la musique a-t-elle un accroc au meme moment (VBL bloquee par le pilote) ?
- **Joypad, bouton A (retour du 2026-10-31)** : beta-testeur sur vrai STE (4 Mo, TOS 1.62, AHDI 6.06, V0.5) : intro
  PhotoChrome correcte, mais le bouton A du joypad Jaguar sans effet. Meme defaut que sur le vrai Falcon (2026-10-24) :
  la ligne 0 lisait les directions avant les boutons ($ff9200) ; desormais les boutons d'abord, comme les lignes 1-3
  (`pad_lire`, src/joypad.h). Hatari ne montrait pas le defaut : a verifier sur le vrai STE (A = feu en partie, A au titre).
- **Joypad STE / Jaguar (port A)** (2026-10-17, `src/joypad.h`) : sur un STE / Mega STE avec un joypad Jaguar (ou
  STE) dans le port A : directions, A = feu (coups de poing, ecrans), B = saut, C = saut puis coup de pied, touches
  1-3 au titre ; sans joypad branche : aucune commande fantome ; pas de trait de couleur pendant l'intro PhotoChrome
  (le joypad y est lu sans masquer les interruptions).

# Shadow of the Beast -> Atari STE (AGT)

Portage personnel (non distribue) de Shadow of the Beast (Amiga, Psygnosis/Reflections 1989)
vers l'Atari STE, avec AGT (Atari Game Tools, dml), teste sous Hatari sur macOS. Projet frere de
`~/Projets/beast-falcon` (Falcon030, assembleur) : on y reprend la connaissance du jeu (analyse,
donnees, outils Python), pas le moteur. Le proprietaire apprend Claude Code a travers ces
projets : expliquer les choix, en francais.

Pourquoi le STE : machine moins puissante, mais emulee au cycle pres par Hatari (rasters,
defilement materiel, Blitter, son DMA) : les astuces de programmation se verifient par capture,
ce qui etait impossible avec le Videl du Falcon.

## Commandes
- `make` : compile `src/beast.cpp` (+ `PROJECT_SRC_LIST`) avec AGT -> `build/src/beast.prg`,
  copie dans `emu/hd/BEAST.PRG` (`emu/hd` = disque C: de Hatari).
- `scripts/setup-tools.sh` : reinstalle AGT (`~/Projets/agtools`), le compilateur
  (`tools/cross-mint`) et EmuTOS 256 Ko (`emu/rom/emutos.img`).
- `scripts/run.sh [PROG.PRG]` : Hatari en fenetre ; `JOYPAD=1` : joystick 1 au clavier.
- `scripts/shot.sh [PROG.PRG] [VBL] [out.png]` : capture sans fenetre apres N VBL (`shots/`).
  **Toujours l'utiliser pour verifier un changement visuel**, puis lire le PNG. EmuTOS demarre
  en ~200 VBL ; un programme AGT qui charge des donnees peut demander bien plus (demo parallax :
  ~4000 VBL, emulation au cycle pres).
- `scripts/keytest.sh PROG.PRG CODE [VBL_A] [VBL_B]` : capture A, puis (des que A existe, donc
  synchronise sur le temps emule) appui de la touche (code ST decimal : 57 Espace, 77 droite,
  75 gauche ; `DUREE=s`, vide = tenue), capture B. Temoin : une touche sans effet (30 = A).
- `NOMAKE=1` devant un script : ne pas recompiler (programme deja dans `emu/hd`).

## Outils
- AGT : `~/Projets/agtools` (depot bitbucket.org/d_m_l/agtools, partage, ne pas y modifier de
  fichiers : contourner dans notre Makefile). Wiki : bitbucket.org/d_m_l/agtools/wiki.
  Exemples utiles : `examples/parallax` (plaine facon Beast !), `map16x16x2layer`, `sprtest`,
  `demos/` ; tutoriel `tutorials/tutor1`. Outils hote dans `bin/Darwin/x86_64` (rmac, agtcut,
  pcs...) : x86_64, sous Rosetta 2.
- Compilateur : gcc 4.6.4 + binutils 2.30 m68k-atari-mint (paquets macOS de Thorsten Otto,
  tho-otto.de/crossmint.php), en-tetes MiNTLib + fdlibm ; edition de liens minimale d'AGT
  (`LINK_MINIMAL`, sans MiNTLib). Le Makefile force `TOOLCHAIN_PREFIX` en chemin absolu (GNU
  Make 3.81 de macOS ne suit pas un `PATH` exporte pour les commandes simples).
- Assembleur : RMAC (fourni par AGT) pour les `.s` ; C++ (`-std=c++0x`, sans exceptions ni RTTI).
- Emulateur : `/Applications/Hatari.app` (2.6.1). `scripts/hatari-common.sh` : STE 8 MHz, 4 Mo,
  RGB PAL 50 Hz, Blitter, `--compatible on --cpu-exact on`, EmuTOS 1.4 FR 256 Ko ;
  `MEMSIZE=n`, `MACHINE=st`, `HATARI_EXTRA`.
- Piege AGT : les scripts de donnees (`assets_*.sh`) testent mal `AGTROOT` vide : l'exporter
  (le Makefile le fait).

## Reprise de beast-falcon (lecture seule)
- Analyse de l'original : `~/Projets/beast-falcon/docs/analyse-chargement.md` (formats, routines,
  cartes memoire, valeurs du jeu) et les autres `docs/` (son, prototype-plaine...).
- Donnees extraites : `~/Projets/beast-falcon/assets/extracted/` ; outils Python
  `~/Projets/beast-falcon/tools-py/` (extraction, planar, etat, son...), venv `tools/venv`.
- Original dans FS-UAE : `~/Projets/beast-falcon/scripts/amiga.sh`.

## Arborescence
- `src/` : sources du jeu (C++ et RMAC) ; `scripts/` : lancement, captures, outils ;
  `docs/` : decisions (`docs/decisions.md`), mesures ; `emu/hd` : disque C: ;
  `tools/`, `emu/rom/`, `build/`, `cache/`, `shots/` : ignores par git.
- Jamais de donnees de l'original dans le depot.

## Decisions (detail et dates : `docs/decisions.md`)
1. **Machine de reference : STE, 4 Mo**, 8 MHz, RGB PAL 50 Hz.
2. **Moteur : AGT** (C++ + RMAC), garde tel quel dans un depot partage.
3. **Logique a 50 Hz fixe** (un tick par VBL, valeurs de l'original telles quelles, comme
   beast-falcon) ; rendu separe de la logique.
4. Methode de l'atari-port-kit (`~/Projets/atari-port-kit/FRAMEWORK.md`) : prototype mesure du
   pire ecran avant de choisir, verification par capture, le proprietaire teste avant chaque
   commit, tests sur vrai materiel notes au fil de l'eau (`docs/tests-materiel.md`, a creer).

## Conventions
- Commentaires du code en francais, sans accents.
- Ecran STE : basse resolution 320x200, 16 couleurs (4 plans entrelaces), palette 12 bits
  (4096 couleurs) ; AGT gere ecrans, defilement materiel (`$ff8265` / `$ff820f`), VBL et clavier.

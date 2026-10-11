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
  `BEAST.PRG` lances et captures sous Hatari (STE, EmuTOS 256 Ko).

## A decider (prochaine etape : prototype de la plaine)
- Parallaxe de la plaine sur STE : l'original a ~11 bandes. Pistes : premier plan en playfield
  AGT a defilement materiel ; ciel et bandes lointaines par changements de palette en cours de
  trame (Timer B) et/ou bandes redessinees ; combien de bandes vraiment animees a 50 Hz ?
- Cadence visee (25 img/s comme l'original, ou 50 ?) : a mesurer sur le prototype.
- Point de comparaison : la version ST officielle de 1990.

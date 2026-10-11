# Options Hatari communes : STE 8 MHz, 4 Mo, moniteur RGB (PAL 50 Hz), Blitter, EmuTOS 1.4 FR
# (256 Ko, taille d'une ROM de STE), le dossier emu/hd vu comme le disque C:.
# Emulation au cycle pres (--compatible, --cpu-exact) : c'est tout l'interet du STE sous Hatari
# (rasters, defilement materiel, Blitter rendus fidelement).
# MEMSIZE=n : memoire en Mo (defaut 4) ; MACHINE=st : ST (sans defilement fin ni Blitter) ;
# HATARI_EXTRA : options de plus.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HATARI="${HATARI:-/Applications/Hatari.app/Contents/MacOS/Hatari}"
HATARI_OPTS=(
  --machine "${MACHINE:-ste}" --cpulevel 0 --cpuclock 8 --compatible on --cpu-exact on
  --memsize "${MEMSIZE:-4}" --monitor "${MONITOR:-rgb}" --blitter on
  --tos "$ROOT/emu/rom/emutos.img"
  --harddrive "${HD:-$ROOT/emu/hd}" --gemdos-drive C
  --confirm-quit off --statusbar off --drive-led off --crop on --borders off
)
HATARI_OPTS+=(${HATARI_EXTRA})

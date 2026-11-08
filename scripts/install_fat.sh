#!/bin/bash
# Essai de INSTALL.PRG sur une vraie image de disque FAT16, avec le systeme de fichiers du cote Atari (EmuTOS sur disque dur emule) :
# le disque GEMDOS de Hatari (install_test.sh) passe par le systeme de fichiers du Mac et cache les erreurs de chemin et de Frename.
# Usage : scripts/install_fat.sh [CAS]   VBLS=n : duree maximale ; MEMSIZE : comme les autres scripts ; BEAST_IPF : dossier des IPF.
#   whd (defaut), ipf : fichiers de l'image compares au modele (tools-py/verif_install.py), dossier de travail retire ;
#   none : pas de disques, message ; corrupt : un octet change dans DISK.2, refuse, dossier de travail retire ;
#   frename : un dossier porte le nom de JETPACK.BIN, Frename refuse ;
#   relire : relecture d'un etat refusee (-DCI_ESSAI_RELIRE) ; disque : relecture d'une image d'IPF refusee (-DCI_ESSAI_DISQUE) ;
#   ces deux-la et frename : message d'arret, dossier BEASTTMP garde.
# Image et journal : shots/install_fat/CAS/ (d.cdr, log).
source "$(dirname "$0")/hatari-common.sh"
CAS="${1:-whd}"
F="${BEAST_FALCON:-$HOME/Projets/beast-falcon}"; PY="$F/tools/venv/bin/python"; W="$F/orig/ShadowOfTheBeastNTSC"
make -C "$ROOT" -s build/INSTALA.PRG </dev/null 2>&1 | grep -i "error"
D="$ROOT/shots/install_fat/$CAS"; rm -rf "$D"; mkdir -p "$D"
hdiutil create -quiet -size 64m -type UDTO -layout MBRSPUD -fs "MS-DOS FAT16" -volname BEASTFAT "$D/d.cdr" || exit 1
M=$(hdiutil attach -nobrowse "$D/d.cdr" | tail -1 | cut -f3)
mkdir "$M/AUTO"
OPT=""; case "$CAS" in relire) OPT="-DCI_ESSAI_RELIRE" ;; disque) OPT="-DCI_ESSAI_DISQUE" ;; esac
"$F/tools/bin/vasmm68k_mot" -m68000 -nowarn=2048 -Ftos -nosym -quiet -DINSTALL_AUTO $OPT -I"$ROOT/src/install" -I"$ROOT/build/data" -I"$F/build/data" \
  -o "$M/AUTO/INSTALL.PRG" "$ROOT/src/install/install.s" >/dev/null 2>&1 || { hdiutil detach -quiet "$M"; exit 1; }
case "$CAS" in
  none) ;;
  ipf|disque) cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$M/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$M/DISK2.IPF" ;;
  *) cp "$W/Init" "$M/INIT"; cp "$W/Disk.1" "$M/DISK.1"; cp "$W/Disk.2" "$M/DISK.2" ;;
esac
[ "$CAS" = frename ] && mkdir "$M/JETPACK.BIN"
[ "$CAS" = corrupt ] && printf '\xa5' | dd of="$M/DISK.2" bs=1 seek=300000 conv=notrunc 2>/dev/null
hdiutil detach -quiet "$M"
# (fin du programme : son 2e MESURE sur la console ; QUIT.FLG n'est pas visible d'ici)
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" --machine "${MACHINE:-ste}" --cpulevel 0 --cpuclock 8 --compatible on --cpu-exact on \
  --memsize "${MEMSIZE:-4}" --monitor rgb --blitter on --tos "$ROOT/emu/rom/emutos.img" --ide-master "$D/d.cdr" --gemdos-drive skip \
  --confirm-quit off --statusbar off --drive-led off --sound off --fast-forward on --conout 2 --run-vbls "${VBLS:-400000}" </dev/null > "$D/log" 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null && [ "$(LC_ALL=C grep -ac MESURE "$D/log")" -lt 2 ]; do perl -e 'select(undef,undef,undef,0.5)'; done
perl -e 'select(undef,undef,undef,3)'   # (le temps de la fin des ecritures)
kill $PID 2>/dev/null; wait $PID 2>/dev/null
tr '\r' '\n' < "$D/log" | LC_ALL=C sed 's/\x1b[A-Za-z]//g' | LC_ALL=C grep -a "[A-Za-z]" | LC_ALL=C grep -av "Reading state\|Converting\|INFO\|WARN\|ERROR\|natfeat\|NF_\|unit \|hda:" | tail -${LOG_N:-14}
M=$(hdiutil attach -nobrowse "$D/d.cdr" | tail -1 | cut -f3)
echo "--- le disque : $(cd "$M"; ls | grep -v '^\._' | tr '\n' ' ')"
mkdir "$D/f"; ( cd "$M"; for n in *; do [ -f "$n" ] && cp "$n" "$D/f/"; done )
TMP=0; [ -d "$M/BEASTTMP" ] && { TMP=1; echo "dossier de travail : $(cd "$M/BEASTTMP"; ls | grep -v '^\._' | tr '\n' ' ')"; }
hdiutil detach -quiet "$M"
case "$CAS" in
  none) LC_ALL=C grep -aq "disks are not here" "$D/log" && echo "message : OK" || { echo ECHEC; exit 1; }; exit 0 ;;
  corrupt) n=$(ls "$D/f"/*.PCS "$D/f"/CH*.BIN 2>/dev/null | wc -l); [ "$n" -eq 0 ] && [ $TMP -eq 0 ] && LC_ALL=C grep -aq "not the" "$D/log" && echo "refuse, dossier retire, rien ecrit : OK" || { echo "ECHEC corrupt : $n fichiers"; exit 1; }; exit 0 ;;
  frename|relire|disque)
    case "$CAS" in frename) T="cannot move" ;; *) T="cannot read back" ;; esac
    LC_ALL=C grep -aq "$T" "$D/log" && [ $TMP -eq 1 ] && echo "$CAS : arret avec message, dossier garde : OK" || { echo "ECHEC $CAS"; exit 1; }; exit 0 ;;
esac
[ $TMP -eq 0 ] || { echo "ECHEC : dossier de travail reste"; exit 1; }
"$PY" "$ROOT/tools-py/recette_ste.py" refs "$ROOT/build/byod/refs" >/dev/null 2>&1
T2=$(mktemp -d); BEAST_TABLEAU=/inexistant "$PY" "$ROOT/tools-py/make_intro.py" "$T2" tableau >/dev/null 2>&1; n_t=$(ls "$ROOT/build/byod/refs" | wc -l); cp "$T2/TABLEAU.PCS" "$ROOT/build/byod/refs/$(printf 'R%03d.BIN' $((n_t-1)))"; rm -rf "$T2"
"$PY" "$ROOT/tools-py/verif_install.py" "$D/f"

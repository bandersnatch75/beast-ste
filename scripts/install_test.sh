#!/bin/bash
# Essai de INSTALL.PRG (src/install/install.s, docs/byod-ste.md) sous Hatari STE : un dossier comme chez le joueur (le jeu, INSTALL,
# les disques) -> ses fichiers compares au modele (tools-py/verif_install.py), le jeu lance avec.
# Usage : scripts/install_test.sh CAS   (whd, bmp : avec PAINTING.BMP, badbmp, again, ipf, pal, ipfpal, corrupt, none)
#   MEMSIZE, TOS (162...) : comme les autres scripts ; BEAST_IPF, BEAST_IPF_PAL, BEAST_PAL : dossiers des sources.
source "$(dirname "$0")/hatari-common.sh"
CAS="${1:-whd}"
F="${BEAST_FALCON:-$HOME/Projets/beast-falcon}"; PY="$F/tools/venv/bin/python"
make -C "$ROOT" -s build/INSTALA.PRG emu/hd/BEASTSTE.PRG </dev/null 2>&1 | grep -i "error" ; HDI="${DOSSIER:-$ROOT/shots/install}"; rm -rf "$HDI"; mkdir -p "$HDI"
cp "$ROOT/build/INSTALA.PRG" "$HDI/INSTALL.PRG"
[ -n "$RESERVE" ] && { "$F/tools/bin/vasmm68k_mot" -m68000 -nowarn=2048 -Ftos -nosym -quiet -DINSTALL_AUTO -DCI_RESERVE=$RESERVE -DCI_NEED_MEM=0 -I"$ROOT/src/install" -I"$ROOT/build/data" -I"$F/build/data" -o "$HDI/INSTALL.PRG" "$ROOT/src/install/install.s" || exit 1; }; cp "$ROOT/emu/hd/BEASTSTE.PRG" "$ROOT/emu/hd/BEASTM.PRG" "$HDI/"
W="$F/orig/ShadowOfTheBeastNTSC"; TOL=""
case "$CAS" in
  ipf) cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$HDI/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$HDI/DISK2.IPF" ;;
  pal) cp "$BEAST_PAL/Init" "$HDI/INIT"; cp "$BEAST_PAL/Disk.1" "$HDI/DISK.1"; cp "$BEAST_PAL/Disk.2" "$HDI/DISK.2"; TOL="SONPLAIN.BIN SONJET.BIN" ;;
  ipfpal) cp "$BEAST_IPF_PAL/ShadowOfTheBeast_Disk1.ipf" "$HDI/DISK1.IPF"; cp "$BEAST_IPF_PAL/ShadowOfTheBeast_Disk2.ipf" "$HDI/DISK2.IPF"; TOL="SONPLAIN.BIN SONJET.BIN" ;;
  none) ;;
  *) cp "$W/Init" "$HDI/INIT"; cp "$W/Disk.1" "$HDI/DISK.1"; cp "$W/Disk.2" "$HDI/DISK.2" ;;
esac
case "$CAS" in
  corrupt) printf '\xa5' | dd of="$HDI/DISK.2" bs=1 seek=300000 conv=notrunc 2>/dev/null ;;
  again) echo ancien > "$HDI/PLAINM8.BIN" ;;
  badbmp) head -c 1000 /dev/zero > "$HDI/PAINTING.BMP" ;;
  bmp) "$PY" -c "
import sys; sys.path.insert(0,'$F/tools-py'); import painting; open('$HDI/PAINTING.BMP','wb').write(painting.bmp(painting.example('$F/assets/intro/tableau.png')))" </dev/null ;;
esac
HD="$HDI"; source "$(dirname "$0")/hatari-common.sh"
T=$(mktemp -d)
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on --conout 2 \
  --run-vbls "${VBLS:-4000000}" --auto "C:\\INSTALL.PRG" </dev/null > "$T/log" 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null && [ ! -e "$HDI/QUIT.FLG" ]; do perl -e 'select(undef,undef,undef,0.5)'; done
kill $PID 2>/dev/null; wait $PID 2>/dev/null; rm -f "$HDI/QUIT.FLG"; cp "$T/log" "$HDI/hatari.log"
tr '\r' '\n' < "$T/log" | LC_ALL=C sed 's/\x1b[A-Za-z]//g' | LC_ALL=C grep -av "Reading state\|Converting\|^WARN\|^$" | tail -${LOG_N:-14}; rm -rf "$T"
echo "--- $CAS : dossier : $(cd "$HDI"; ls | wc -l) fichiers"; [ -d "$HDI/BEASTTMP" ] && echo "dossier de travail reste !"
case "$CAS" in
  none) exit 0 ;;
  corrupt) n=$(ls "$HDI"/*.PCS "$HDI"/CH*.BIN 2>/dev/null | wc -l); [ "$n" -eq 0 ] && [ ! -d "$HDI/BEASTTMP" ] && echo "refuse, rien ecrit : OK" || echo "ECHEC : $n fichiers"; exit 0 ;;
esac
"$PY" "$ROOT/tools-py/recette_ste.py" refs "$ROOT/build/byod/refs" >/dev/null 2>&1
if [ "$CAS" != bmp ]; then T2=$(mktemp -d); BEAST_TABLEAU=/inexistant "$PY" "$ROOT/tools-py/make_intro.py" "$T2" tableau >/dev/null 2>&1; n_t=$(ls "$ROOT/build/byod/refs" | wc -l); cp "$T2/TABLEAU.PCS" "$ROOT/build/byod/refs/$(printf 'R%03d.BIN' $((n_t-1)))"; rm -rf "$T2"; fi
"$PY" "$ROOT/tools-py/verif_install.py" "$HDI" $TOL

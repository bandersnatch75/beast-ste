#!/bin/bash
# Essai du convertisseur 68000 (src/install, docs/byod-ste.md) sous Hatari STE : les disques du joueur dans un dossier C: a part
# (shots/conv) -> compares au bit pres avec le modele Python (tools-py/disques.py).
# Usage : scripts/conv_test.sh [whd|ipf|pal|ipfpal]   BEAST_IPF, BEAST_IPF_PAL, BEAST_PAL : dossiers des sources.
source "$(dirname "$0")/hatari-common.sh"
CAS="${1:-whd}"
F="${BEAST_FALCON:-$HOME/Projets/beast-falcon}"; PY="$F/tools/venv/bin/python"
make -C "$ROOT" -s build/CONVT.PRG </dev/null || exit 1
C="$ROOT/shots/conv"; rm -rf "$C"; mkdir -p "$C"; cp "$ROOT/build/CONVT.PRG" "$C/"
W="$F/orig/ShadowOfTheBeastNTSC"; REFS="$F/shots/static"
case "$CAS" in
  whd) cp "$W/Init" "$C/INIT"; cp "$W/Disk.1" "$C/DISK.1"; cp "$W/Disk.2" "$C/DISK.2" ;;
  ipf) cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$C/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$C/DISK2.IPF" ;;
  pal) cp "$BEAST_PAL/Init" "$C/INIT"; cp "$BEAST_PAL/Disk.1" "$C/DISK.1"; cp "$BEAST_PAL/Disk.2" "$C/DISK.2"; REFS="$F/shots/static_pal" ;;
  ipfpal) cp "$BEAST_IPF_PAL/ShadowOfTheBeast_Disk1.ipf" "$C/DISK1.IPF"; cp "$BEAST_IPF_PAL/ShadowOfTheBeast_Disk2.ipf" "$C/DISK2.IPF"; REFS="$F/shots/static_pal" ;;
esac
HD="$C"; source "$(dirname "$0")/hatari-common.sh"
T=$(mktemp -d)
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on --conout 2 \
  --run-vbls "${VBLS:-2000000}" --auto "C:\\CONVT.PRG" </dev/null > "$T/log" 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null && [ ! -e "$C/QUIT.FLG" ]; do perl -e 'select(undef,undef,undef,0.5)'; done
kill $PID 2>/dev/null; wait $PID 2>/dev/null
tr -d "\r" < "$T/log" | LC_ALL=C grep -a "MEM \|R 0\|LIBRE\|CONVT\|memory\|cannot\|not the\|neither\|BOMB\|xception\|rror" | tail -${LOG_N:-5}; cp "$T/log" "$C/hatari.log"; rm -rf "$T"
ok=0; bad=0; i=0
for s in $("$PY" -c "import json; print(' '.join(sorted(json.load(open('$F/tools-py/state_loads.json')))))"); do
  f="$C/CONV/S$(printf %02d $i).BIN"; r="$REFS/$s.bin"; [ -e "${REFS}_colours/$s.bin" ] && r="${REFS}_colours/$s.bin"
  head -c 524288 "$r" > "$C/ref.tmp"
  if [ -e "$f" ] && cmp -s "$f" "$C/ref.tmp"; then ok=$((ok+1)); else bad=$((bad+1)); echo "$s: DIFFERENT"; fi
  i=$((i+1))
done
rm -f "$C/ref.tmp"; echo "$CAS : $ok etats identiques, $bad differents"
REFS_R="$ROOT/build/byod/refs"; "$PY" "$ROOT/tools-py/recette_ste.py" refs "$REFS_R" >/dev/null 2>&1
T2=$(mktemp -d); BEAST_TABLEAU=/inexistant "$PY" "$ROOT/tools-py/make_intro.py" "$T2" tableau >/dev/null 2>&1; n_t=$(ls "$REFS_R" | wc -l); cp "$T2/TABLEAU.PCS" "$REFS_R/$(printf 'R%03d.BIN' $((n_t-1)))"; rm -rf "$T2"
ok=0; for r in "$REFS_R"/R*.BIN; do n=$(basename "$r"); f="$C/CONV/$n"
  case "$CAS" in pal|ipfpal) case "$n" in R001.BIN|R011.BIN) [ -e "$f" ] && { ok=$((ok+1)); continue; } ;; esac ;; esac   # (PAL : ses banques de la plaine et du jetpack)
  if [ -e "$f" ] && cmp -s "$f" "$r"; then ok=$((ok+1)); else bad=$((bad+1)); echo "$n: DIFFERENT $(cmp "$f" "$r" 2>&1 | cut -d: -f2- | head -1)"; fi
done; echo "$CAS : $ok sorties identiques, $bad differences"; [ $bad -eq 0 ]

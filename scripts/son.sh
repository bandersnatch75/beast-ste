#!/bin/bash
# Lance un programme sans fenetre avec le son, enregistre une video AVI (image + son) pendant
# N VBL, puis en extrait le son en WAV pour l'ecouter ou le comparer.
# Usage : scripts/son.sh PROG.PRG [VBL] [sortie.wav]   (defaut : shots/<PROG>.wav)
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; VBL="${2:-600}"; OUT="${3:-$ROOT/shots/${PRG%.*}.wav}"
[ -n "$NOMAKE" ] || make -C "$ROOT" -s || exit 1
mkdir -p "$(dirname "$OUT")"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
TMP="$(mktemp -d)"
SDL_VIDEODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound 49170 --sound-sync on --fast-forward off --avirecord on --avi-file "$TMP/son.avi" \
  --run-vbls "$VBL" --auto "C:\\$PRG" > "$TMP/log.txt" 2>&1
"${PY:-$HOME/Projets/beast-falcon/tools/venv/bin/python}" "$ROOT/tools-py/avi_son.py" "$TMP/son.avi" "$OUT" || {
  tail -20 "$TMP/log.txt" >&2; rm -rf "$TMP"; exit 1; }
rm -rf "$TMP"

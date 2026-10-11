#!/bin/bash
# Lance un programme de mesure sans fenetre et affiche ses lignes "BENCH", ecrites sur la console
# TOS (capturee par Hatari --conout 2).
# Usage : scripts/bench.sh [PROG.PRG] [VBL max]
source "$(dirname "$0")/hatari-common.sh"
PRG="${1:-BENCHC.PRG}"; VBL="${2:-3000}"
[ -n "$NOMAKE" ] || make -C "$ROOT" -s || exit 1
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --conout 2 --run-vbls "$VBL" --auto "C:\\$PRG" 2>/dev/null \
  | tr -d '\r' | grep -a "BENCH" || { echo "pas de resultat (augmenter VBL ?)" >&2; exit 1; }

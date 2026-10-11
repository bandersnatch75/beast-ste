#!/bin/bash
# Test clavier automatique : lance un programme sans fenetre, capture A a VBL_A, puis (des que
# A existe : synchronise sur le temps emule, pas sur l'horloge) enfonce une touche via la FIFO
# de commandes de Hatari, la relache apres DUREE secondes, et capture B a VBL_B.
# Usage : scripts/keytest.sh PROG.PRG CODE_TOUCHE [VBL_A] [VBL_B]
#   CODE_TOUCHE : code de touche ST en decimal (57 = Espace, 77 = droite, 75 = gauche, 30 = A)
#   DUREE=s : duree d'appui (defaut 0.2 ; vide = touche tenue jusqu'au bout)
# Ecrit shots/key_a.png et shots/key_b.png ; affiche si elles different.
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; KEY="$2"; VA="${3:-1100}"; VB="${4:-1600}"; DUREE="${DUREE-0.2}"
[ -n "$NOMAKE" ] || make -C "$ROOT" -s || exit 1
T="$(mktemp -d)"; F="$T/fifo"
A="$ROOT/shots/key_a.png"; B="$ROOT/shots/key_b.png"; rm -f "$A" "$B"
printf 'screenshot %s\n' "$A" > "$T/a.ini"
printf 'screenshot %s\n' "$B" > "$T/b.ini"
printf 'b VBL = %s :trace :once :file %s\nb VBL = %s :trace :once :file %s\n' \
  "$VA" "$T/a.ini" "$VB" "$T/b.ini" > "$T/i.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --cmd-fifo "$F" --parse "$T/i.ini" \
  --run-vbls $((VB + 20)) --auto "C:\\$PRG" > "$T/log" 2>&1 &
PID=$!
for i in $(seq 1 600); do [ -f "$A" ] && break; perl -e 'select(undef,undef,undef,0.02)'; done
echo "hatari-event keydown $KEY" > "$F"
if [ -n "$DUREE" ]; then
  perl -e "select(undef,undef,undef,$DUREE)"; echo "hatari-event keyup $KEY" > "$F"
fi
wait $PID
if [ ! -f "$A" ] || [ ! -f "$B" ]; then tail -20 "$T/log" >&2; echo "captures manquantes" >&2; exit 1; fi
cmp -s "$A" "$B" && echo "images identiques" || echo "images differentes"
rm -rf "$T"

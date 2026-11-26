#!/bin/bash
# Lance PROG.PRG sans fenetre (accelere, symboles du programme charges) et execute des commandes du debogueur de Hatari a
# un VBL. Usage : scripts/memsym.sh PROG.PRG VBL "commande" ["commande"...]   ; resultat sur la sortie
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; V="$2"; shift 2
T="$(mktemp -d)"; printf '%s\n' "$@" > "$T/c.ini"
echo "b VBL = $V :trace :once :quiet :file $T/c.ini" > "$T/i.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on --symload exec \
  --parse "$T/i.ini" --run-vbls $((V + 20)) --auto "C:\\$PRG" > "$T/log" 2>&1
grep -av "Bus Error\|^INFO\|^WARN" "$T/log" | tail -40
rm -rf "$T"

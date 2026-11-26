#!/bin/bash
# Lance PROG.PRG sans fenetre (accelere) avec un fichier de commandes du debogueur de Hatari (--parse) pendant N VBL.
# Usage : scripts/hparse.sh PROG.PRG fichier.ini VBL   ; sortie du debogueur sur la sortie standard
source "$(dirname "$0")/hatari-common.sh"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --parse "$2" --run-vbls "$3" --auto "C:\\$1" 2>&1 | grep -av "Bus Error\|^INFO\|^WARN"

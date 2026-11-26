#!/bin/bash
# Enregistre PROG.PRG sans fenetre (AVI, image + son) pendant N VBL. Usage : scripts/avi.sh PROG.PRG VBL sortie.avi
source "$(dirname "$0")/hatari-common.sh"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound 49170 --frameskips 0 --fast-forward on \
  --avirecord on --avi-vcodec png --png-level 1 --avi-file "$3" --run-vbls "$2" --auto "C:\\$1" > "$3.log" 2>&1

#!/bin/bash
# Version 1 Mo des souterrains : capture chaque variante figee SOUTERxx et sa jumelle SOUT1Mxx (scripts/jumelles1m.sh) a
# VBL (defaut 4000) et compare au pixel pres. Usage : scripts/compare1m.sh [VBL] [xx ...]   (defaut : SOUT1M_BASE)
# References : SOUTFCxx (fond colle en miroir recompose en entier : REFPRG=SOUTER pour les originales) ; REF=0 : ne les
# recapture pas (shots/c1m/ref_xx.png deja faites).
cd "$(dirname "$0")/.."
VBL="${1:-4000}"; shift
LISTE="${*:-$(make -s -p -n 2>/dev/null | sed -n 's/^SOUT1M_BASE := //p')}"
mkdir -p shots/c1m
for n in $LISTE; do
  [ "${REF:-1}" = 0 ] && [ -f shots/c1m/ref_$n.png ] || echo "${REFPRG:-SOUTFC}$n.PRG shots/c1m/ref_$n.png"
  echo "SOUT1M$n.PRG shots/c1m/1m_$n.png"
done | xargs -P 4 -L 1 bash -c 'NOMAKE=1 scripts/shot.sh "$0" '"$VBL"' "$1" >/dev/null 2>&1'
"${PY:-$HOME/Projets/beast-falcon/tools/venv/bin/python}" - $LISTE <<'PY'
import sys
import numpy as np
from PIL import Image
res = []
for n in sys.argv[1:]:
    try:
        a = np.array(Image.open(f"shots/c1m/ref_{n}.png").convert("RGB")); b = np.array(Image.open(f"shots/c1m/1m_{n}.png").convert("RGB"))
        d = (a != b).any(2).sum()
        res.append(f"{n}:{'=' if d == 0 else d}")
    except Exception as e:
        res.append(f"{n}:?")
print(" ".join(res))
PY

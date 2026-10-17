#!/bin/bash
# Version 1 Mo des souterrains (docs/version-1mo.md) : jumelles des variantes figees de souter.cpp :
# - src/var/SOUT1Mxx.cpp = src/var/SOUTERxx.cpp + #define SOUTER_1M (la version 1 Mo) ;
# - src/var/SOUTFCxx.cpp = src/var/SOUTERxx.cpp + le fond colle en miroir, recompose en entier a chaque image, sans
#   mode B (FOND_COLLE 2, FC_LENT, MODE_B 0 : la reference de la version 1 Mo, au pixel pres).
# Usage : scripts/jumelles1m.sh   (liste : SOUT1M_BASE du Makefile)
cd "$(dirname "$0")/.."
for n in $(make -s -p -n 2>/dev/null | sed -n 's/^SOUT1M_BASE := //p'); do
  s="src/var/SOUTER$n.cpp"
  { echo "// jumelle de SOUTER$n (version 1 Mo : SOUTER_1M ; scripts/jumelles1m.sh)"; echo "#define SOUTER_1M"; cat "$s"; } > "src/var/SOUT1M$n.cpp"
  { echo "// jumelle de SOUTER$n : reference de la version 1 Mo (fond colle en miroir, recompose en entier, sans mode B ;"
    echo "// scripts/jumelles1m.sh)"
    grep -q "^#define FOND_COLLE" "$s" || echo "#define FOND_COLLE 2"
    grep -q "^#define FC_LENT" "$s" || echo "#define FC_LENT"
    grep -q "^#define MODE_B" "$s" || echo "#define MODE_B 0"
    cat "$s"; } > "src/var/SOUTFC$n.cpp"
done

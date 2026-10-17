#!/bin/bash
# Version 1 Mo des souterrains (docs/version-1mo.md) : jumelles des variantes figees de souter.cpp, avec SOUTER_1M
# (src/var/SOUT1Mxx.cpp = src/var/SOUTERxx.cpp + #define SOUTER_1M) : a comparer au pixel pres aux originales.
# Usage : scripts/jumelles1m.sh   (liste : SOUT1M_BASE du Makefile)
cd "$(dirname "$0")/.."
for n in $(make -s -p -n 2>/dev/null | sed -n 's/^SOUT1M_BASE := //p'); do
  s="src/var/SOUTER$n.cpp"; d="src/var/SOUT1M$n.cpp"
  { echo "// jumelle de SOUTER$n (version 1 Mo : SOUTER_1M ; scripts/jumelles1m.sh)"; echo "#define SOUTER_1M"; cat "$s"; } > "$d"
done

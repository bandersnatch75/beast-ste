#!/bin/bash
# Dossier du convertisseur pour le joueur (docs/byod-ste.md) : les outils de beast-ste et de beast-falcon qu'il utilise,
# cote a cote, et le mode d'emploi. Usage : scripts/byod-kit.sh [dossier]   (defaut build/byod/beast-ste-convert)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
F="${BEAST_FALCON:-$HOME/Projets/beast-falcon}"
D="${1:-$ROOT/build/byod/beast-ste-convert}"
rm -rf "$D"; mkdir -p "$D/tools-py"
for f in make_assets sound_ref recipe_engine amiga_screen copper planar tiles hero_img ipf memimage rdisasm; do cp "$F/tools-py/$f.py" "$D/tools-py/"; done
cp "$F/tools-py/state_loads.json" "$F/tools-py/pal_map.json" "$D/tools-py/"
for f in install_ste disques lzm compacte reduire make_tables make_plaine make_objets make_souter make_ecrans make_intro make_pcs make_mur2p make_titre2p make_arbre2p make_pp2p make_sonprep; do cp "$ROOT/tools-py/$f.py" "$D/tools-py/"; done
sed -n '/^Installation:/,/^     desktop\./p' "$ROOT/readme.txt" > "$D/README.TXT"
echo "$D"

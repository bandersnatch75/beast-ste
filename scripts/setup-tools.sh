#!/bin/bash
# Reinstalle les outils du projet (ignores par git) :
# - AGT (Atari Game Tools, dml) dans $AGTROOT (defaut ~/Projets/agtools, partage entre projets) ;
# - compilateur m68k-atari-mint : gcc 4.6.4 + binutils 2.30 (paquets macOS de Thorsten Otto,
#   x86_64, sous Rosetta 2) + en-tetes MiNTLib et fdlibm, dans tools/cross-mint ;
# - EmuTOS 1.4 FR 256 Ko (taille d'une ROM de STE) dans emu/rom/emutos.img.
# Les outils d'AGT pour macOS (rmac, agtcut...) sont fournis par AGT en x86_64 : Rosetta 2 requis.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
AGTROOT="${AGTROOT:-$HOME/Projets/agtools}"
CROSS="${CROSS:-$ROOT/tools/cross-mint}"
URL=https://tho-otto.de/download/mint

[ -d "$AGTROOT/agtsys" ] || git clone https://bitbucket.org/d_m_l/agtools.git "$AGTROOT"

[ -x "$CROSS/bin/m68k-atari-mint-gcc" ] || {
  T="$(mktemp -d)"; mkdir -p "$CROSS"
  for f in gcc-4.6.4-mint-20230719-bin-macos binutils-2.30-mint-20180323-bin-macos; do
    curl -fsSL -o "$T/$f.tar.xz" "$URL/$f.tar.xz"
    tar xJf "$T/$f.tar.xz" -C "$CROSS" --strip-components 2   # opt/cross-mint/...
  done
  for f in mintlib-0.60.1-mint-20240718-dev fdlibm-20240425-mint-dev; do
    curl -fsSL -o "$T/$f.tar.xz" "$URL/$f.tar.xz"
    tar xJf "$T/$f.tar.xz" -C "$CROSS/m68k-atari-mint" --strip-components 2   # usr/m68k-atari-mint/...
  done
  xattr -dr com.apple.quarantine "$CROSS" 2>/dev/null || true
  rm -rf "$T"; }

[ -f "$ROOT/emu/rom/emutos.img" ] || {
  mkdir -p "$ROOT/emu/rom"; cd "$ROOT/emu/rom"
  curl -fsSL -o emutos256.zip https://downloads.sourceforge.net/project/emutos/emutos/1.4/emutos-256k-1.4.zip
  unzip -o -q emutos256.zip && cp emutos-256k-1.4/etos256fr.img emutos.img; }

"$CROSS/bin/m68k-atari-mint-gcc" --version | head -1
echo "Outils OK"

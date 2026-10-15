#!/usr/bin/env python3
"""Fichier de donnees du jeu -> version compressee pour le disque (docs/fichiers-ste.md).

Les versions decalees 1-15 du fond (bloc FOND de make_plaine.py / make_souter.py) sont mises a zero : le jeu les
recalcule au chargement depuis la version 0 (src/lzm.s, fond_versions : version s, groupe j, plan p =
(w[j] << s) | (w[j + 1] >> (16 - s)), w[40] = w[0]) ; ce calcul est verifie ici sur les donnees d'origine. Puis
compression par lzm (tools-c/lzm.c, qui verifie la decompression sur place), lue par lire_fichier
(src/fichier.h).

Usage : compacte.py plaine|souter|brut entree sortie
  plaine : fond = bloc 0, [ligne 200][version 16][groupe 40] ;
  souter : fond = bloc 7 (SOUTERR6.BIN, CHATEAU.BIN, JETPACK.BIN), 25 lignes de marge, [version 16][ligne 184][groupe 40] ;
  brut : compression seule.
"""
import os
import struct
import subprocess
import sys
import tempfile

import numpy as np

LZM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "lzm")
NG = 40                     # groupes par ligne d'une version
LIGNE = NG * 8              # octets


def fond_geometrie(genre, d):
    """-> (debut de la version 0, lignes, pas d'une ligne, pas d'une version)."""
    n = struct.unpack(">L", d[:4])[0] // 4
    offs = list(struct.unpack(f">{n}L", d[:4 * n])) + [len(d)]
    if genre == "plaine":
        lignes = 200
        geo = offs[0], lignes, 16 * LIGNE, LIGNE
        assert offs[1] - offs[0] == lignes * 16 * LIGNE, "bloc FOND de la plaine"
    else:
        pad, lignes = 25, 184
        geo = offs[7] + pad * LIGNE, lignes, LIGNE, lignes * LIGNE
        assert offs[8] - offs[7] >= (2 * pad + 16 * lignes) * LIGNE, "bloc FOND du souterrain"
    return geo


def versions(v0):
    """v0 : mots [ligne, groupe 40, plan 4] -> [version 16, ligne, groupe, plan] (calcul de fond_versions)."""
    w = v0.astype(np.uint32)
    suiv = np.roll(w, -1, axis=1)
    res = [v0]
    for s in range(1, 16):
        res.append((((w << s) | (suiv >> (16 - s))) & 0xffff).astype(np.uint16))
    return np.stack(res)


def compacter(genre, d):
    d = bytearray(d)
    debut, lignes, pas_l, pas_v = fond_geometrie(genre, d)
    mots = np.frombuffer(bytes(d), ">u2")

    def vue(v):  # mots de la version v : [ligne, groupe, plan]
        idx = (debut + v * pas_v) // 2 + (np.arange(lignes)[:, None] * pas_l // 2 + np.arange(NG * 4)[None, :])
        return idx

    v0 = mots[vue(0)].reshape(lignes, NG, 4)
    calc = versions(v0)
    for v in range(1, 16):
        orig = mots[vue(v)].reshape(lignes, NG, 4)
        assert np.array_equal(orig, calc[v]), f"version {v} du fond : le calcul ne retrouve pas les donnees"
    z = np.frombuffer(bytes(d), np.uint8).copy()
    for v in range(1, 16):
        i = vue(v)
        z[(2 * i).ravel()] = 0
        z[(2 * i + 1).ravel()] = 0
    return bytes(z)


def main():
    genre, entree, sortie = sys.argv[1:4]
    d = open(entree, "rb").read()
    if genre != "brut":
        d = compacter(genre, d)
    with tempfile.NamedTemporaryFile(delete=False) as t:
        t.write(d)
    try:
        subprocess.run([LZM, t.name, sortie], check=True, stdout=subprocess.DEVNULL)
    finally:
        os.unlink(t.name)
    print(f"{os.path.basename(sortie)} : {len(open(entree, 'rb').read())} -> {os.path.getsize(sortie)} octets")


if __name__ == "__main__":
    main()

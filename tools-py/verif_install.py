#!/usr/bin/env python3
"""Verifie les fichiers ecrits par INSTALL.PRG (scripts/install_test.sh) : chaque fichier, une fois decompresse, identique a
sa reference (build/byod/refs, tools-py/recette_ste.py refs) ; lzm : la decompression sur place respecte l'ecart annonce.
Usage : verif_install.py <dossier> [fichier tolere...]"""
import os
import re
import struct
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(ICI)
noms = re.findall(r'rc_n\d+:\s+dc\.b\s+"([^"]+)"', open(os.path.join(RACINE, "build", "data", "recette_data.i")).read())
tol = set(sys.argv[2:])


def depack(d):
    assert d[:4] == b"LZM1"
    u, ec = struct.unpack(">LL", d[4:12])
    f = list(struct.unpack(f">{(len(d) - 12) // 2}H", d[12:]))
    n, e = u // 2, ec // 2
    b = [0] * max(n, e + len(f))
    b[e:e + len(f)] = f
    o, p = 0, e
    while o < n:
        j = b[p]
        p += 1
        L, M = j >> 8, j & 255
        if L == 255:
            while True:
                c = b[p]
                p += 1
                L += c
                if c != 65535:
                    break
        assert not L or o < p, "sur place"
        b[o:o + L] = b[p:p + L]
        o += L
        p += L
        if o >= n:
            break
        dist = b[p]
        p += 1
        if M == 255:
            while True:
                c = b[p]
                p += 1
                M += c
                if c != 65535:
                    break
        M += 2
        assert o + M <= p, "sur place"
        for _ in range(M):
            b[o] = b[o - dist]
            o += 1
    return struct.pack(f">{n}H", *b[:n])


bad = tot = 0
for k, n in enumerate(noms):
    p = os.path.join(sys.argv[1], n)
    if not os.path.exists(p):
        print(n, "ABSENT")
        bad += 1
        continue
    d = open(p, "rb").read()
    tot += len(d)
    if d[:4] == b"LZM1":
        d = depack(d)
    r = open(os.path.join(RACINE, "build", "byod", "refs", f"R{k:03d}.BIN"), "rb").read()
    if d != r and n not in tol:
        i = next((i for i in range(min(len(d), len(r))) if d[i] != r[i]), -1)
        print(n, "DIFFERENT", len(d), len(r), "a", i)
        bad += 1
print(f"{len(noms) - bad} fichiers identiques sur {len(noms)}, {tot} octets")
sys.exit(1 if bad else 0)

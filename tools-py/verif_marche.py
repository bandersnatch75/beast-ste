"""Verifie une capture prise pendant la marche : retrouve la camera (lignes de l'herbe, puis tout
l'ecran) et compte les pixels differents du rendu de reference a cette camera.
Usage : python tools-py/verif_marche.py capture.png camera_min camera_max"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from compare_ref import charger  # noqa: E402
import make_plaine as mp  # noqa: E402


def main():
    a = charger(sys.argv[1])
    c0, c1 = int(sys.argv[2]), int(sys.argv[3])
    fond, pal_pp, carte, tuiles = mp.charger()
    ph = mp.phases_lignes()
    cands = []
    for cam in range(c0 - c0 % 2, c1 + 1, 2):
        err = 0
        for y in range(189, 200):
            o = mp.decalage(ph[y], cam // 2)
            row = fond[y][(o + np.arange(320) - 16) % 320]
            rgb = np.stack([(row >> 8) & 15, (row >> 4) & 15, row & 15], -1)
            err += (a[y] != rgb).any(axis=1).sum()
        if err == 0:
            cands.append(cam)
    best = None
    tmp = "/tmp/verif_ref.png"
    for cam in cands:
        mp.reference(cam, tmp) if False else None
        import contextlib, io
        with contextlib.redirect_stdout(io.StringIO()):
            mp.reference(cam, tmp)
        b = charger(tmp)
        n = int((a != b).any(axis=2).sum())
        if best is None or n < best[1]:
            best = (cam, n)
    print(f"{sys.argv[1]} : camera {best[0] if best else '?'} : "
          f"{best[1] if best else 'aucune'} pixels differents")


if __name__ == "__main__":
    main()

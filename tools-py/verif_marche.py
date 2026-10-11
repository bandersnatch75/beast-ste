"""Verifie une capture prise pendant la marche : retrouve la camera (lignes de l'herbe, puis tout
l'ecran) et l'image du heros (les 14), et compte les pixels differents du rendu de reference.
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
        for y in range(175, 179):  # herbe seule (le mur commence a la ligne 179)
            o = mp.decalage(ph[y], cam // 2)
            row = fond[y][(o + np.arange(320) - 16) % 320]
            rgb = np.stack([(row >> 8) & 15, (row >> 4) & 15, row & 15], -1)
            err += (a[y] != rgb).any(axis=1).sum()
        if err == 0:
            cands.append(cam)
    import contextlib
    import io
    best = None
    tmp = "/tmp/verif_ref.png"
    zone = np.ones((200, 320), bool)            # camera : hors du heros
    zone[mp.HEROS_Y:mp.HEROS_Y + mp.HEROS_H, mp.HEROS_X:mp.HEROS_X + 32] = False
    for cam in cands:
        with contextlib.redirect_stdout(io.StringIO()):
            mp.reference(cam, tmp)
        b = charger(tmp)
        n = int(((a != b).any(axis=2) & zone).sum())
        if best is None or n < best[1]:
            best = (cam, n)
    if best is None:
        print(f"{sys.argv[1]} : camera introuvable")
        return
    res = []
    for h in range(2 * mp.HEROS_IMAGES):
        with contextlib.redirect_stdout(io.StringIO()):
            mp.reference(best[0], tmp, heros=h)
        res.append((int((a != charger(tmp)).any(axis=2).sum()), h))
    n, h = min(res)
    print(f"{sys.argv[1]} : camera {best[0]}, heros {h} : {n} pixels differents")


if __name__ == "__main__":
    main()

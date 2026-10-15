"""Apercu de la zone 10 (plaine finale) sur STE : fond et mur dans les places de la plaine avec la palette PALPF
(make_plaine.py palettes_pf), premier plan de la carte decalee de 461 colonnes (+ 20 px) dans la palette du depart de
la zone 10, fond a la base + ($60e - $64) ; a cote du rendu de l'original (etat pf<n> de beast-falcon).
Usage : apercu_finale.py BASE sortie.png [etat]
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import make_plaine as mp  # noqa: E402

PF_CARTE_DEC = 461 * 32 + 20
PF_FOND_DEC = 0x60E - 0x64


def rendu(base):
    blocs, (fond, pal_pp, carte, tuiles, pal, carte_r, rendus) = mp.construire(6, 8, 97)
    fidx = np.zeros((mp.H, mp.W), np.uint8)
    for y in range(mp.H):
        inv = {int(pal[y, k]): k for k in range(1, 9)}
        fidx[y] = np.vectorize(inv.get)(fond[y])
    pal10 = mp.palettes_pf(pal, fidx)
    camera = 2 * base
    ph = mp.phases_lignes()
    img = np.zeros((mp.H, mp.W), np.int32)
    larg = len(carte) // mp.RANGEES * 32
    vers = {int(pal_pp[f]): int(pal10[0, 8 + f]) for f in range(1, 8)}
    for y in range(mp.H):
        o = mp.decalage(ph[y], base + PF_FOND_DEC)
        img[y] = pal10[y][fidx[y][(o + np.arange(mp.W) - 16) % mp.W]]
        if y < mp.AP_H:
            r, ly = divmod(y, 25)
            for x in range(mp.W):
                m = (camera + PF_CARTE_DEC + x + 3) % larg
                c = rendus[carte_r[(m // 32) * mp.RANGEES + r]][ly, m % 32]
                if c >= 0:
                    img[y, x] = vers.get(int(c), int(c))
    return img


def main():
    base, png = int(sys.argv[1], 0), sys.argv[2]
    etat = sys.argv[3] if len(sys.argv) > 3 else None
    img = rendu(base)
    rgb = np.stack([(img >> 8) & 15, (img >> 4) & 15, img & 15], -1).astype(np.uint8) * 17
    im = Image.fromarray(rgb).resize((640, 400), Image.NEAREST)
    if etat:
        o = Image.open(os.path.join(mp.FALCON, "shots", etat + ".png")).convert("RGB").resize((576, 400))
        w = Image.new("RGB", (640 + 576, 400))
        w.paste(im, (0, 0))
        w.paste(o, (640, 0))
        im = w
    im.save(png)
    print(png)


if __name__ == "__main__":
    main()

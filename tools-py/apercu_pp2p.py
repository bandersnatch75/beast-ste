"""Apercu du premier plan en 2 + 2 plans (make_pp2p.py) avec la palette du premier plan de chaque position (passages de
l'original : puits, statue, chateau...) : pour chaque camera, en haut le premier plan d'origine (4 plans, couleurs f), en
bas celui de PP2P.BIN (trio ARBRES_F, valeurs tramees) ; fond gris neutre. Sans le jeu (verification rapide).
Usage : python tools-py/apercu_pp2p.py sortie.png [camera...]
"""
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_mur2p as mm  # noqa: E402
import make_plaine as mp  # noqa: E402


def main():
    from PIL import Image
    import make_assets as ma
    png = sys.argv[1]
    cams = [int(c) for c in sys.argv[2:]] or list(range(0, 15000, 1000))
    sv = sys.stdout
    sys.stdout = open(os.devnull, "w")
    _, (_, pal_pp, _, _, _, carte_r, rendus) = mp.construire(0, 0, 0)
    sys.stdout = sv
    d = open(os.environ.get("PP2P_BIN", "build/data/PP2P.BIN"), "rb").read()
    y0, y1, n, *h = struct.unpack(">12H", d[:24])
    fa, fb, col_b, seuil, nc = h[:3], h[3:6], h[6], h[7], h[8]
    nl = y1 - y0
    o = 24 + 64 * nl + 160 * nl
    carte2 = np.frombuffer(d, ">u2", count=nc * mp.RANGEES, offset=o)
    tu = np.frombuffer(d, ">u4", offset=o + 2 * nc * mp.RANGEES).reshape(n, 25, 2)
    jeu = open(os.path.join(mp.FALCON, "assets", "extracted", "mem_jeu.bin"), "rb").read()
    f_de = {int(pal_pp[f]): f for f in range(1, 8)}
    larg = len(carte_r) // mp.RANGEES * 32
    lignes = []
    for cam in cams:
        base = cam // 2
        adr = ma.PP_START
        for b_, d_, _g in ma.PP_PASSAGES:
            if b_ <= base:
                adr = d_
        pos = [0] + [int.from_bytes(jeu[adr + 2 * i:adr + 2 * i + 2], "big") for i in range(7)]
        a = np.full((mp.AP_H, mp.W), 0x888, np.int32)
        b = a.copy()
        fs = fb if cam >= seuil else fa
        for y in range(y0, y1):
            r, ly = divmod(y, 25)
            for x in range(mp.W):
                m = (cam + x + 3) % larg
                t = carte_r[(m // 32) * mp.RANGEES + r]
                c = rendus[t][ly, m % 32] if t else -1
                if c >= 0:
                    a[y, x] = pos[f_de[int(c)]]
                t = carte2[(m // 32) * mp.RANGEES + r]
                if t:
                    g, k = divmod(m % 32, 16)
                    p2, p3 = tu[t, ly, g] >> 16, tu[t, ly, g] & 0xFFFF
                    v = ((p2 >> (15 - k)) & 1) | (((p3 >> (15 - k)) & 1) << 1)
                    if v:
                        b[y, x] = pos[fs[v - 1]]
        lignes += [a, b, np.full((4, mp.W), 0xFFF, np.int32)]
        print(f"camera {cam} : palette {' '.join(f'{c:03x}' for c in pos[1:])}")
    tout = np.vstack(lignes)
    rgb = np.stack([(tout >> 8) & 15, (tout >> 4) & 15, tout & 15], -1).astype(np.uint8) * 17
    Image.fromarray(rgb).save(png)
    print(png)


if __name__ == "__main__":
    main()

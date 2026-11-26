"""Maquette : la plaine avec le premier plan (arbres) en 2 + 2 plans (2026-11-26, question du proprietaire ; rien dans le
jeu). Part du rendu de reference (make_plaine.reference : le jeu actuel au pixel pres, donnees PLAINM8) et applique les
contraintes : fond (ciel, montagnes) en 3 couleurs par bande (la dominante gardee, tramage ordonne entre couleurs proches,
fixe au motif du fond), arbres en 3 couleurs (tramage fixe aux arbres), heros sur 9 couleurs par ligne au plus (les 3 du
fond, les 3 des arbres, 3 places libres : ses 3 couleurs les plus utilisees ; chacune de ses couleurs : la plus proche),
herbe et mur comme le jeu (MUR2P). Image : actuel en haut, 2 + 2 en bas, pour chaque camera.
Usage : python tools-py/apercu_arbres2p.py sortie.png [camera...]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_mur2p as mm  # noqa: E402
import make_plaine as mp  # noqa: E402

TMAX_FOND, TMAX_ARBRES = 3, 3
HEROS_IMG = 1                                   # image de course


def rendu(camera, data):
    """(couleurs actuelles [200][320], fond seul, arbres (-1 : rien), heros (-1 : rien), x du motif du fond par ligne)."""
    import make_assets as ma
    fond, pal_pp, carte, tuiles, pal, carte_r, rendus = data
    base = camera // 2
    jeu = open(os.path.join(mp.FALCON, "assets", "extracted", "mem_jeu.bin"), "rb").read()
    adr = ma.PP_START
    for b_, d_, _g in ma.PP_PASSAGES:
        if b_ <= base:
            adr = d_
    pp_pos = [int.from_bytes(jeu[adr + 2 * i:adr + 2 * i + 2], "big") for i in range(7)]
    vers_pos = {int(pal_pp[f]): pp_pos[f - 1] for f in range(1, 8)}
    ph = mp.phases_lignes()
    larg = len(carte) // mp.RANGEES * 32
    H, W = mp.H, mp.W
    fd = np.zeros((H, W), np.int32)
    xm = np.zeros((H, W), np.int32)
    ar = -np.ones((H, W), np.int32)
    for y in range(H):
        o = mp.decalage(ph[y], base)
        xm[y] = (o + np.arange(W) - 16) % W
        fd[y] = fond[y][xm[y]]
        if y < mp.AP_H:
            r, ly = divmod(y, 25)
            for x in range(W):
                m = (camera + x + 3) % larg
                c = rendus[carte_r[(m // 32) * mp.RANGEES + r]][ly, m % 32]
                if c >= 0:
                    ar[y, x] = vers_pos.get(int(c), int(c))	# (trous remplis du feuillage : couleur du fond)
        if mp.MUR_Y <= y < mp.MUR_Y + mp.MUR_H:
            num, pm, den = mp.phase(*mp.MUR_VITESSE)
            om = (base * num + pm) // den % 320
            for x in range(W):
                m = (om + x - 16) % 320
                c = rendus[len(rendus) - 10 + m // 32][y - mp.MUR_Y, m % 32]
                if c >= 0:
                    ar[y, x] = c
    he = -np.ones((H, W), np.int32)
    f, coul = mp.heros_images()[HEROS_IMG], mp.heros_couleurs(pal)
    for ly in range(mp.HEROS_H):
        for x in range(32):
            if f[ly, x]:
                he[mp.HEROS_Y + ly, mp.HEROS_X + x] = int(pal[mp.HEROS_Y + ly, coul[ly][f[ly, x]]])
    img = np.where(ar >= 0, ar, fd)
    img = np.where(he >= 0, he, img)
    return img, fd, ar, he, xm


def trio(poids, fixe=None, tmax=None):
    if len(poids) <= 3:                         # (peu de couleurs : toutes gardees)
        t = sorted(poids) or [0]
        return t + [t[-1]] * (3 - len(t))
    old = mm.TRAME_MAX
    if tmax is not None:
        mm.TRAME_MAX = tmax
    t = mm.choisir_trio(poids, fixe)
    mm.TRAME_MAX = old
    return t


def deux_plus_deux(fd, ar, he, xm, img, trio_arbres):
    H, W = fd.shape
    out = img.copy()
    trios = {}
    for y0, y1, _ in mp.BANDES:                 # fond : 3 couleurs par bande (lignes 0-174 ; dessous : le jeu actuel)
        if y0 >= mp.AP_H:
            continue
        poids = {}
        for y in range(y0, y1):
            for c, n in zip(*np.unique(fd[y], return_counts=True)):
                poids[int(c)] = poids.get(int(c), 0) + int(n)
        t = trio(poids, max(poids, key=poids.get), TMAX_FOND) if len(poids) > 3 else sorted(poids) + [max(poids)] * (3 - len(poids))
        for y in range(y0, y1):
            trios[y] = t
            for x in range(W):
                if ar[y, x] < 0:
                    out[y, x] = t[mm.tramer(int(fd[y, x]), t, y, int(xm[y, x]), TMAX_FOND) - 1]
    for y in range(mp.AP_H):                    # arbres : 3 couleurs (trame fixe a l'arbre : x de l'ecran, a peu pres)
        for x in range(W):
            if ar[y, x] >= 0:
                out[y, x] = trio_arbres[mm.tramer(int(ar[y, x]), trio_arbres, y, x, TMAX_ARBRES) - 1]
    # heros : 3 couleurs du fond de sa ligne, 3 des arbres, ses 3 couleurs principales
    hc = {}
    for c, n in zip(*np.unique(he[he >= 0], return_counts=True)):
        hc[int(c)] = int(n)
    h3 = sorted(hc, key=lambda c: -hc[c])[:3]
    for y in range(H):
        if not (he[y] >= 0).any():
            continue
        dispo = (trios.get(y, []) or []) + trio_arbres + h3
        for x in range(W):
            if he[y, x] >= 0:
                out[y, x] = min(dispo, key=lambda k: ((mm.rgb(k) - mm.rgb(int(he[y, x]))) ** 2).sum())
    return out


def main():
    from PIL import Image
    png = sys.argv[1]
    cams = [int(c) for c in sys.argv[2:]] or [640, 3136, 14720]
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    _, data = mp.construire(6, 8, 97)            # le jeu actuel (trous du feuillage remplis, PLAINM8)
    _, exact = mp.construire(0, 0, 0)            # 2 + 2 : plus besoin de remplir les trous (rendu exact)
    sys.stdout = sortie
    # trio des arbres : sur toute la plaine (les couleurs du premier plan de la zone 0)
    lignes = []
    for cam in cams:
        img = rendu(cam, data)[0]
        _, fd, ar, he, xm = rendu(cam, exact)
        poids = {}
        for c, n in zip(*np.unique(ar[:mp.AP_H][ar[:mp.AP_H] >= 0], return_counts=True)):
            poids[int(c)] = int(n)
        ta = trio(poids, None, TMAX_ARBRES)
        print(f"camera {cam} : arbres {' '.join(f'{c:03x}' for c in sorted(poids, key=lambda c: -poids[c]))} -> "
              f"{' '.join(f'{c:03x}' for c in ta)}")
        lignes += [img, deux_plus_deux(fd, ar, he, xm, img, ta)]
    blanc = np.full((6, mp.W), 0xFFF, np.int32)
    tout = np.vstack([np.vstack([a, blanc]) for a in lignes])
    rgb = np.stack([(tout >> 8) & 15, (tout >> 4) & 15, tout & 15], -1).astype(np.uint8) * 17
    Image.fromarray(rgb).resize((2 * mp.W, 2 * tout.shape[0]), Image.NEAREST).save(png)
    print(png)


if __name__ == "__main__":
    main()

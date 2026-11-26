"""Maquette (2026-11-26, question du proprietaire ; rien dans le jeu) : les ennemis de la plaine avec les places de palette
du premier plan liberees quand aucun arbre ni batiment n'est a l'ecran (53 % des cameras des zones 0 et 4). Le heros garde
ses couleurs. Par image : couleurs de l'original | 4 plans actuel | 4 plans + 7 places (9-15) | 2 + 2 actuel |
2 + 2 + 9 places (4 w + g) ; dans chaque zone de palette des objets, les couleurs en plus sont choisies sur tous les
pixels des ennemis de cette zone (les plus mal rendues d'abord, gloutonnement). Ennemis A et B (couleurs f du premier
plan) : leurs 7 couleurs de depart | 4 plans (les 7) | 2 + 2 actuel (le trio) | 2 + 2 + places (les 7).
Usage : python tools-py/apercu_ennemis.py sortie.png
"""
import contextlib
import io
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_objets as mo  # noqa: E402
import make_plaine as mp  # noqa: E402

PLACES_4P, PLACES_2P = 7, 9


def capter(pp2p):
    """construit OBJETS (ou OBJ2P) en notant les images des creatures et des ennemis : [(genre, mots, alpha, zones)]."""
    notes = []
    vrai_couleurs, vrai_indices = mo.Images.ajouter_couleurs, mo.Images.ajouter_indices
    etat = {"dans": None}

    def couleurs(self, mots, alpha, places=None, zones=None):
        if etat["dans"] == "crea" and places is None:
            notes.append(("crea", np.array(mots), np.array(alpha), zones))
        return vrai_couleurs(self, mots, alpha, places, zones)

    def indices(self, variantes, alpha):
        if etat["dans"] == "enb" and len(variantes) == 1:
            notes.append(("enb", np.array(variantes[0]), np.array(alpha), None))
        return vrai_indices(self, variantes, alpha)
    vrai_crea, vrai_enn = mo.creatures, mo.ennemis

    def crea(imgs, cst):
        etat["dans"] = "crea"
        try:
            return vrai_crea(imgs, cst)
        finally:
            etat["dans"] = None

    def enn(imgs, cst):
        etat["dans"] = "enb"
        try:
            return vrai_enn(imgs, cst)
        finally:
            etat["dans"] = None
    mo.Images.ajouter_couleurs, mo.Images.ajouter_indices = couleurs, indices
    mo.creatures, mo.ennemis = crea, enn
    mo.PP2P, mo.DONNEES = pp2p, "build/data"
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            _, _, imgs = mo.construire()
    finally:
        mo.Images.ajouter_couleurs, mo.Images.ajouter_indices = vrai_couleurs, vrai_indices
        mo.creatures, mo.ennemis = vrai_crea, vrai_enn
        mo.PP2P = False
        mo.PLACES_ARBRES = range(9, 16)
        fp = mo.F_PLACE.copy()
        mo.F_PLACE[:] = np.arange(16) + 8
    return notes, imgs, fp


def d2(a, b):
    return sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))


def choisir(poids, base, n):
    """n couleurs en plus de base (liste) pour les pixels poids {couleur: nombre} : la plus utile d'abord."""
    pris = []
    cand = sorted(poids)
    for _ in range(n):
        dispo = base + pris
        err0 = {c: min(d2(c, x) for x in dispo) for c in cand}
        best = max(cand, key=lambda e: sum(k * (err0[c] - min(err0[c], d2(c, e))) for c, k in poids.items()))
        if best in pris:
            break
        pris.append(best)
    return pris


def main():
    from PIL import Image
    png = sys.argv[1]
    n4, imgs4, _ = capter(False)
    n2, imgs2, fp = capter(True)
    zones4 = [st for _, _, st in imgs4.zones]
    zones2 = [st for _, _, st in imgs2.zones]
    crea = [(m, a, z) for g, m, a, z in n4 if g == "crea"]
    # couleurs des ennemis par zone, et les places en plus
    poids = [dict() for _ in zones4]
    for m, a, zs in crea:
        for z in (zs if zs is not None else range(len(zones4))):
            for c, k in zip(*np.unique(m[a], return_counts=True)):
                poids[z][int(c)] = poids[z].get(int(c), 0) + int(k)
    plus4 = [choisir(poids[z], list(zones4[z].values()), PLACES_4P) for z in range(len(zones4))]
    plus2 = [choisir(poids[z], list(zones2[z].values()), PLACES_2P) for z in range(len(zones2))]
    for z in range(len(zones4)):
        print(f"zone {z} : 4 plans + {' '.join(f'{c:03x}' for c in plus4[z])} ; 2 + 2 + {' '.join(f'{c:03x}' for c in plus2[z])}")

    def rendre(m, a, couleurs, fond):
        out = np.full(m.shape, fond, np.int32)
        cache = {}
        for (y, x) in zip(*np.nonzero(a)):
            c = int(m[y, x])
            if c not in cache:
                cache[c] = min(couleurs, key=lambda k: d2(k, c))
            out[y, x] = cache[c]
        return out
    # une image par table de creature (la plus grande d'une suite), au plus 24
    vues, vus = [], set()
    for m, a, zs in sorted(crea, key=lambda t: -int(t[1].sum())):
        cle = tuple(sorted({int(c) for c in m[a]}))
        if cle in vus or a.sum() < 150:
            continue
        vus.add(cle)
        vues.append((m, a, zs))
        if len(vues) >= 20:
            break
    lignes = []
    for m, a, zs in vues:
        z = (zs or [2])[len(zs or [2]) // 2]
        fond = 0x888
        b4 = [c for k, c in zones4[z].items() if k]
        b2 = [c for k, c in zones2[z].items() if k]
        cols = [np.where(a, m, fond), rendre(m, a, b4, fond), rendre(m, a, b4 + plus4[z], fond),
                rendre(m, a, b2, fond), rendre(m, a, b2 + plus2[z], fond)]
        h = m.shape[0]
        sep = np.full((h, 4), 0xFFF, np.int32)
        lignes.append(np.hstack(sum(([c, sep] for c in cols), [])))
    # ennemis A et B : couleurs f (de depart)
    pal_f = [0] + [int(c) for c in mp.construire.__defaults__ or []]  # (remplace ci-dessous)
    with contextlib.redirect_stdout(io.StringIO()):
        _, (_, pal_pp, *_r) = mp.construire(0, 0, 0)
    pal_f = [int(c) for c in pal_pp[:8]]
    enb = [(v, a) for g, v, a, _ in n4 if g == "enb"]
    vus = set()
    for v, a in sorted(enb, key=lambda t: -int(t[1].sum()))[:200]:
        f = np.where(a, v - 8, 0)
        cle = (f.shape, int(a.sum()))
        if cle in vus or a.sum() < 150 or len(vus) >= 6:
            continue
        vus.add(cle)
        orig = np.where(a, np.array(pal_f)[f], 0x888)
        trio = np.where(a, np.array(pal_f)[[0] + [int(fp[k]) for k in range(1, 8)]] if False else 0, 0x888)
        fs = sorted({(int(fp[k]) - 5) // 4 for k in range(1, 8)})
        rep = {k: pal_f[[kk for kk in range(1, 8) if int(fp[kk]) == int(fp[k]) and pal_f[kk] in (0x130, 0x442, 0x462)][0]]
               if any(pal_f[kk] in (0x130, 0x442, 0x462) and int(fp[kk]) == int(fp[k]) for kk in range(1, 8)) else pal_f[k]
               for k in range(1, 8)}
        trio = np.where(a, np.vectorize(lambda k: rep.get(int(k), 0x888))(f), 0x888)
        h = f.shape[0]
        sep = np.full((h, 4), 0xFFF, np.int32)
        cols = [orig, orig, orig, trio, orig]
        lignes.append(np.hstack(sum(([c, sep] for c in cols), [])))
    w = max(l.shape[1] for l in lignes)
    tout = np.vstack([np.vstack([np.pad(l, ((0, 0), (0, w - l.shape[1])), constant_values=0xFFF),
                                 np.full((4, w), 0xFFF, np.int32)]) for l in lignes])
    rgb = np.stack([(tout >> 8) & 15, (tout >> 4) & 15, tout & 15], -1).astype(np.uint8) * 17
    Image.fromarray(rgb).resize((2 * w, 2 * tout.shape[0]), Image.NEAREST).save(png)
    print(png)


if __name__ == "__main__":
    main()

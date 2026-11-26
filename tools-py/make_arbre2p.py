"""Essai : grand arbre de l'ecran de titre a sa taille d'origine, en 2 + 2 plans (2026-11-26, suite de TITRE2P,
docs/ecrans-ste.md).

Lignes 85-174 du titre (sous le bandeau du logo, jusqu'a l'herbe haute) : le decor (bas du ciel, montagnes, herbe
haute) dans les plans 0-1 (valeurs 1-3, 0 jamais), le grand arbre dans les plans 2-3 (ses 3 couleurs : rien de perdu).
L'arbre est alors copie par le Blitter sans masque ni sauvegarde du fond (plaine.cpp / ecrans.inl, T2_ARBRE).

Decor : par zone de lignes (85-90, 91-96, 97-169, 170-174), les 3 places de la palette d'origine qui ont le plus de
pixels sont gardees (leurs couleurs changent aux memes lignes qu'avant : le degrade derriere les pitons reste) ; les
pixels des autres places sont trames entre deux couleurs gardees de leur ligne (tramage ordonne 4 x 4, fixe au motif
du fond : il defile avec lui ; ecart jusqu'a 3 crans par composante).
Palette des lignes : places 1-3 le decor, places 4 w + g l'arbre (couleur w) ; la place 4 (decor 0, jamais affiche)
prend le gris du menu (ecrans.inl).

Entrees : build/data/PLAINM8.BIN (fond version 0, palette), etat de l'original (arbre de l'attract mode, make_ecrans).
Sortie ARBRE2P.BIN (gros-boutiste) :
  en-tete : y0 (85), lignes (90), groupes de l'arbre TW, lignes TH, ligne du haut de l'arbre (mots) ;
  PAL [90][16] mots STE ;
  FOND [90][40 groupes][4 plans] mots (plans 2-3 a zero) : lignes de fond0 ;
  ARBRE [TH][TW + 2 groupes : un vide de chaque cote][plan 2, plan 3] mots.
Usage : python tools-py/make_arbre2p.py [build/data [sortie.bin [apercu.png]]]
"""
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_ecrans as me  # noqa: E402
import make_plaine as mp  # noqa: E402
from make_mur2p import BAYER, lire_pal, melange, rgb, tramable  # noqa: E402

Y0, Y1 = 85, 175
ZONES = [(85, 91), (91, 97), (97, 170), (170, 175)]
TMAX = 3
POIDS16 = (1 << np.arange(15, -1, -1)).astype(np.int64)


def fond_indices(chemin):
    """fond version 0 de PLAINM8.BIN : index de palette [200][320]."""
    d = open(chemin, "rb").read()
    off = struct.unpack(">L", d[0:4])[0]
    pas = 16 * 40 * 8
    idx = np.zeros((mp.H, 320), np.uint8)
    for y in range(mp.H):
        row = d[off + y * pas:off + y * pas + 20 * 8]
        for g in range(20):
            p = struct.unpack(">4H", row[8 * g:8 * g + 8])
            for k in range(16):
                b = 0x8000 >> k
                idx[y, 16 * g + k] = sum(1 << q for q in range(4) if p[q] & b)
    return idx


def tramer(c, trio, y, x):
    if c in trio:
        return 1 + trio.index(c)
    e, a, b, t = min((melange(c, a, b)[0], a, b, melange(c, a, b)[1]) for a in trio for b in trio
                     if tramable(a, b, TMAX))
    return 1 + trio.index(b if t > BAYER[y % 4, x % 4] else a)


def arbre():
    """grand arbre de l'attract mode a sa taille d'origine : (valeurs 0-3 [h][w], 3 couleurs $0RGB, ligne du haut)."""
    etat, y0, y1, x0, x1 = me.fa.ATTRACT_TREE
    mots, alpha = me.fa.sprite_crop(etat, y0, y1, x0, x1, cop=0x27A58)
    coul = sorted({int(c) for c in mots[alpha]}, key=lambda c: -int((mots[alpha] == c).sum()))
    assert len(coul) <= 3, coul
    v = np.zeros(alpha.shape, np.uint8)
    for k, c in enumerate(coul):
        v[alpha & (mots == c)] = 1 + k
    return v, coul + [coul[-1]] * (3 - len(coul)), me.ARBRE_SOL - alpha.shape[0]


def construire(donnees):
    chemin = os.path.join(donnees, "PLAINM8.BIN")
    pal = lire_pal(chemin)
    idx = fond_indices(chemin)
    v, ca, ty = arbre()
    th, tw0 = v.shape
    tw = (tw0 + 15) // 16
    print(f"arbre : {tw0} x {th}, lignes {ty}-{ty + th - 1}, couleurs {' '.join(f'{c:03x}' for c in ca)}")
    fond = np.zeros((Y1 - Y0, 320), np.uint8)
    pals = np.zeros((Y1 - Y0, 16), np.int32)
    for z0, z1 in ZONES:
        n = {}
        for y in range(z0, z1):
            for k, c in zip(*np.unique(idx[y], return_counts=True)):
                n[int(k)] = n.get(int(k), 0) + int(c)
        gardees = sorted(sorted(n, key=lambda k: -n[k])[:3])
        while len(gardees) < 3:
            gardees.append(gardees[-1])
        autres = [k for k in n if k not in gardees]
        print(f"decor {z0}-{z1 - 1} : places {gardees}" + (f", tramees : {autres}" if autres else ""))
        for y in range(z0, z1):
            trio = [pal[y][k] for k in gardees]
            for x in range(320):
                k = int(idx[y, x])
                fond[y - Y0, x] = 1 + gardees.index(k) if k in gardees else tramer(pal[y][k], trio, y, x)
            for g in range(1, 4):
                pals[y - Y0, g] = trio[g - 1]
            for w in range(1, 4):
                pals[y - Y0, 4 * w:4 * w + 4] = ca[w - 1]
    out = struct.pack(">5H", Y0, Y1 - Y0, tw, th, ty)
    out += b"".join(struct.pack(">16H", *[mp.ste(int(c)) for c in p]) for p in pals)
    for y in range(Y1 - Y0):
        for j in range(40):
            px = fond[y, (16 * j + np.arange(16)) % 320].astype(np.int64)
            out += struct.pack(">4H", int((px & 1) @ POIDS16), int(((px >> 1) & 1) @ POIDS16), 0, 0)
    vp = np.zeros((th, 16 * (tw + 2)), np.int64)
    vp[:, 16:16 + tw0] = v
    for y in range(th):
        for g in range(tw + 2):
            px = vp[y, 16 * g:16 * g + 16]
            out += struct.pack(">2H", int((px & 1) @ POIDS16), int(((px >> 1) & 1) @ POIDS16))
    return out, (idx, pal, fond, pals, v, ty)


def apercu(png, idx, pal, fond, pals, v, ty, x_arbre=100):
    """lignes 85-174 : d'origine a gauche (arbre a 100 %), 2 + 2 plans a droite ; agrandi 2 fois."""
    from PIL import Image
    h = Y1 - Y0
    img = np.zeros((h, 650, 3), np.uint8) + 255
    for y in range(Y0, Y1):
        for x in range(320):
            c0 = pal[y][idx[y, x]]
            c1 = pals[y - Y0][fond[y - Y0, x]]
            ly, lx = y - ty, x - x_arbre
            if 0 <= ly < v.shape[0] and 0 <= lx < v.shape[1] and v[ly, lx]:
                c0 = c1 = pals[y - Y0][4 * v[ly, lx] + 1]
            img[y - Y0, x] = rgb(c0) * 17
            img[y - Y0, 330 + x] = rgb(c1) * 17
    Image.fromarray(img).resize((1300, 2 * h), Image.NEAREST).save(png)
    print(png)


if __name__ == "__main__":
    a = sys.argv[1:] + ["build/data", "build/data/ARBRE2P.BIN"][len(sys.argv) - 1:]
    data, info = construire(a[0])
    open(a[1], "wb").write(data)
    print(f"{a[1]} : {len(data)} octets")
    if len(a) > 2:
        apercu(a[2], *info)

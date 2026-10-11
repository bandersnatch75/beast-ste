"""Donnees du prototype de la plaine (STE) -> build/data/PLAINE.BIN + plaine.h, et rendu de reference.

Sources (beast-falcon, lecture seule) : etat chip.bin (fond = playfield 2, palette par ligne),
chip_arbre.bin (palette du premier plan, zone verte), fichiers 385f8 (carte) et 38600 (tuiles).

Couleurs : index 0 = noir ; 1-8 = fond (au plus 8 par ligne, place gardee d'une ligne a l'autre) ;
9-15 = arbres (couleur f du premier plan -> 8 + f). Les lignes >= 175 (pas d'arbres) n'utilisent
que 1-8 pour l'instant.
Alignement (comme beast-falcon, ecran de 320 px, fenetre de l'original en x 16-303) :
  arbre au pixel X : carte[camera + X + 3] ; fond : bande[(o + X - 16) mod 320] ;
  o = ((base * num + P) / den) mod 320, camera = 2 * base.

Format de PLAINE.BIN (gros-boutiste), offsets en tete (mots longs) : voir plaine.h.
- FOND : [ligne 200][version v 16][groupe j 40][4 plans] : pixels (16 j + v + k) mod 320.
- PHASES : [ligne 200] (num, P, den) mots.
- CARTE : [colonne 768][rangee 7] octets (numero de tuile).
- TTYPES : [tuile][ligne 25][groupe 2] octets : 0 vide, 1 melange, 2 plein, 3 fige (melange d'au
  plus SEUIL pixels transparents : PLAINE<SEUIL>.BIN).
- TDATA : [tuile][ligne 25][groupe 2] : masque (mot long, 1 = fond garde, 2 fois le mot),
  plans 0-1 (mot long), plans 2-3 (mot long) = 12 octets.
- PAL : [ligne 200][16] mots STE.
Usage : python tools-py/make_plaine.py [sortie [seuil]]   (defaut build/data, 0)
        python tools-py/make_plaine.py --ref CAMERA sortie.png   (rendu de reference 320x200)
"""
import os
import struct
import sys

import numpy as np

FALCON = os.path.expanduser("~/Projets/beast-falcon")
sys.path.insert(0, os.path.join(FALCON, "tools-py"))
from amiga_screen import line_palettes  # noqa: E402
from planar import planar_to_indices  # noqa: E402
from tiles import tile_indices  # noqa: E402

ETAT = os.path.join(FALCON, "assets", "etat")
JEU = os.path.join(FALCON, "assets", "extracted", "jeu")
H, W = 200, 320
AP_H = 175
RANGEES = 7
NG_SRC = 40
BASE_CHARGEMENT, PHASE_CHARGEMENT = 0x60E, 15
BANDES = [(0, 22, (1, 1)), (22, 63, (1, 2)), (63, 82, (1, 3)), (82, 91, (1, 4)), (91, 97, (1, 5)),
          (97, 170, (1, 2)), (170, 172, (1, 1)), (172, 175, (2, 1)), (175, 182, (3, 1)),
          (182, 189, (4, 1)), (189, 200, (5, 1))]


def phase(num, den):
    return num, (PHASE_CHARGEMENT * den - num * BASE_CHARGEMENT) % (320 * den), den


def ste(c):
    """$0RGB Amiga (4 bits par composante) -> mot de palette STE (bit de poids faible en bit 3)."""
    return ((c >> 1) & 0x777) | ((c << 3) & 0x888)


def plans(px):
    """16 index 0-15 -> 4 mots de plan (plan 0 = bit 0), gros-boutiste."""
    px = np.asarray(px, np.uint16)
    poids = (1 << np.arange(15, -1, -1)).astype(np.uint16)
    return [int(((px >> p) & 1) @ poids) for p in range(4)]


def charger():
    mem = open(os.path.join(ETAT, "chip.bin"), "rb").read()
    pals = line_palettes(mem, 0x1EE66)
    idx = planar_to_indices(mem[0x74480:], 320, 200, 3, plane_stride=0x3E80, row_stride=80)
    fond = np.zeros((H, W), np.int32)  # couleur $0RGB de chaque pixel du motif de 320 px
    for y in range(H):
        fond[y] = np.array([pals[y][0]] + pals[y][9:16])[idx[y]]
    arbre = open(os.path.join(ETAT, "chip_arbre.bin"), "rb").read()
    pal_pp = line_palettes(arbre, 0x1EE66)[0][:8]
    carte = open(os.path.join(JEU, "385f8.bin"), "rb").read()
    tuiles = open(os.path.join(JEU, "38600.bin"), "rb").read()
    return fond, pal_pp, carte, tuiles


ZONES = [(0, 97), (97, 170), (170, 175), (175, 200)]  # ciel, montagnes, herbe haute, herbe basse


def palettes(fond):
    """Palette de chaque ligne : fond dans 1-8. Par zone, les couleurs qui ne se montrent jamais
    sur les memes lignes partagent une place (ex. le degrade des montagnes) : peu de changements
    de palette en cours d'image (Nickel ne sait pas changer a chaque ligne)."""
    pal = np.zeros((H, 16), np.int32)
    for z0, z1 in ZONES:
        lignes = {}
        for y in range(z0, z1):
            for c in set(fond[y].flat):
                a, b = lignes.get(c, (y, y))
                lignes[c] = (min(a, y), max(b, y))
        places = []  # [(fin, [(couleur, debut)])]
        for c, (a, b) in sorted(lignes.items(), key=lambda kv: kv[1]):
            libres = [p for p in places if p[0] < a]
            if libres and len(places) >= 8:  # partager seulement faute de place
                p = min(libres, key=lambda p: p[0])
                p[0] = b
                p[1].append((c, a))
            else:
                places.append([b, [(c, a)]])
        assert len(places) <= 8, f"zone {z0}-{z1} : {len(places)} places"
        for k, (_, suite) in enumerate(places):
            for y in range(z0, z1):
                pal[y, 1 + k] = [c for c, a in suite if a <= y][-1] if suite[0][1] <= y else suite[0][0]
    return pal


def phases_lignes():
    ph = [None] * H
    for y0, y1, (num, den) in BANDES:
        for y in range(y0, y1):
            ph[y] = phase(num, den)
    return ph


def decalage(ph, base):
    num, p, den = ph
    return ((base * num + p) // den) % 320


def construire(seuil=0):
    fond, pal_pp, carte, tuiles = charger()
    pal = palettes(fond)
    for f in range(1, 8):
        pal[:AP_H, 8 + f] = pal_pp[f]
    # index de chaque pixel du fond (dans la palette de sa ligne)
    fidx = np.zeros((H, W), np.uint8)
    for y in range(H):
        inv = {int(pal[y, k]): k for k in range(1, 9)}
        fidx[y] = np.vectorize(inv.get)(fond[y])
    # fond : 16 versions decalees, 40 groupes
    fd = bytearray()
    for y in range(H):
        for v in range(16):
            for j in range(NG_SRC):
                px = fidx[y, (16 * j + v + np.arange(16)) % W]
                fd += struct.pack(">4H", *plans(px))
    ph = phases_lignes()
    phd = b"".join(struct.pack(">3H", *p) for p in ph)
    # tuiles
    n = len(tuiles) // 300
    tt, td = bytearray(), bytearray()
    for k in range(n):
        ti = tile_indices(tuiles, k)
        isoles = trous_isoles(ti)
        for ly in range(25):
            for g in range(2):
                f = ti[ly, 16 * g:16 * g + 16].astype(np.uint16)
                op = int((f != 0).sum())
                # 3 = fige : melange avec au plus `seuil` pixels transparents, tous isoles
                # horizontalement (trame du feuillage), compose seulement a son entree dans la fenetre (ses trous gardent le
                # fond de ce moment). Les bords de tronc (trous contigus) restent composes : figes,
                # ils se voyaient (bandes de ciel qui avancent avec le tronc).
                fige = 16 - op <= seuil and isoles[ly, 16 * g:16 * g + 16][f == 0].all()
                tt.append(0 if op == 0 else 2 if op == 16 else 3 if fige else 1)
                m = plans((f == 0) * 15)[0]  # 1 = transparent
                p = plans(np.where(f != 0, f + 8, 0))
                td += struct.pack(">HHHHHH", m, m, p[0], p[1], p[2], p[3])
    pald = b"".join(struct.pack(">16H", *[ste(int(c)) for c in pal[y]]) for y in range(H))
    code, ctab = tuiles_compilees(tt, td, n)
    blocs = [("FOND", bytes(fd)), ("PHASES", phd), ("CARTE", carte), ("TTYPES", bytes(tt)),
             ("TDATA", bytes(td)), ("PAL", pald), ("CODE", code), ("CTAB", ctab)]
    return blocs, (fond, pal_pp, carte, tuiles, pal)


def trous_isoles(ti):
    """[25][32] : pixel transparent dont les voisins de gauche et de droite sont des pixels d'arbre
    (trame du feuillage ; un bord de tronc a des trous contigus) ; au bord de la tuile, le voisin
    est inconnu : non isole. (Essai avec aussi haut et bas : rien de visible en plus, mais la foret
    a 2.24 VBL au lieu de 2.10.)"""
    op = ti != 0
    p = np.zeros((27, 34), bool)
    p[1:26, 1:33] = op
    return ~op & p[1:26, 0:32] & p[1:26, 2:34]


# --- tuiles compilees (src/compo.s, _composer_code) ---------------------------------------------
# Une ligne de tuile = un morceau de code 68000 : a0 = fond, a1 = ruban (avancent de 8 par groupe) ;
# vide : copie, melange : (fond & masque) | arbre en immediats, plein ou fige : saute (deja dans le
# ruban). Chaque morceau finit par le saut au morceau suivant du plan : a2 -> plan (pointeurs de
# tables de 25 adresses, une par ligne de tuile), d6 = ligne * 4.
OP_COPIE = (0x22D8, 0x22D8)                       # move.l (a0)+,(a1)+ (x2)
SUITE = (0x2A5A, 0x2A75, 0x6000, 0x4ED5)          # move.l (a2)+,a5 ; move.l 0(a5,d6.w),a5 ; jmp (a5)


def morceau(groupes):
    """groupes : [(type, masque.l, p01.l, p23.l)] -> code (mots)."""
    mots, saut = [], 0

    def sauter():
        nonlocal saut
        if saut:
            mots.extend([0x41E8, saut, 0x43E9, saut])  # lea saut(a0),a0 ; lea saut(a1),a1
            saut = 0
    for ty, m, p01, p23 in groupes:
        if ty in (2, 3):
            saut += 8
            continue
        sauter()
        if ty == 0:
            mots.extend(OP_COPIE)
        else:
            for p in (p01, p23):
                # move.l (a0)+,d0 ; andi.l #m,d0 ; ori.l #p,d0 ; move.l d0,(a1)+
                mots.extend([0x2018, 0x0280, m >> 16, m & 0xFFFF, 0x0080, p >> 16, p & 0xFFFF, 0x22C0])
    sauter()
    mots.extend(SUITE)
    return struct.pack(f">{len(mots)}H", *mots)


def tuiles_compilees(tt, td, n):
    """CODE : morceaux uniques ; CTAB : [variante 3 (paire, groupe 0, groupe 1)][tuile][ligne 25]
    offsets dans CODE (u32, transformes en adresses au chargement)."""
    code, uniques, tab = bytearray(), {}, []
    for var in range(3):
        for k in range(n):
            for ly in range(25):
                gs = []
                for g in ((0, 1), (0,), (1,))[var]:
                    i = (k * 25 + ly) * 2 + g
                    m, _, p01a, p01b, p23a, p23b = struct.unpack(">6H", td[i * 12:i * 12 + 12])
                    gs.append((tt[i], (m << 16) | m, (p01a << 16) | p01b, (p23a << 16) | p23b))
                c = morceau(gs)
                if c not in uniques:
                    uniques[c] = len(code)
                    code += c
                tab.append(uniques[c])
    print(f"tuiles compilees : {len(uniques)} morceaux, {len(code)} octets")
    return bytes(code), struct.pack(f">{len(tab)}L", *tab)


def ecrire(sortie, seuil=0):
    blocs, _ = construire(seuil)
    os.makedirs(sortie, exist_ok=True)
    tete = 4 * len(blocs)
    off, offs = tete, []
    for _, d in blocs:
        offs.append(off)
        off += (len(d) + 3) & ~3
    nom = "PLAINE.BIN" if seuil == 0 else f"PLAINE{seuil}.BIN"
    with open(os.path.join(sortie, nom), "wb") as f:
        f.write(struct.pack(f">{len(blocs)}L", *offs))
        for _, d in blocs:
            f.write(d + bytes(((len(d) + 3) & ~3) - len(d)))
    with open(os.path.join(sortie, "plaine.h"), "w") as f:
        f.write("// genere par tools-py/make_plaine.py\n#pragma once\n")
        for k, (b, d) in enumerate(blocs):
            f.write(f"#define PL_{b} {k}  // {len(d)} octets\n")
        f.write(f"#define PL_NBLOCS {len(blocs)}\n#define PL_TAILLE {off}\n")
        f.write(f"#define PL_CARTE_COLS {len(blocs[2][1]) // RANGEES}\n")
        f.write(f"#define PL_NTUILES {len(blocs[3][1]) // 50}\n")
        f.write(f"#define PL_BASE_DEPART 0x{BASE_CHARGEMENT:x}\n")
    print(f"{nom} : {off} octets")


def reference(camera, png):
    """Rendu attendu de l'ecran STE (lignes 0-199) a la camera donnee (base = camera / 2)."""
    from PIL import Image
    _, (fond, pal_pp, carte, tuiles, pal) = construire()
    base = camera // 2
    ph = phases_lignes()
    img = np.zeros((H, W), np.int32)
    cache = {}
    larg = len(carte) // RANGEES * 32
    for y in range(H):
        o = decalage(ph[y], base)
        img[y] = fond[y][(o + np.arange(W) - 16) % W]
        if y < AP_H:
            r, ly = divmod(y, 25)
            for x in range(W):
                m = (camera + x + 3) % larg
                t = carte[(m // 32) * RANGEES + r]
                if t not in cache:
                    cache[t] = tile_indices(tuiles, t)
                f = cache[t][ly, m % 32]
                if f:
                    img[y, x] = pal_pp[f]
    rgb = np.stack([(img >> 8) & 15, (img >> 4) & 15, img & 15], -1).astype(np.uint8) * 17
    Image.fromarray(rgb).save(png)
    print(png)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--ref":
        reference(int(sys.argv[2], 0), sys.argv[3])
    else:
        ecrire(sys.argv[1] if len(sys.argv) > 1 else "build/data", int(sys.argv[2]) if len(sys.argv) > 2 else 0)

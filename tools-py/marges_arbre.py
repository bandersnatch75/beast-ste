"""Points de couleurs de l'arbre et du souterrain du puits (zones 1-3) et marges du STE : comme marges_chateau.py. Pour
chaque point (src/arbre.inl arbre_table, arbre_table2, arbre_table3) et chaque sens : pixels de tuiles de la marge qui ont
la mauvaise couleur devant (8 pas avant le point) ou derriere (8 pas apres), au point d'origine et au point tel qu'il
est (deplace de dec unites de base). Usage : marges_arbre.py
"""
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import make_souter as ms  # noqa: E402

ARBRE_X0 = 0x1F4 - 468
ARBRE_BASE0 = 0x60E - ARBRE_X0 // 2
Z2_COLS, Z2_BASE = 38, 0x1388
NOMS = ["A_V", "A_S", "A_C", "A_R", "A_D", "A_E", "A_Z", "A_Z2E", "A_Z2R", "A_Z2B", "A_Z2_00", "A_Z2_C8", "A_Z2_D6",
        "A_Z2_46", "A_Z2_1C", "A_Z2_F2", "A_Z2_54", "A_Z2_2A", "A_Z2_38", "A_Z3_BA", "A_Z3_C8", "A_Z3_D6", "A_Z3_E4",
        "A_Z3_90", "A_Z3_F2", "A_PUITS", "A_BLANC", "A_GARDE"]


def jeux():
    mem, _, _ = ms.tuiles_arbre()
    b = ms.apal_bloc(mem)
    return [list(struct.unpack(">7H", b[14 * k:14 * k + 14])) for k in range(len(b) // 14)]


def points():
    src = open(os.path.join(os.path.dirname(__file__), "..", "src", "arbre.inl")).read()
    noms = {n: k for k, n in enumerate(NOMS)}
    noms.update({"A_K": -1, "0": 0, "A_DEVANT": 0, "A_DERRIERE": 0, "A_LIM75": 75, "A_LIM30": 30})
    res = []
    for z, t in ((1, "arbre_table"), (2, "arbre_table2"), (3, "arbre_table3")):
        bloc = re.search(r"%s\[\] = \{(.*?)\{ -1, 0" % t, src, re.S).group(1)
        for m in re.finditer(r"\{ (0x[0-9a-f]+|\d+), (0x[0-9a-f]+|\d+), \{([^}]*)\}, \{([^}]*)\}(?:, (-?\d+))? \}", bloc):
            def jeu(s_):
                v = [x.strip() for x in s_.split(",")]
                return [noms[x] for x in v[:3]] + [noms[v[3]]]
            res.append((z, int(m.group(1), 0), int(m.group(2), 0), jeu(m.group(3)), jeu(m.group(4)),
                        int(m.group(5) or 0)))
    return res


def defauts(cartes, pal, z, b, r, sens, avant, apres, devant):
    carte, tuiles = cartes[1 if z == 1 else 2]
    coldec, basedec = (0, 0) if z == 1 else (Z2_COLS, Z2_BASE)
    n = 0
    for k in range(1, 9) if devant else range(0, 8):
        bb = b - sens * k if devant else b + sens * k
        cam = 2 * (bb - ARBRE_BASE0 - basedec) - 1 - 32 * coldec
        cote_droit = (sens > 0) == devant
        xs = range(304, 320) if cote_droit else range(0, 16)
        jeu = avant if devant else apres
        lim0 = jeu[3] or 75
        for ly in range(ms.FH):
            y = 25 * r + ly
            rg, sy = divmod(y, 25)
            if rg >= ms.RANGEES:
                break
            bande = 0 if ly < lim0 else 1 if ly < 150 else 2
            ja, jb = avant[bande], apres[bande]
            if jb < 0 or ja < 0 or ja == jb:
                continue
            for x in xs:
                X = cam + x
                c = X // 32
                if not 0 <= c < ms.COLS:
                    continue
                v = tuiles[carte[c * ms.RANGEES + rg]][sy, X % 32]
                if v and pal[ja][v - 1] != pal[jb][v - 1]:
                    n += 1
    return n


def main():
    _, c1, t1 = ms.tuiles_arbre()
    _, c2, t2 = ms.tuiles_zone2()
    cartes = {1: (c1, ms.remplir_trous(t1, 6)), 2: (c2, ms.remplir_trous(t2, 6))}
    pal = jeux()
    for z, b, r, g, d, dec in points():
        for sens, avant, apres in ((1, g, d), (-1, d, g)):
            dv = defauts(cartes, pal, z, b, r, sens, avant, apres, True)
            dr = defauts(cartes, pal, z, b, r, sens, avant, apres, False)
            if not dv and not dr:
                continue
            gauche = (dv and sens > 0) or (dr and sens < 0)
            droite = (dr and sens > 0) or (dv and sens < 0)
            conseil = -16 if gauche and not droite else 16 if droite and not gauche else None
            reste = (defauts(cartes, pal, z, b + dec, r, sens, avant, apres, True)
                     + defauts(cartes, pal, z, b + dec, r, sens, avant, apres, False))
            print(f"zone {z} base ${b:x} rangee ${r:x} vers la {'droite' if sens > 0 else 'gauche'} : devant {dv}, "
                  f"derriere {dr} -> {conseil if conseil is not None else 'les deux !'} (actuel {dec}), reste {reste}")


if __name__ == "__main__":
    main()

"""Modele du cout de la composition des souterrains, cale sur une mesure de SOUTERT.PRG (docs/souterrains-ste.md).

Lit les lignes "BENCH tour groupe rangee cycles" (scripts/bench.sh SOUTERT.PRG > fichier), compte les groupes vides,
melanges et pleins des rangees entieres composees (rangees r a r + 7 ou 8 : celles de la fenetre de 184 lignes) et
ajuste cycles = a vides + b melanges + c pleins + d (par tuile composee).
Usage : ~/Projets/beast-falcon/tools/venv/bin/python tools-py/modele_souter.py mesure.txt
"""
import sys

import numpy as np

import make_souter as ms


def monde_types():
    _, carte, tuiles = ms.tuiles_arbre()
    typ = np.zeros((256, 25, 2), int)
    for k, t in enumerate(tuiles):
        for g in range(2):
            op = (t[:, 16 * g:16 * g + 16] != 0).sum(1)
            typ[k, :, g] = np.where(op == 0, 0, np.where(op == 16, 2, 1))
    monde = np.zeros((182, 59 * 25), int)
    for c in range(91):
        for r in range(59):
            monde[2 * c:2 * c + 2, 25 * r:25 * r + 25] = typ[carte[c * 59 + r]].T
    return monde


def main():
    monde = monde_types()
    rows = []
    for ligne in open(sys.argv[1]):
        if ligne.startswith("BENCH tour"):
            _, _, g, r, cyc = ligne.split()
            g, r, cyc = int(g), int(r), int(cyc)
            nr = (ms.FH + 24) // 25              # (y0 = 25 r : ly0 = 0)
            fen = monde[g:g + 21, 25 * r:25 * (r + nr)]
            rows.append([(fen == 0).sum(), (fen == 1).sum(), (fen == 2).sum(), 11 * nr, cyc])
    a = np.array(rows, float)
    x = a[:, :4]
    coef, *_ = np.linalg.lstsq(x, a[:, 4], rcond=None)
    pred = x @ coef
    print("cycles = %.1f vide + %.1f melange + %.1f plein + %.0f par tuile" % tuple(coef))
    print("erreur max %.1f %% ; mesure : moyenne %.2f VBL, max %.2f" % (
        (abs(pred - a[:, 4]) / a[:, 4]).max() * 100, a[:, 4].mean() / 160256, a[:, 4].max() / 160256))


if __name__ == "__main__":
    main()

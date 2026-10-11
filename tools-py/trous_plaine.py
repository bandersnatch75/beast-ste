"""Modele du cout de composition des lignes 0-174 (mode hybride par ligne, couts mesures par
BENCHC.PRG) selon le seuil des trous figes. Voir docs/plaine-ste.md."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.expanduser("~/Projets/beast-ste/tools-py"))
import groupes_plaine as gp
from tiles import tile_indices
carte = open(os.path.join(gp.JEU, "385f8.bin"), "rb").read()
tuiles = open(os.path.join(gp.JEU, "38600.bin"), "rb").read()
n = len(tuiles) // 300
op = np.zeros((n, 25, 2), np.int32)
for k in range(n):
    idx = tile_indices(tuiles, k)
    for g in range(2):
        op[k, :, g] = (idx[:, 16*g:16*g+16] != 0).sum(axis=1)
cols = len(carte) // 7
monde = np.zeros((cols*2, 175), np.int32)
for c in range(cols):
    for r in range(7):
        for g in range(2):
            monde[2*c+g, r*25:(r+1)*25] = op[carte[c*7+r], :, g]
m = monde[(monde > 0) & (monde < 16)]
print("groupes melanges : trous (16 - opaques) ->", np.bincount(16 - m, minlength=17)[1:].tolist())
for seuil in (0, 2, 3, 4, 6, 8):
    # groupe melange avec au plus `seuil` trous -> fige (gratuit)
    couts = []
    for g0 in range(0, cols*2 - 21):
        f = monde[g0:g0+21]
        vide = (f == 0); plein = (f == 16) | ((f > 0) & (16 - f <= seuil)); mel = ~vide & ~plein
        arbre = (f != 0).any(axis=0)
        ca = vide.sum(0)*38 + mel.sum(0)*112 + plein.sum(0)*8
        cb = mel.sum(0)*(114+32) + plein.sum(0)*(41+32)
        c = np.where(arbre, np.minimum(ca, cb), 0).sum()
        couts.append(c / gp.CYCLES_VBL)
    couts = np.array(couts)
    print(f"trous <= {seuil} figes : moyenne {couts.mean():.2f} max {couts.max():.2f} ; >1 VBL {(couts>1).mean()*100:.0f}% ; >0.75 {(couts>0.75).mean()*100:.0f}% ; cam 576 {couts[36]:.2f}")

"""Reduction d'image en entiers (moyenne par surface), a la place de Pillow : meme resultat ici et sur le STE
(INSTALL.PRG, docs/byod-ste.md)."""
import numpy as np


def poids(n0, n1):
    """Reduction de n0 a n1 points : pour chaque point de sortie, (premier point d'entree, [poids]) ; somme = n0, en
    unites de 1/n1 point d'entree."""
    res = []
    for j in range(n1):
        a, b = j * n0, (j + 1) * n0          # intervalle couvert, en 1/n1 de point d'entree
        i0 = a // n1
        p = []
        i = i0
        while i * n1 < b:
            p.append(min(b, (i + 1) * n1) - max(a, i * n1))
            i += 1
        res.append((i0, p))
    return res


def reduire(rgb, alpha, w1, h1):
    """rgb (h0, w0, 3) en 0-255, alpha (h0, w0) booleen -> (rgb (h1, w1, 3), couverture (h1, w1) en 0-255) : couleur
    moyenne des seuls pixels opaques (arrondie) ; couverture = part de surface opaque."""
    h0, w0 = alpha.shape
    px, py = poids(w0, w1), poids(h0, h1)
    out = np.zeros((h1, w1, 3), np.uint8)
    cou = np.zeros((h1, w1), np.uint8)
    total = w0 * h0
    for y in range(h1):
        i0, wy = py[y]
        for x in range(w1):
            j0, wx = px[x]
            s, n = [0, 0, 0], 0
            for dy, a in enumerate(wy):
                for dx, b in enumerate(wx):
                    if alpha[i0 + dy, j0 + dx]:
                        c = a * b
                        n += c
                        for k in range(3):
                            s[k] += c * int(rgb[i0 + dy, j0 + dx, k])
            if n:
                for k in range(3):
                    out[y, x, k] = (s[k] + n // 2) // n
                cou[y, x] = (255 * n + total // 2) // total
    return out, cou

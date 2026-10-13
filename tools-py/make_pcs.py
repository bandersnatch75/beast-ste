"""Conversion d'une image RVB en image PhotoChrome pour src/pcs.s (affichage de dml/AGT adapte).

Table des positions (mesuree sous Hatari : PCSCAL.PRG, PCSCALM.PRG ; x ecran, pixel 0 de l'image a x = 8,
408 px utiles) : sur la ligne y, la couleur c (0-13) prend la palette 0 du Blitter a X0(c) = 5 + 8 c, la 1 a
X0 + 112, la 2 a X0 + 224 ; avant X0 : la palette 2 de la ligne precedente (c < 6 ; noir sur la ligne 0) ou la
valeur ecrite par le 68000 a la fin de la ligne precedente (c >= 6 : C[y]). Le 68000 ecrit C[y + 1] (couleurs
6-15) a la fin de la ligne y : visible pour les couleurs 6-11 a partir de T(c) (357, 361, 385, 389, 405, 409) ;
14 et 15 ne changent qu'une fois par ligne (C[y], ecrites hors de l'ecran).

Methode (ligne par ligne, de haut en bas) : valeurs libres de la ligne (palettes du Blitter, C[y] 12-15, C[y + 1]
6-11 : la fin de la ligne), les autres fixees par la ligne precedente ; k-moyennes contraintes (chaque pixel prend
la plus proche des 16 valeurs presentes a son x, chaque valeur la moyenne de ses pixels), couleurs du STE (4 bits
par composante), puis diffusion d'erreur (Floyd-Steinberg) vers la droite et la ligne suivante.

Sortie (gros-boutiste) : 'PCS1', mot lignes N, mot 0 ; image (160 octets, puis 224 octets par ligne, N + 2
lignes) ; palettes du Blitter (42 mots par ligne) ; palettes du 68000 (10 mots par ligne, N + 1 lignes).
"""
import struct
import numpy as np

XMIN, XMAX = 8, 416                      # pixels utilisables (x ecran)
LARGEUR = XMAX - XMIN                    # 408
LIGNES_MAX = 199                         # zone normale de l'ecran (src/pcs.s, HAUT_OUVERT = 0)
X_FENETRE = 40                           # pixel de l image au bord gauche de la fenetre normale (x ecran 48, mesure)
T_FIN = {6: 357, 7: 361, 8: 385, 9: 389, 10: 405, 11: 409}
POIDS = np.array([3.0, 4.0, 2.0])        # importance des composantes (R, V, B)


def x0(c):
    return 5 + 8 * c


# variables d'une ligne : ('P', p, c) palette p du Blitter, ('C', c) = C[y], ('N', c) = C[y + 1],
# ('Q', c) = palette 2 de la ligne precedente
def variable(c, x):
    if c >= 14:
        return ('C', c)
    if x < x0(c):
        return ('Q', c) if c < 6 else ('C', c)
    if x < x0(c) + 112:
        return ('P', 0, c)
    if x < x0(c) + 224:
        return ('P', 1, c)
    if c in T_FIN and x >= T_FIN[c]:
        return ('N', c)
    return ('P', 2, c)


VARS = sorted({variable(c, x) for c in range(16) for x in range(XMIN, XMAX)})
VID = {v: i for i, v in enumerate(VARS)}
# A[x][c] : variable de la couleur c au pixel x (x = 0 : XMIN)
A = np.array([[VID[variable(c, x)] for c in range(16)] for x in range(XMIN, XMAX)])


def niveau(v):
    """Composantes 0-255 -> niveaux STE 0-15 (puis 0-255)."""
    return np.clip(np.round(v / 17.0), 0, 15) * 17.0


def ste(rgb):
    """(r, v, b) en niveaux 0-255 multiples de 17 -> mot de couleur du STE (bit de poids faible en bit 3)."""
    m = 0
    for k, sh in zip(rgb, (8, 4, 0)):
        n = int(round(k / 17.0))
        m |= (((n & 1) << 3) | (n >> 1)) << sh
    return m


def convertir(img, iters=8, diffusion=0.85):
    """img : tableau (N, 408, 3) en 0-255 (pixels x ecran 8-415). -> (image, bch, cch) en octets."""
    n = img.shape[0]
    assert n <= LIGNES_MAX and img.shape[1] == LARGEUR
    src = img.astype(np.float64)
    err = np.zeros((n + 1, LARGEUR + 2, 3))
    fixe = {}                                    # valeurs fixees par la ligne precedente (Q, C 6-11)
    for c in range(6):
        fixe[('Q', c)] = np.zeros(3)             # ligne 0 : noir avant X0
    idx_tout = np.zeros((n, LARGEUR), np.uint8)
    bch = np.zeros((n, 3, 14), np.uint16)
    cch = np.zeros((n + 1, 10), np.uint16)       # couleurs 6-15
    for y in range(n):
        cible = src[y] + err[y, 1:-1]
        cible = np.clip(cible, -64, 320)
        val = np.zeros((len(VARS), 3))
        libre = np.ones(len(VARS), bool)
        fixe[('P', 0, 0)] = fixe[('P', 2, 0)] = np.zeros(3)   # couleur 0 : noire a gauche (x < 8, hors de l'image)
        for v, c in fixe.items():
            if v not in VID:                     # (couleur 0 : palette 0 des x = 5)
                continue
            val[VID[v]] = c
            libre[VID[v]] = False
        # depart : k-moyennes simples des pixels de la ligne (16 centres), une par couleur
        cent = cible[np.linspace(0, LARGEUR - 1, 16).astype(int)].copy()
        for _ in range(4):
            d = (((cible[:, None, :] - cent[None, :, :]) ** 2) * POIDS).sum(2)
            k = d.argmin(1)
            for j in range(16):
                if (k == j).any():
                    cent[j] = cible[k == j].mean(0)
        for i, v in enumerate(VARS):
            if libre[i]:
                c = v[-1]
                val[i] = cent[c]
        # k-moyennes contraintes
        for it in range(iters):
            vx = val[A]                          # (408, 16, 3)
            d = (((cible[:, None, :] - vx) ** 2) * POIDS).sum(2)
            k = d.argmin(1)
            pris = A[np.arange(LARGEUR), k]
            pire = d[np.arange(LARGEUR), k]
            for i in np.nonzero(libre)[0]:
                m = pris == i
                if m.any():
                    val[i] = cible[m].mean(0)
                else:                            # inutilisee : le pixel le plus mal servi de son domaine
                    dom = (A == i).any(1)
                    if dom.any():
                        xs = np.nonzero(dom)[0]
                        x = xs[pire[xs].argmax()]
                        val[i] = cible[x]
                        pire[x] = 0
        val[libre] = niveau(val[libre])
        # choix des pixels avec diffusion d'erreur
        vx = val[A]
        e = err[y].copy()
        idx = np.zeros(LARGEUR, np.uint8)
        ligne = src[y].copy()
        report = np.zeros(3)
        for x in range(LARGEUR):
            t = ligne[x] + err[y, x + 1] + report
            t = np.clip(t, -64, 320)
            d = (((t - vx[x]) ** 2) * POIDS).sum(1)
            j = int(d.argmin())
            idx[x] = j
            q = (t - vx[x, j]) * diffusion
            report = q * 7 / 16
            err[y + 1, x] += q * 3 / 16
            err[y + 1, x + 1] += q * 5 / 16
            err[y + 1, x + 2] += q / 16
        idx_tout[y] = idx
        # palettes de la ligne
        for p in range(3):
            for c in range(14):
                bch[y, p, c] = ste(val[VID[('P', p, c)]])
        for c in range(6, 16):
            cch[y, c - 6] = ste(val[VID[('C', c)]])
        for c in range(6, 12):
            cch[y + 1, c - 6] = ste(val[VID[('N', c)]])
        fixe = {('Q', c): val[VID[('P', 2, c)]] for c in range(6)}
        fixe.update({('C', c): val[VID[('N', c)]] for c in range(6, 12)})
        del e
    # image : 160 octets, puis 224 octets par ligne (26 groupes de 4 plans), N + 2 lignes
    image = np.zeros(160 + 224 * (n + 2), np.uint8)
    for y in range(n):
        pix = np.zeros(416, np.uint8)
        pix[:LARGEUR] = idx_tout[y]
        g = pix.reshape(26, 16)
        bits = (g[..., None] >> np.arange(4)) & 1                       # [groupe][pixel][plan]
        mots = (bits * (1 << np.arange(15, -1, -1))[None, :, None]).sum(1)  # [groupe][plan]
        image[160 + 224 * y:160 + 224 * y + 208] = np.frombuffer(mots.astype(">u2").tobytes(), np.uint8)
    return image.tobytes(), bch.astype(">u2").tobytes(), cch.astype(">u2").tobytes()


def ecrire(chemin, img):
    image, bch, cch = convertir(img)
    with open(chemin, "wb") as f:
        f.write(b"PCS1" + struct.pack(">HH", img.shape[0], 0))
        f.write(image)
        f.write(bch)
        f.write(cch)


def rendu(chemin):
    """Image affichee (RVB 416 x N, x ecran) d'apres le fichier : verification sans Hatari."""
    d = open(chemin, "rb").read()
    n = struct.unpack(">H", d[4:6])[0]
    o = 8
    image = np.frombuffer(d[o:o + 160 + 224 * (n + 2)], np.uint8)
    o += 160 + 224 * (n + 2)
    bch = np.frombuffer(d[o:o + 84 * n], ">u2").reshape(n, 3, 14)
    o += 84 * n
    cch = np.frombuffer(d[o:o + 20 * (n + 1)], ">u2").reshape(n + 1, 10)

    def rgb(m):
        r = []
        for sh in (8, 4, 0):
            k = (m >> sh) & 15
            r.append((((k & 7) << 1) | (k >> 3)) * 17)
        return r
    out = np.zeros((n, 416, 3), np.uint8)
    for y in range(n):
        mots = np.frombuffer(image[160 + 224 * y:160 + 224 * y + 208].tobytes(), ">u2").reshape(26, 4)
        bits = (mots[:, None, :] >> np.arange(15, -1, -1)[None, :, None]) & 1
        pix = (bits * (1 << np.arange(4))[None, None, :]).sum(2).reshape(416)
        for x in range(XMIN, XMAX):
            c = int(pix[x - XMIN])
            v = variable(c, x)
            if v[0] == 'P':
                m = bch[y, v[1], c]
            elif v[0] == 'Q':
                m = bch[y - 1, 2, c] if y else 0
            elif v[0] == 'C':
                m = cch[y, c - 6]
            else:
                m = cch[y + 1, c - 6]
            out[y, x] = rgb(int(m))
    return out

#!/usr/bin/env python3
"""Recettes du convertisseur 68000 (INSTALL.PRG, docs/byod-ste.md) : ce que les generateurs make_*.py ecrivent, en
bytecode de nous, que le STE execute sur les donnees du joueur (src/install/recette.i). Une recette ne contient que des
operations, des decalages, des nombres et des index (les decisions des generateurs : places de palette, recadrages) ; les
pixels, couleurs et tables de l'original sont lus dans les sources.

Compilation "en direct" : chaque operation est a la fois ajoutee au bytecode et executee ici par le modele Python ; a la fin
d'une sortie, le resultat est compare au fichier de reference (build/data) : une recette fausse ne passe pas.

Sources (espace, index) : 1 morceau du chargeur (0 le chargeur, 1-8 ses fichiers) ; 2 etat (index dans l'ordre trie) ; 3 fichier
de la table (entree 0-43 ; +256 : celui du disque 1 quand les deux different).
Usage : recette_ste.py check [nom...]   (compare) ; recette_ste.py asm <sortie.i>
"""
import json
import os
import struct
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
FALCON = os.environ.get("BEAST_FALCON") or os.path.expanduser("~/Projets/beast-falcon")
sys.path.insert(0, os.path.join(FALCON, "tools-py"))
sys.path.insert(0, ICI)
# (les etats tels que le STE les fait : zone 10 reduite a ses couleurs)
os.environ.setdefault("BEAST_STATES", os.path.join(FALCON, "shots", "static_colours"))
DATA = os.path.join(ICI, "..", "build", "data")
ETATS_DIR = os.path.join(FALCON, "shots", "static")
ETATS_C = os.path.join(FALCON, "shots", "static_colours")
ETATS_PAL = os.path.join(FALCON, "shots", "static_pal")
ETATS_PALC = os.path.join(FALCON, "shots", "static_pal_colours")
JEU = os.path.join(FALCON, "assets", "extracted", "jeu")
EXT = os.path.join(FALCON, "assets", "extracted")
NOMS_ETATS = sorted(json.load(open(os.path.join(FALCON, "tools-py", "state_loads.json"))))
TABLE = 0x385B0
PIECES = ["loader_68000.bin", "000500_code_intro.bin", "06c780_intro_2.bin", "0763c0_intro_image.bin",
          "06c780_intro_4.bin", "032000_brut_128k.bin", "01e986_jeu_code.bin", "027620_jeu_2.bin", "058f00_jeu_3.bin"]

# operations
OP_FIN, OP_OUT, OP_SRC, OP_COPIE, OP_ZERO, OP_LIT, OP_COULS, OP_BLOB, OP_CBLOB = 0, 1, 2, 3, 4, 5, 6, 7, 8
OP_PLAN, OP_SPR, OP_FLIP, OP_CROP, OP_BOITE, OP_LUT, OP_LUTR, OP_SAUVE, OP_REPREND = 10, 11, 12, 13, 14, 15, 16, 17, 18
OP_PLANS, OP_MASQUE, OP_MP, OP_BANDE, OP_POLICE = 19, 20, 21, 22, 23
OP_COULT, OP_REDUIT, OP_PROCHE, OP_SPRITES, OP_MOTS, OP_EFFACE = 24, 25, 26, 27, 28, 29
OP_DOUBLE, OP_BLOCS = 40, 41
OP_RVB, OP_PCS, OP_SI_BMP, OP_BMP, OP_SAUTE, OP_SUIVANT, OP_REDUIT_O, OP_PCSX = 47, 48, 49, 50, 51, 52, 53, 54
OP_TUILES, OP_PAIRES, OP_TTP, OP_CODEP, OP_CARTER, OP_REMPLIR, OP_TTS, OP_CODES, OP_PIC_MUR, OP_LIBERE = 30, 31, 32, 33, 34, 35, 36, 37, 38, 39
OP_TDP, OP_CTAB, OP_TDS, OP_LMASK, OP_CDEB = 42, 43, 44, 45, 46
OP_TRAME = 55
OP_PP2P = 56
OP_PCSP = 57
OP_REECH = 58
BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]  # (make_mur2p.BAYER4)


def etat_fichier(nom):
    p = os.path.join(ETATS_C, nom + ".bin")
    return p if os.path.exists(p) else os.path.join(ETATS_DIR, nom + ".bin")


def etat_pal_fichier(nom):
    p = os.path.join(ETATS_PALC, nom + ".bin")
    return p if os.path.exists(p) else os.path.join(ETATS_PAL, nom + ".bin")


class Sources:
    """Les sources, et ce qu'un renvoi peut y lire : seulement les octets identiques dans les editions NTSC et PAL (sinon
    une recette serait juste en NTSC et fausse en PAL)."""

    def __init__(self):
        self.cache = {}
        self.index = {}

    def lire(self, cle):
        if cle not in self.cache:
            esp, i = cle
            if esp == 1:
                d = open(os.path.join(EXT, PIECES[i]), "rb").read()
            elif esp == 2:
                d = open(etat_fichier(NOMS_ETATS[i]), "rb").read()[:0x80000]
            else:
                nom = f"{TABLE + 8 * (i & 255):05x}" + ("_disk1" if i >= 256 else "")
                d = open(os.path.join(JEU, nom + ".bin"), "rb").read()
            self.cache[cle] = d
        return self.cache[cle]

    def permis(self, cle):
        """Masque des octets lisibles par un renvoi (etats : identiques en PAL)."""
        d = np.frombuffer(self.lire(cle), np.uint8)
        if cle[0] == 2:
            p = os.path.join(ETATS_PAL, NOMS_ETATS[cle[1]] + ".bin")
            if os.path.exists(p):
                q = np.frombuffer(open(etat_pal_fichier(NOMS_ETATS[cle[1]]), "rb").read()[:0x80000], np.uint8)
                return d == q
        return np.ones(len(d), bool)

    def table_2(self, cle):
        """{paire d'octets : [positions]} des octets permis."""
        if cle not in self.index:
            d = self.lire(cle)
            ok = self.permis(cle)
            t = {}
            for i in np.flatnonzero(ok[:-1] & ok[1:]).tolist():
                t.setdefault(d[i:i + 2], []).append(i)
            self.index[cle] = (t, ok)
        return self.index[cle]


SRC = Sources()
ETATS_UTILES = set()                             # (les etats lus par les recettes : les seuls que le STE construit)


def etat(nom):
    return (2, NOMS_ETATS.index(nom))


def fichier(adr, disque1=False):
    return (3, (adr - TABLE) // 8 + (256 if disque1 else 0))


def ste_mot(c):
    return ((c >> 1) & 0x777) | ((c << 3) & 0x888)


def amiga_mot(s):
    """L'inverse de ste_mot."""
    return ((s & 0x777) << 1) | ((s & 0x888) >> 3)


class Recette:
    def __init__(self, seuls=None):
        self.code, self.noms, self.cur = [], [], None
        self.sortie, self.img, self.sauve = None, None, None
        self.seuls, self.ref = seuls, None
        self.d, self.ecarts = b"", []
        self.litteraux = 0
        self.tailles, self.sommes, self.refs, self.marques = [], [], [], []

    # --- sorties -----------------------------------------------------------------------------------------------------
    def out(self, nom, ref):
        """Debut de la sortie nom ; ref : le contenu attendu."""
        self.fin_sortie()
        self.marques.append(len(self.code))
        self.noms.append(nom)
        self.code += [OP_OUT, len(self.noms) - 1]
        self.sortie, self.ref, self.nom = bytearray(), ref, nom

    def fin_sortie(self):
        if self.sortie is None:
            return
        self.refs.append(bytes(self.ref))
        self.tailles.append(len(self.ref))
        c = 0
        for v in bytes(self.ref):
            c = (((c << 5) | (c >> 27)) + v) & 0xFFFFFFFF
        self.sommes.append(c)
        if bytes(self.sortie) != bytes(self.ref):
            n = min(len(self.sortie), len(self.ref))
            k = next((i for i in range(n) if self.sortie[i] != self.ref[i]), n)
            self.ecarts.append(f"{self.nom} : {len(self.sortie)} / {len(self.ref)} octets, 1re difference a {k}")
            print("DIFFERENT", self.ecarts[-1])
        else:
            print(f"{self.nom} : identique ({len(self.ref)} octets, bytecode {2 * len(self.code)} octets en tout)", flush=True)
        self.sortie = None

    def verifier_ici(self, quoi=""):
        """Le debut de la sortie doit deja etre juste (aide a la mise au point)."""
        n = len(self.sortie)
        if bytes(self.sortie) != bytes(self.ref[:n]):
            k = next((i for i in range(min(n, len(self.ref))) if self.sortie[i] != self.ref[i]), n)
            raise AssertionError(f"{self.nom} {quoi} : difference a {k} (ecrit {n})")

    # --- sources -----------------------------------------------------------------------------------------------------
    def src(self, cle):
        if cle[0] == 2:
            ETATS_UTILES.add(cle[1])
        if cle != self.cur:
            self.code += [OP_SRC, cle[0], cle[1]]
            self.cur = cle
            self.d = SRC.lire(cle)

    def _l(self, v):
        return [(v >> 16) & 0xFFFF, v & 0xFFFF]

    def copie(self, off, n):
        self.code += [OP_COPIE] + self._l(off) + self._l(n)
        self.sortie += self.d[off:off + n]

    def zero(self, n):
        if n:
            self.code += [OP_ZERO] + self._l(n)
            self.sortie += bytes(n)

    def lit(self, b):
        """Octets de nous (nombres, rangs, decalages)."""
        b = bytes(b)
        i = 0
        while i < len(b):
            p = b[i:i + 60000]
            self.code += [OP_LIT, len(p)] + [(p[k] << 8) | (p[k + 1] if k + 1 < len(p) else 0) for k in range(0, len(p), 2)]
            self.sortie += p
            i += len(p)

    def couls(self, off, n, pas=2):
        """n couleurs de la source (mots $0RGB) -> mots du STE."""
        self.code += [OP_COULS] + self._l(off) + [n, pas]
        for k in range(n):
            c = int.from_bytes(self.d[off + k * pas:off + k * pas + 2], "big")
            self.sortie += struct.pack(">H", ste_mot(c & 0xFFF) | (c & 0xF000))

    def blob(self, b, cles):
        """Octets calcules ailleurs : renvois aux sources (cles, dans l'ordre de preference : au plus 4 pour ne pas relire
        les etats) ; ce qui n'y est pas (rangs, decalages) : en clair. Toute valeur trouvee, a n'importe quelle adresse,
        convient : les disques sont verifies."""
        b = bytes(b)
        tables = [(c, SRC.lire(c), SRC.table_2(c)[0], SRC.table_2(c)[1]) for c in cles]
        i, clair = 0, bytearray()

        def vider():
            if clair:
                self.lit(clair)
                self.litteraux += len(clair)
                clair.clear()
        while i < len(b):
            best = (0, None, 0)
            cle2 = b[i:i + 2]
            if len(cle2) == 2:
                for c, d, t, ok in tables:
                    for p in t.get(cle2, ())[:400]:
                        n = 2
                        while i + n < len(b) and p + n < len(d) and d[p + n] == b[i + n] and ok[p + n] and n < 60000:
                            n += 1
                        if n > best[0]:
                            best = (n, c, p)
                    if best[0] >= 16:
                        break
            if best[0] >= 2:
                vider()
                self.src(best[1])
                self.copie(best[2], best[0])
                i += best[0]
            else:
                clair.append(b[i])
                i += 1
        vider()

    def couleurs(self, mots, cles):
        """Mots du STE : ceux qu'on retrouve dans les sources (mot $0RGB correspondant, a une adresse paire permise) par
        renvoi, les autres (couleurs de nous, fusions) en clair."""
        for c in cles:
            SRC.table_2(c)
        i = 0
        while i < len(mots):
            best = (0, None, 0)
            for c in cles:
                d = SRC.lire(c)
                t, ok = SRC.table_2(c)
                a = struct.pack(">H", amiga_mot(mots[i]))
                for p in t.get(a, ())[:400]:
                    if p & 1:
                        continue
                    n = 1
                    while (i + n < len(mots) and p + 2 * n + 1 < len(d) and ok[p + 2 * n] and ok[p + 2 * n + 1]
                           and int.from_bytes(d[p + 2 * n:p + 2 * n + 2], "big") == amiga_mot(mots[i + n])):
                        n += 1
                    if n > best[0]:
                        best = (n, c, p)
            if best[0]:
                self.src(best[1])
                self.couls(best[2], best[0])
                i += best[0]
            else:
                self.lit(struct.pack(">H", mots[i]))
                self.litteraux += 2
                i += 1

    # --- images ------------------------------------------------------------------------------------------------------
    def plan(self, off, w, h, np_, rowst=None, pst=None):
        """Plans separes (plan 0 d'abord) -> image d'index."""
        rowst = rowst or w // 8
        pst = pst or rowst * h
        self.code += [OP_PLAN] + self._l(off) + [w, h, np_, rowst] + self._l(pst)
        im = np.zeros((h, w), np.uint8)
        for p in range(np_):
            buf = np.frombuffer(self.d, np.uint8, count=rowst * h, offset=off + p * pst).reshape(h, rowst)[:, :w // 8]
            im |= np.unpackbits(buf, axis=1) << p
        self.img = im

    def spr(self, off, bandes, pas_b, sprites, pas_a, lignes):
        """Sprites : bande b, sprite k (attaches) a off + k pas_a + b pas_b : lignes de 2 mots (bits 0, 1 << 2 k)."""
        self.code += [OP_SPR] + self._l(off) + [bandes, pas_b, sprites, pas_a, lignes]
        im = np.zeros((lignes, 16 * bandes), np.uint8)
        for b in range(bandes):
            for k in range(sprites):
                a = off + k * pas_a + b * pas_b
                raw = np.frombuffer(self.d, ">u2", count=2 * lignes, offset=a).reshape(lignes, 2).astype(int)
                bits = (raw[:, :, None] >> np.arange(15, -1, -1)) & 1
                im[:, 16 * b:16 * b + 16] |= ((bits[:, 0] | (bits[:, 1] << 1)) << (2 * k)).astype(np.uint8)
        self.img = im

    def double(self):
        """Image repetee deux fois cote a cote."""
        self.code += [OP_DOUBLE]
        self.img = np.hstack([self.img, self.img])

    def blocs(self, off, n, long_, pas, nuls):
        """n blocs de long_ octets de la source (a off + k pas), suivis chacun de nuls octets nuls."""
        self.code += [OP_BLOCS] + self._l(off) + [n, long_, pas, nuls]
        for k in range(n):
            self.sortie += self.d[off + k * pas:off + k * pas + long_] + bytes(nuls)

    def flip(self):
        self.code += [OP_FLIP]
        self.img = self.img[:, ::-1].copy()

    def crop(self, x, y, w, h):
        """Rectangle de l'image (ce qui depasse a droite ou en bas : 0)."""
        self.code += [OP_CROP, x, y, w, h]
        out = np.zeros((h, w), np.uint8)
        p = self.img[y:y + h, x:x + w]
        out[:p.shape[0], :p.shape[1]] = p
        self.img = out

    def boite(self, w, h, x, y):
        """Image placee dans un fond nul de w x h, en (x, y)."""
        self.code += [OP_BOITE, w, h, x, y]
        out = np.zeros((h, w), np.uint8)
        ih, iw = self.img.shape
        out[y:y + ih, x:x + iw] = self.img
        self.img = out

    def lut(self, table):
        self.code += [OP_LUT, len(table)] + [int(v) for v in table]
        t = np.zeros(256, np.uint8)
        t[:len(table)] = table
        self.img = t[self.img]

    def lutr(self, tables):
        n = len(tables[0])
        self.code += [OP_LUTR, len(tables), n] + [int(v) for t in tables for v in t]
        out = self.img.copy()
        for y, t in enumerate(tables):
            tt = np.zeros(256, np.uint8)
            tt[:n] = t
            out[y] = tt[self.img[y]]
        self.img = out

    def effacer(self, x, y, w, h):
        """Rectangle de l'image mis a 0."""
        self.code += [OP_EFFACE, x, y, w, h]
        self.img = self.img.copy()
        self.img[y:y + h, x:x + w] = 0

    def vers(self, final):
        """Passe de l'image (index de la source) a final, par une table (ou une table par ligne), deduite ici."""
        a, b = self.img, final
        assert a.shape == b.shape, (a.shape, b.shape)
        n = int(a.max()) + 1
        t, ok = [0] * n, True
        vu = {}
        for v in range(n):
            vals = np.unique(b[a == v])
            if len(vals) > 1:
                ok = False
                break
            if len(vals):
                t[v] = int(vals[0])
                vu[v] = 1
        if ok:
            if t != list(range(n)):
                self.lut(t)
            return
        tables = []
        for y in range(a.shape[0]):
            ty = [0] * n
            for v in range(n):
                vals = np.unique(b[y][a[y] == v])
                assert len(vals) <= 1, ("pas de table", y, v, vals)
                if len(vals):
                    ty[v] = int(vals[0])
            tables.append(ty)
        self.lutr(tables)

    def reech(self, deb, la, bdeb, lb, base, n):
        """Note reechantillonnee a 6258 Hz (make_sonprep.reechantillonner) depuis la source (la banque de son) : trame f =
        octet i = f * CLOCK // (base * 6258) de l'attaque (deb, la octets), puis de la boucle (bdeb, lb octets), + 128."""
        dd = base * 6258
        q, rr = divmod(3546895, dd)
        self.code += [OP_REECH] + self._l(deb) + self._l(la) + self._l(bdeb) + self._l(lb) + [q] + self._l(rr) + \
            self._l(dd) + self._l(n)
        out = bytearray(n)
        for f in range(n):
            i = f * 3546895 // dd
            b = self.d[deb + i] if i < la else self.d[bdeb + (i - la) % lb]
            out[f] = b ^ 0x80
        self.sortie += out

    def trame(self, x0, y0, tables):
        """Tramage ordonne (make_mur2p.choix) : tables[ligne][index] = (va, vb, k) ; le pixel d'index i en (y, x) devient vb
        si BAYER4[(y + y0) % 4][(x + x0) % 4] < k, sinon va (valeurs 0-15, k 0-16 ; une ligne de table par ligne d'image)."""
        h, w = self.img.shape
        assert len(tables) == h
        n = len(tables[0])
        self.code += [OP_TRAME, x0, y0, h, n] + [va | (vb << 4) | (k << 8) for row in tables for va, vb, k in row]
        out = np.zeros((h, w), np.uint8)
        for y, row in enumerate(tables):
            b = np.array([BAYER4[(y + y0) % 4][(x + x0) % 4] for x in range(w)])
            va = np.array([t[0] for t in row])[self.img[y]]
            vb = np.array([t[1] for t in row])[self.img[y]]
            k = np.array([t[2] for t in row])[self.img[y]]
            out[y] = np.where(b < k, vb, va)
        self.img = out

    def sauve_img(self):
        self.code += [OP_SAUVE]
        self.sauve = self.img

    def reprend(self):
        self.code += [OP_REPREND]
        self.img = self.sauve

    @staticmethod
    def _mots(g):
        """g (..., 16) d'index -> [..., 4] mots de plan."""
        bits = (g[..., None] >> np.arange(4)) & 1
        return (bits * (1 << np.arange(15, -1, -1))[:, None]).sum(-2)

    def plans(self, plans_=4, ecart=0):
        """Image -> lignes de groupes de 16 px (largeur multiple de 16) de plans_ mots, ecart octets nuls apres chaque ligne."""
        self.code += [OP_PLANS, plans_, ecart]
        h, w = self.img.shape
        g = self.img.reshape(h, w // 16, 16).astype(np.int64)
        m = self._mots(g)[..., :plans_].astype(">u2")
        for y in range(h):
            self.sortie += m[y].tobytes() + bytes(ecart)

    def calcule(self, op, *args, n=0):
        """Operation faite par le moteur (tuiles, code compile) : le modele prend ses n octets dans la reference ; c'est le
        moteur 68000 qui les retrouve (scripts/conv_test.sh, compare au bit pres)."""
        self.code += [op] + [a & 0xFFFF for a in args]
        k = len(self.sortie)
        self.sortie += self.ref[k:k + n]

    def masque(self):
        """Image (non nul : 1) -> lignes de w + 2 mots, le premier et le dernier nuls."""
        self.code += [OP_MASQUE]
        h, w = self.img.shape
        large = np.zeros((h, w + 32), np.int64)
        large[:, 16:16 + w] = self.img != 0
        m = (large.reshape(h, w // 16 + 2, 16) * (1 << np.arange(15, -1, -1))).sum(-1)
        self.sortie += m.astype(">u2").tobytes()

    def mp(self):
        """Image -> par ligne et par groupe : masque (non nul : 1), puis 4 plans."""
        self.code += [OP_MP]
        h, w = self.img.shape
        g = self.img.reshape(h, w // 16, 16).astype(np.int64)
        m = ((g > 0) * (1 << np.arange(15, -1, -1))).sum(-1)
        self.sortie += np.concatenate([m[..., None], self._mots(g)], 2).astype(">u2").tobytes()

    def police(self):
        """La police des ecrans de chargement : la source (minuscules 16 x 320, majuscules 16 x 416)."""
        self.code += [OP_POLICE]
        self.pol = self.d

    def bande(self, off, x0, larg):
        """Texte de la source en off (jusqu'a $ff) en une bande de 16 lignes de larg octets (make_ecrans.chargement) :
        lettre c >= $40 : majuscule (16 px, 8 VBL), sinon minuscule c (10 px, 5 VBL) ; posee a la VBL t au bit x0 + 2 t."""
        self.code += [OP_BANDE] + self._l(off) + [x0, larg]
        minus = np.unpackbits(np.frombuffer(self.pol[:640], np.uint8)).reshape(16, 320)
        majus = np.unpackbits(np.frombuffer(self.pol[640:640 + 832], np.uint8)).reshape(16, 416)
        b = np.zeros((16, larg * 8), np.uint8)
        t, i = 0, off
        while self.d[i] != 0xFF:
            c = self.d[i]
            i += 1
            if c >= 0x40:
                gl, dur = majus[:, (c - 0x40) * 16:(c - 0x40) * 16 + 16], 8
            else:
                gl, dur = minus[:, c * 10:c * 10 + 10], 5
            x = x0 + 2 * t
            b[:, x:x + gl.shape[1]] |= gl
            t += dur
        self.sortie += np.packbits(b, axis=1).tobytes()

    def coult(self, table):  # (une seule ligne : valable pour toutes les lignes de l'image)
        """Table de couleurs [lignes][n] de valeurs $0RGB (None : rien), lues dans la source par renvoi (a une adresse
        paire permise, n'importe laquelle)."""
        t, ok = SRC.table_2(self.cur)
        lignes, n = len(table), len(table[0])
        self.code += [OP_COULT, lignes, n]
        self.cols = np.zeros((lignes, n), np.int32)
        memo = {}
        for y, row in enumerate(table):
            for k, c in enumerate(row):
                if c is None:
                    self.code += [0xFFFF, 0xFFFF]
                    continue
                c = int(c)
                if c not in memo:
                    a = struct.pack(">H", c)
                    memo[c] = next(p for p in t[a] if not p & 1)
                self.code += self._l(memo[c])
                self.cols[y, k] = c

    def reduit(self, w1, h1):
        """Image d'index + couleurs [ligne][index] -> (w1, h1), moyenne par surface (reduire.py) : self.rvb, self.cou."""
        from reduire import reduire
        self.code += [OP_REDUIT, w1, h1]
        h, w = self.img.shape
        rgb = np.zeros((h, w, 3), np.uint8)
        c = self.cols[np.arange(h)[:, None], self.img]
        rgb[..., 0], rgb[..., 1], rgb[..., 2] = ((c >> 8) & 15) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17
        self.rvb, self.cou = reduire(rgb, self.img != 0, w1, h1)

    def proche(self, cibles, seuil=110):
        """self.rvb -> image d'index : couverture > seuil : place de la cible la plus proche (cibles[ligne] : (place, y, k) :
        couleur self.cols[y][k], ou y = $ffff : couleur k de nous), sinon 0."""
        n = len(cibles[0])
        self.code += [OP_PROCHE, len(cibles), n, seuil] + [int(v) for row in cibles for t in row for v in t]
        h, w = self.cou.shape
        out = np.zeros((h, w), np.uint8)
        rvb = self.rvb.astype(np.int32)
        for y, row in enumerate(cibles):
            cc = []
            for pl, ys, k in row:
                c = k if ys == 0xFFFF else int(self.cols[ys, k])
                cc.append((((c >> 8) & 15) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17))
            cc = np.array(cc)
            d = ((rvb[y, :, None, :] - cc[None, :, :]) ** 2).sum(2)
            k = np.array([t[0] for t in row])[d.argmin(1)]
            m = self.cou[y] > seuil
            out[y][m] = k[m]
        self.img = out

    def sprites(self, ents, seuls=None):
        """Sprites de la source en une image 320 x 200 : valeur = registre de couleur - 16, 0 : rien (amiga_screen.render_sprites
        ; un sprite pair avec un impair attache au meme endroit : 4 bits)."""
        plat = []
        for spr, lst in sorted(ents.items()):
            for v0, v1, h0, att, adr in lst:
                plat += [spr, v0, v1, h0, 1 if att else 0, adr >> 16, adr & 0xFFFF]
        masque = sum(1 << k for k in (seuls if seuls is not None else range(8)))
        self.code += [OP_SPRITES, masque, len(plat) // 7] + plat
        im = np.zeros((200, 320), np.uint8)

        def lignes(e):
            h = e[1] - e[0]
            raw = np.frombuffer(self.d, ">u2", count=2 * h, offset=e[4]).reshape(h, 2).astype(int)
            bits = (raw[:, :, None] >> np.arange(15, -1, -1)) & 1
            return (bits[:, 0] | (bits[:, 1] << 1)).astype(np.uint8)
        for pair in range(4):
            pairs, impairs = ents.get(2 * pair, []), ents.get(2 * pair + 1, [])
            att = {(e[0], e[2]): e for e in impairs if e[3]}
            for spr, lst in ((2 * pair, pairs), (2 * pair + 1, impairs)):
                if not masque >> spr & 1:
                    continue
                for e in lst:
                    if spr % 2 and e[3]:
                        continue
                    px = lignes(e)
                    a = att.get((e[0], e[2])) if spr % 2 == 0 else None
                    if a is not None:
                        val, prem = px | (lignes(a)[:len(px)] << 2), 0
                    else:
                        val, prem = px, 4 * pair
                    y0, x0 = e[0] - 0x2C, e[2] - 0x81
                    for dy in range(len(val)):
                        y = y0 + dy
                        if 0 <= y < 200:
                            for dx in range(16):
                                x = x0 + dx
                                if 0 <= x < 320 and val[dy, dx]:
                                    im[y, x] = prem + val[dy, dx]
        self.img = im

    def mots(self):
        """Image + couleurs -> un mot par pixel : $8000 | couleur $0RGB, ou 0."""
        self.code += [OP_MOTS]
        h = self.img.shape[0]
        c = self.cols[np.arange(h)[:, None], self.img]
        self.sortie += np.where(self.img != 0, 0x8000 | c, 0).astype(">u2").tobytes()

    def fin(self):
        self.fin_sortie()
        self.code += [OP_FIN]


# --- fichiers simples --------------------------------------------------------------------------------------------------
def tables(r):
    import make_tables as mt
    d = open(os.path.join(DATA, "TABLES.BIN"), "rb").read()
    r.out("TABLES.BIN", d)
    mem = etat("titre1")                         # (disposition NTSC, en PAL aussi)
    r.src(mem)
    pos = 0
    for _, adr, n in mt.TABLES:
        if pos & 1:
            r.zero(1)
            pos += 1
        assert SRC.permis(mem)[adr:adr + n].all(), hex(adr)
        r.copie(adr, n)
        pos += n


def sons(r):
    banques = (("SONPLAIN", "plain", fichier(0x385D0)), ("SONFIN", "end", fichier(0x386B8)),
               ("SONINTRO", "intro", (1, 1)), ("SONPUITS", "well", fichier(0x38630)),
               ("SONCHAT", "castle", fichier(0x38698)), ("SONJET", "jetpack", fichier(0x386F8)))
    fd = os.environ.get("BEAST_FALCON_DATA") or os.path.join(FALCON, "build", "data")
    for nom, b, cle in banques:
        img = open(os.path.join(fd, f"sound_{b}.bin"), "rb").read()
        r.out(nom + ".BIN", img)
        r.blob(img, [cle])
        cor = open(os.path.join(fd, f"sound_{b}_patch.bin"), "rb").read()
        r.out(nom + ".COR", cor)
        r.lit(cor)


def sonprep(r, nom="SONPREP", banque=0x385D0):
    """SONPREP.BIN (make_sonprep.py, mixeur prepare de la plaine : morceaux 2-4), SONPREP1.BIN (ecran de titre : morceau
    1) : en-tete, cles, table des periodes et variantes en clair (nos decisions : adresses et longueurs dans la banque,
    hauteurs de base, longueurs, retours), puis chaque variante reechantillonnee depuis la banque du joueur (op_reech) ;
    SONPREPC.BIN / SONPREPJ.BIN : chateau et jetpack (banques SONCHAT, SONJET, morceaux 1-3) ; SONPREPA.BIN : arbre et
    puits (SONPUITS, morceaux 1-4 sans l'instrument $9d9a). Le meme fichier en NTSC et en PAL (les 2 octets qui different ne sont dans aucune note preparee)."""
    ref = open(os.path.join(DATA, nom + ".BIN"), "rb").read()
    r.out(nom + ".BIN", ref)
    nk, nv, nper = struct.unpack(">HHH", ref[4:10])
    cles = [struct.unpack(">IHIHHHH", ref[12 + 18 * k:30 + 18 * k]) for k in range(nk)]
    o_per = 12 + 18 * nk
    o_var = o_per + 2 * nper
    tete = o_var + 16 * nv
    cle_de = {}                                  # (variante -> cle : celles de sa table des periodes)
    for k, (_, _, _, _, ip, _, n) in enumerate(cles):
        for j in range(n):
            cle_de.setdefault(struct.unpack(">H", ref[o_per + 2 * (ip + j):o_per + 2 * (ip + j) + 2])[0], k)
    r.lit(ref[:tete])
    r.src(fichier(banque))                       # (la banque : l'image du lecteur depuis $500)
    for v in range(nv):
        don, n, _, base, _ = struct.unpack(">IIIHH", ref[o_var + 16 * v:o_var + 16 * v + 16])
        deb, lon, bdeb, blon = cles[cle_de[v]][:4]
        r.reech(deb, 2 * lon, bdeb, 2 * max(blon, 1), base, n)
    r.verifier_ici(nom)


# --- ecrans (make_ecrans.py) -----------------------------------------------------------------------------------------
def ecrans(r):
    import amiga_screen as a_s
    import make_assets as fa
    import make_ecrans as me
    titre1 = etat("titre1")
    # ecrans de chargement
    for nom, texte in me.CHARG_ECRANS.items():
        ref = open(os.path.join(DATA, f"CH{nom}.BIN"), "rb").read()
        r.out(f"CH{nom}.BIN", ref)
        _, fimg, dec = next(t for t in fa.LOAD_TXTS if t[0] == me.FALCON_TXT[texte])
        cle = (3, (int(fa.LOAD_IMAGES[fimg][:5], 16) - TABLE) // 8)
        mots = list(struct.unpack(">17H", ref[:34]))
        r.couleurs(mots, [cle, titre1])
        r.lit(ref[34:38])
        r.src(cle)
        r.plan(64, 224, 117, 5)
        fin = np.frombuffer(ref[38:38 + 117 * 14 * 8], ">u2").reshape(117, 14, 4).astype(int)
        bits = (fin[:, :, :, None] >> np.arange(15, -1, -1)) & 1
        idx = (bits * (1 << np.arange(4))[None, None, :, None]).sum(2).reshape(117, 224).astype(np.uint8)
        r.vers(idx)
        r.plans()
        r.src(fichier(0x385D8))
        r.police()
        r.src(cle)
        larg = struct.unpack(">H", ref[36:38])[0] if False else struct.unpack(">H", ref[34:36])[0]
        r.bande(fa.LOAD_TXT_OFFSET + dec, fa.LOAD_PUT - fa.LOAD_VISIBLE0, larg)
    # crane, felicitations : 5 plans ; palette du crane ramenee a 16 couleurs (make_ecrans.crane : la moyenne de chaque
    # boite, valeurs de nous)
    for nom, f in (("CRANE.BIN", fa.SKULL_FILE), ("FELIC.BIN", me.FELIC_FICHIER)):
        ref = open(os.path.join(DATA, nom), "rb").read()
        r.out(nom, ref)
        if nom == "CRANE.BIN":
            r.lit(ref[:32])
        else:
            r.couleurs(list(struct.unpack(">16H", ref[:32])), [titre1])
        r.src((3, (int(f[:5], 16) - TABLE) // 8))
        r.plan(0, 320, 200, 5)
        fin = np.frombuffer(ref[32:], ">u2").reshape(200, 20, 4).astype(int)
        bits = (fin[:, :, :, None] >> np.arange(15, -1, -1)) & 1
        r.vers((bits * (1 << np.arange(4))[None, None, :, None]).sum(2).reshape(200, 320).astype(np.uint8))
        r.plans()
    # logo, grand arbre, lune, gros dirigeable
    ref = open(os.path.join(DATA, "TITREL.BIN"), "rb").read()
    r.out("TITREL.BIN", ref)
    mem = open(os.path.join(fa.STATE, f"{fa.ATTRACT_STATE}.bin"), "rb").read()
    pals = a_s.line_palettes(mem, 0x27A58)
    r.src(fichier(0x385B0))
    r.plan(0, 672, fa.ATTRACT_TITLE_H, 3)
    r.crop(336, 0, 336, fa.ATTRACT_LOGO_H)
    p2 = r.img.copy()
    y0, x0, x1 = fa.ATTRACT_BY
    # "by" efface, sauf le trait du logo (y0-116, 119- : x0-x1 ; 117-118 : a partir de 132)
    for ya, yb, xa in ((y0, 117, x0), (117, 119, max(x0, 132)), (119, fa.ATTRACT_LOGO_H, x0)):
        r.effacer(xa, ya, x1 - xa, yb - ya)
        p2[ya:yb, xa:x1] = 0
    assert (r.img == p2).all()
    ys, xs = np.nonzero(p2)
    sy0, sx0 = int(ys.min()), int(xs.min())
    h0, w0 = int(ys.max()) + 1 - sy0, int(xs.max()) + 1 - sx0
    r.crop(sx0, sy0, w0, h0)
    r.src(titre1)
    r.coult([[None] + [pals[sy0 + y][k] for k in range(1, 8)] for y in range(h0)])
    w, h = round(w0 * me.LOGO_ECHELLE), round(h0 * me.LOGO_ECHELLE)
    r.reduit(w, h)
    cibles, lignes = [], []
    for y in range(h):
        sy = min(h0 - 1, int(round(y / me.LOGO_ECHELLE)))
        cibles.append([(me.CIEL_AAA_PLACE, 0xFFFF, 0xAAA)] + [(11 + j, sy, 3 + j) for j in range(5)])
    r.proche(cibles)
    xc = (320 - w) // 2
    x, dx = xc & ~15, xc - (xc & ~15)
    ng = (dx + w + 15) // 16
    r.boite(16 * ng, h, dx, 0)
    entete = ref[:10]
    r.lit(entete)
    mots = list(struct.unpack(f">{me.BANDE * 8}H", ref[10:10 + 16 * me.BANDE]))
    r.couleurs(mots, [titre1])
    r.mp()
    r.verifier_ici("logo")
    # arbre
    etat_, y0, y1, x0, x1 = fa.ATTRACT_TREE
    cle = etat(etat_)
    mem = open(os.path.join(fa.STATE, f"{etat_}.bin"), "rb").read()
    pals2 = a_s.line_palettes(mem, 0x27A58)
    r.src(cle)
    ents = {k: [tuple(e) for e in v] for k, v in fa.SPRITE_ENTRIES[(etat_, 0x27A58)].items()}
    r.sprites(ents)
    xw = a_s.WINDOW[0]
    r.crop(xw + x0, y0, x1 - x0, y1 - y0)
    im = r.img
    r.coult([[None if not (im[yy] == v).any() else pals2[y0 + yy][16 + v] for v in range(16)] for yy in range(y1 - y0)])
    mots, alpha = fa.sprite_crop(etat_, y0, y1, x0, x1, cop=0x27A58)
    coul = sorted({int(c) for c in mots[alpha]}, key=lambda c: -int((mots[alpha] == c).sum()))
    hh, ww = round((y1 - y0) * me.ARBRE_ECHELLE), round((x1 - x0) * me.ARBRE_ECHELLE)
    r.reduit(ww, hh)
    ou = {}
    for c in coul:
        yy, vv = next((yy, vv) for yy in range(y1 - y0) for vv in range(1, 16) if r.cols[yy, vv] == c)
        ou[c] = (yy, vv)
    r.proche([[(9 + k, ou[c][0], ou[c][1]) for k, c in enumerate(coul)]] * hh)
    w_ = (ww + 15) // 16
    r.boite(16 * w_, hh, 0, 0)
    pos = 10 + 16 * me.BANDE + (16 * ng // 16) * h * 10
    r.lit(ref[pos:pos + 6])
    r.couleurs(list(struct.unpack(">3H", ref[pos + 6:pos + 12])), [cle])
    r.masque()
    r.plans()
    r.verifier_ici("arbre")
    # lune et gros dirigeable
    y0, y1, x0, x1 = fa.SPRITES_SKY["moon"]
    etat2, ya, yb, xa, xb, numeros = fa.BIG_AIRSHIP
    objets = [("chip_v2", y0, y1, x0, x1, None, x0 + fa.SKY_SHIFT_X), (etat2, ya, yb, xa, xb, numeros, 0)]
    r.lit(struct.pack(">H", len(objets)))
    for e_, y0, y1, x0, x1, nums, xe in objets:
        cle = etat(e_)
        mem = open(os.path.join(fa.STATE, f"{e_}.bin"), "rb").read()
        pals3 = a_s.line_palettes(mem, 0x1EE66)
        r.src(cle)
        r.sprites({k: [tuple(e) for e in v] for k, v in fa.SPRITE_ENTRIES[(e_, 0x1EE66)].items()}, nums)
        r.crop(xw + x0, y0, x1 - x0, y1 - y0)
        im = r.img
        r.coult([[None if not (im[yy] == v).any() else pals3[y0 + yy][16 + v] for v in range(16)] for yy in range(y1 - y0)])
        r.lit(struct.pack(">4H", x1 - x0, y1 - y0, xe, y0))
        r.mots()


# --- objets de la plaine (make_objets.py) ---------------------------------------------------------------------------
def memoire(nom):
    """Nom d'une source dans make_objets.source : 'f385f0' : fichier de la table, sinon un etat."""
    if nom[0] == "f" and nom[1:].startswith("3"):
        return fichier(int(nom[1:], 16))
    return etat(nom)


def poser_source(r, desc):
    """Construit l'image de la source decrite par make_objets.source (ou make_souter.source)."""
    import amiga_screen as a_s
    import make_assets as fa
    nom, genre, *p = desc
    delta = 0
    if nom[0] == "c" and nom[1:].isdigit():      # (memoire du chateau en zone z : make_assets.castle_mem)
        z = int(nom[1:])
        if z in (8, 9):
            nom = fa.JET_STATE if z == 8 else fa.JET9_STATE
        else:
            _, _, _, fn, a0 = next(c for c in fa.CREATURES_CH if c[0] == z)
            n = os.path.getsize(os.path.join(JEU, fn))
            if a0 <= p[0] < a0 + n:
                nom, delta = "f" + fn[:5], -a0
            else:
                nom = fa.CREATURES_CH_STATE
    r.src(memoire(nom))
    if genre == "spr":
        off, bandes, pas_b, sprites, pas_a, lignes, retourne, *boite = p
        r.spr(off + delta, bandes, pas_b, sprites, pas_a, lignes)
        if boite:
            r.boite(*boite[0])
        if retourne:
            r.flip()
    elif genre == "plan":
        off, w, h, np_, rowst, pst, boite = p
        r.plan(off + delta, w, h, np_, rowst, pst)
        if boite:
            r.boite(*boite)
    else:
        y0, y1, x0, x1, num = p
        r.sprites({k: [tuple(e) for e in v] for k, v in fa.SPRITE_ENTRIES[(nom, 0x1EE66)].items()}, num)
        r.crop(a_s.WINDOW[0] + x0, y0, x1 - x0, y1 - y0)


def index_plans(b, h, w):
    """Octets de plans [h][w groupes][4 mots] -> index (h, 16 w)."""
    m = np.frombuffer(b, ">u2", count=h * w * 4).reshape(h, w, 4).astype(int)
    bits = (m[:, :, :, None] >> np.arange(15, -1, -1)) & 1
    return (bits * (1 << np.arange(4))[None, None, :, None]).sum(2).reshape(h, 16 * w).astype(np.uint8)


def entete_blocs(r, ref):
    n = struct.unpack(">L", ref[:4])[0] // 4
    offs = list(struct.unpack(f">{n}L", ref[:4 * n])) + [len(ref)]
    r.lit(ref[:4 * n])
    return offs


def objets(r, fin=False, pp2p=False):
    """OBJETS.BIN, OBJFIN.BIN ; pp2p : OBJ2P.BIN, OBJF2P.BIN (BEAST2P : memes images dans la palette 2 + 2 de PP2P.BIN)."""
    import make_objets as mo
    import make_assets as ma
    nom = ("OBJF2P.BIN" if fin else "OBJ2P.BIN") if pp2p else "OBJFIN.BIN" if fin else "OBJETS.BIN"
    ref = open(os.path.join(DATA, nom), "rb").read()
    r.out(nom, ref)
    mo.FIN, mo.PP2P, mo.DONNEES = fin, pp2p, DATA
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    try:
        blocs, cst, imgs = mo.construire()
    finally:
        sys.stdout = sortie
        mo.PP2P = False                  # (make_objets.pp2p_palette change ces globales)
        mo.PLACES_ARBRES = range(9, 16)
        mo.F_PLACE[:] = np.arange(16) + 8
    offs = entete_blocs(r, ref)
    d = dict(blocs)
    r.lit(d["IMG"])
    r.zero(offs[1] - offs[0] - len(d["IMG"]))
    data = d["DATA"]
    pos = 0
    for k, e in enumerate(struct.iter_unpack(">HHL4Lhh", d["IMG"])):
        w, h, om, *ov, dx, dy = e
        poser_source(r, imgs.sources[k])
        r.crop(dx, dy, 16 * w, h)
        r.sauve_img()
        for o in dict.fromkeys(ov):
            if o == pos:
                r.vers(index_plans(data[o:], h, w))
                r.plans()
                pos += 8 * w * h
                r.reprend()
        assert om == pos, (k, om, pos)
        r.masque()
        pos += 2 * (w + 2) * h
    r.zero(offs[2] - offs[1] - len(data))
    r.verifier_ici("images")
    st = (["statue", ma.ZONE4_STATE, "etat7"] if not fin else [ma.PF_STATE])
    cles = [etat(x) for x in st] + [etat("chip")]
    for k in range(2, len(blocs)):
        n, b = blocs[k]
        if n == "PALS":
            r.couleurs(list(struct.unpack(f">{len(b) // 2}H", b)), cles)
        elif n == "PP":
            np_ = struct.unpack(">H", b[:2])[0]
            r.lit(b[:6])
            r.couleurs(list(struct.unpack(f">{7 * np_}H", b[6:6 + 14 * np_])), cles)
            r.lit(b[6 + 14 * np_:])
        else:
            r.blob(b, cles)
        r.zero(offs[k + 1] - offs[k] - len(b))
    r.verifier_ici("tables")


# --- plaine (make_plaine.py) ------------------------------------------------------------------------------------------
def plaine(r):
    import compacte
    import make_plaine as mp
    brut = open(os.path.join(DATA, "PLAINM8.BIN"), "rb").read()
    ref = compacte.compacter("plaine", brut)
    r.out("PLAINM8.BIN", ref)
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    blocs, (fond, _, carte_z, tuiles_z, pal, carte_r, _) = mp.construire(6, 8, mp.FEUILLES)
    sys.stdout = sortie
    d = dict(blocs)
    offs = entete_blocs(r, ref)
    chip = etat("chip")
    # FOND : version 0 de chaque ligne, les versions 1-15 nulles (recalculees au chargement)
    r.src(chip)
    r.plan(0x74480, 640, 200, 3, 80, 0x3E80)
    fv = np.frombuffer(d["FOND"], ">u2").reshape(200, 16, 40, 4).astype(int)
    bits = (fv[:, 0, :, :, None] >> np.arange(15, -1, -1)) & 1
    r.vers((bits * (1 << np.arange(4))[None, None, :, None]).sum(2).reshape(200, 640).astype(np.uint8))
    r.plans(4, 15 * 320)
    r.lit(d["PHASES"])
    r.src(fichier(0x385F8))
    n_carte = len(d["CARTE"])
    r.copie(0, n_carte)
    r.zero(offs[3] - offs[2] - n_carte)
    r.verifier_ici("fond, carte")
    # tuiles de rendu, la carte de rendu en memoire, le mur
    n0 = len(open(os.path.join(JEU, "38600.bin"), "rb").read()) // 300
    r.src(fichier(0x38600))
    r.calcule(OP_TUILES, 0, 0, n0, 0)            # (d'abord : les tuiles de la source)
    r.src(etat(mp.ZONE4_ETAT))
    t0, t1 = mp.ZONE4_TUILES
    a = 0x46300 + 300 * t0
    r.calcule(OP_TUILES, a >> 16, a, t1 - t0, 1)
    r.src(fichier(0x385F8))
    r.calcule(OP_PAIRES, n_carte // mp.RANGEES, mp.RANGEES, t0, t1, mp.ZONE4_COL, n0)
    r.src(chip)
    r.plan(0x5BAC0, 672, 200, 3, 84, 0x41A0)
    r.crop(0, mp.MUR_Y, 320, mp.MUR_H)
    r.calcule(OP_PIC_MUR)
    # couleur des trous remplis de chaque ligne : places 1 et 2, seuil de la trame (decision de make_plaine.trous_trame ;
    # le mur : la place 1)
    tt = mp.trous_trame(fond, pal)
    nt = len(d["TTYPES"]) // 50
    r.calcule(OP_TTP, nt, 6, 8, mp.FEUILLES, mp.MUR_Y, mp.MUR_H, *[t[0] for t in tt], *[t[1] for t in tt], *[t[2] for t in tt],
              n=len(d["TTYPES"]))
    r.calcule(OP_TDP, n=len(d["TDATA"]))
    r.verifier_ici("TTYPES, TDATA")
    r.couleurs(list(struct.unpack(f">{len(d['PAL']) // 2}H", d["PAL"])), [chip, etat("chip_arbre")])
    r.verifier_ici("PAL")
    r.calcule(OP_CODEP, n=len(d["CODE"]))
    r.zero(offs[7] - offs[6] - len(d["CODE"]))
    r.calcule(OP_CTAB, n=len(d["CTAB"]))
    r.verifier_ici("CODE, CTAB")
    r.calcule(OP_CARTER, n=len(d["CARTER"]))
    r.zero(offs[9] - offs[8] - len(d["CARTER"]))
    r.couleurs(list(struct.unpack(f">{len(d['PALPF']) // 2}H", d["PALPF"])), [etat(mp.PF_ETAT), chip, etat("chip_arbre")])
    r.zero(offs[10] - offs[9] - len(d["PALPF"]))
    pp2p(r, chip)
    r.calcule(OP_LIBERE)


def pp2p(r, chip):
    """PP2P.BIN (BEAST2P, make_pp2p.py) : en-tete, PAL et PALPF par renvoi, fond de chip tramee (decisions), puis la carte et les
    tuiles en 2 plans faites par le moteur depuis les tuiles et la carte de rendu de PLAINM8.BIN encore en memoire
    (operation pp2p : carte de rendu, colonnes >= COL_B renumerotees ; tuiles des paires, couleurs f tramees par region)."""
    import make_pp2p as mpp
    import make_plaine as mp
    ref = open(os.path.join(DATA, "PP2P.BIN"), "rb").read()
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    try:
        mpp.main([DATA, os.devnull])
    finally:
        sys.stdout = sortie
    i = mpp.INFO
    r.out("PP2P.BIN", ref)
    y0, y1 = struct.unpack(">2H", ref[:4])
    nl = y1 - y0
    r.lit(ref[:24])
    r.couleurs(list(struct.unpack(f">{16 * nl}H", ref[24:24 + 32 * nl])), [chip, etat("chip_arbre")])
    r.couleurs(list(struct.unpack(f">{16 * nl}H", ref[24 + 32 * nl:24 + 64 * nl])),
               [etat(mp.PF_ETAT), chip, etat("chip_arbre")])
    r.verifier_ici("palettes")
    # fond des lignes y0-y1 : celui de chip (index de la source -> place de make_pp2p, unique sur chaque ligne), tramee
    r.src(chip)
    r.plan(0x74480, 640, 200, 3, 80, 0x3E80)
    r.crop(0, y0, 640, nl)
    am, idx, tables = r.img, i["idx"], []
    for y in range(nl):
        row = [(0, 0, 0)] * 8
        for c in range(8):
            pl = np.unique(idx[y0 + y][np.arange(640)[am[y] == c] % 320])
            assert len(pl) <= 1, (y0 + y, c, pl)
            if len(pl) and int(pl[0]):
                row[c] = i["trames"][y0 + y][int(pl[0])]
        tables.append(row)
    r.trame(0, y0, tables)
    r.plans(2)
    r.verifier_ici("fond")
    tab = [va | (vb << 4) | (k << 8) for reg in ("A", "B") for va, vb, k in i["tables"][reg]]
    r.calcule(OP_PP2P, i["n"], mpp.COL_B, len(i["b"]), *i["b"], *tab, n=len(ref) - i["ent"])


# --- 2 + 2 plans : herbe et mur, ecran de titre (make_mur2p.py, make_titre2p.py, make_arbre2p.py) ----------------------
def deux_plus_deux(r):
    """MUR2P.BIN, TITRE2D.BIN, ARBRE2P.BIN : images de la source (fond et mur de chip, logo comme TITREL.BIN, sprites du
    dirigeable et du grand arbre), tramees par l'operation trame avec les decisions des generateurs (trios, seuils) ;
    palettes par renvoi aux sources."""
    import amiga_screen as a_s
    import make_assets as fa
    import make_arbre2p as ma2
    import make_ecrans as me
    import make_mur2p as mm
    import make_plaine as mp
    import make_titre2p as mt
    chip, titre1 = etat("chip"), etat("titre1")
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    os.environ["DEVANT"] = "1"
    mt.DEVANT = True
    plainm8 = os.path.join(DATA, "PLAINM8.BIN")
    _, (_, _, trio_mur, _, mur) = mm.construire(plainm8)
    _, (_, ciel, trios, logo, l2, tl, lx, ly0, _, _) = mt.construire(DATA)
    _, (idx_pl, pal_pl, _, _, varbre, ty, trios_a) = ma2.construire(DATA)
    sys.stdout = sortie
    mem = open(os.path.join(fa.STATE, "chip.bin"), "rb").read()
    pals = a_s.line_palettes(mem, 0x1EE66)       # (couleur de l'index i du fond : 0, sinon 8 + i ; make_plaine.charger)
    mur_pal = mp.charger_mur()[1]

    def coul_fond(y, i):
        return pals[y][0] if i == 0 else pals[y][8 + i]

    # MUR2P.BIN : LUT de l'herbe (nombres), PAL, plans 2-3 du mur, PALPF
    ref = open(os.path.join(DATA, "MUR2P.BIN"), "rb").read()
    r.out("MUR2P.BIN", ref)
    n_l = 16 * (mp.H - mm.Y0)
    r.lit(ref[:n_l])
    r.couleurs(list(struct.unpack(f">{n_l}H", ref[n_l:3 * n_l])), [chip, etat("chip_arbre")])
    r.src(chip)
    r.plan(0x5BAC0, 672, 200, 3, 84, 0x41A0)
    r.crop(0, mp.MUR_Y, 320, mp.MUR_H)
    r.trame(0, 0, [[(0, 0, 0)] + [mm.choix(mur_pal[y][i], trio_mur) for i in range(1, 8)] for y in range(mp.MUR_H)])
    r.plans(2)
    r.verifier_ici("mur")
    p = 3 * n_l + 4 * 20 * mp.MUR_H
    r.couleurs(list(struct.unpack(f">{n_l}H", ref[p:p + 2 * n_l])), [etat(mp.PF_ETAT), chip, etat("chip_arbre")])
    # TITRE2D.BIN : en-tete, PAL, nuages (fond de chip, lignes 0-96), logo (comme TITREL.BIN), 0 objet, dirigeable devant
    ref = open(os.path.join(DATA, "TITRE2D.BIN"), "rb").read()
    r.out("TITRE2D.BIN", ref)
    B = mt.BANDE
    r.lit(ref[:8])
    etat_d, ya, yb, xa, xb, numeros = fa.BIG_AIRSHIP
    r.couleurs(list(struct.unpack(f">{16 * B}H", ref[8:8 + 32 * B])), [chip, titre1, etat(etat_d)])
    r.src(chip)
    r.plan(0x74480, 640, 200, 3, 80, 0x3E80)
    r.crop(0, 0, 320, B)
    r.trame(0, 0, [[mm.choix(coul_fond(y, i), trios[y]) for i in range(8)] for y in range(B)])
    r.double()
    r.plans(2)
    r.verifier_ici("nuages")
    # logo : les operations de TITREL.BIN (ecrans), jusqu'a l'image des places
    amem = open(os.path.join(fa.STATE, f"{fa.ATTRACT_STATE}.bin"), "rb").read()
    apals = a_s.line_palettes(amem, 0x27A58)
    r.src(fichier(0x385B0))
    r.plan(0, 672, fa.ATTRACT_TITLE_H, 3)
    r.crop(336, 0, 336, fa.ATTRACT_LOGO_H)
    p2 = r.img.copy()
    y0_, x0_, x1_ = fa.ATTRACT_BY
    for ya_, yb_, xa_ in ((y0_, 117, x0_), (117, 119, max(x0_, 132)), (119, fa.ATTRACT_LOGO_H, x0_)):
        r.effacer(xa_, ya_, x1_ - xa_, yb_ - ya_)
        p2[ya_:yb_, xa_:x1_] = 0
    ys, xs = np.nonzero(p2)
    sy0, sx0 = int(ys.min()), int(xs.min())
    h0, w0 = int(ys.max()) + 1 - sy0, int(xs.max()) + 1 - sx0
    r.crop(sx0, sy0, w0, h0)
    r.src(titre1)
    r.coult([[None] + [apals[sy0 + y][k] for k in range(1, 8)] for y in range(h0)])
    w, h = round(w0 * me.LOGO_ECHELLE), round(h0 * me.LOGO_ECHELLE)
    r.reduit(w, h)
    cibles = []
    for y in range(h):
        sy = min(h0 - 1, int(round(y / me.LOGO_ECHELLE)))
        cibles.append([(me.CIEL_AAA_PLACE, 0xFFFF, 0xAAA)] + [(11 + j, sy, 3 + j) for j in range(5)])
    r.proche(cibles)
    xc = (320 - w) // 2
    ng = (xc - (xc & ~15) + w + 15) // 16
    r.boite(16 * ng, h, xc - (xc & ~15), 0)
    # couleur de chaque place sur chaque ligne (make_titre2p.lire_logo : 8-15 du bandeau de TITREL.BIN, sinon le ciel)
    tl_ref = open(os.path.join(DATA, "TITREL.BIN"), "rb").read()
    lp = [[mm.de_ste(v) for v in struct.unpack(">8H", tl_ref[10 + 16 * y:26 + 16 * y])] for y in range(B)]
    pal_ciel = mm.lire_pal(plainm8)

    def coul_logo(y, pl):
        return lp[y][pl - 8] if pl >= 8 else pal_ciel[y][pl]
    r.trame(lx, ly0, [[(0, 0, 0)] + [mm.choix(coul_logo(ly0 + y, pl), tl) for pl in range(1, 16)] for y in range(h)])
    r.plans(2)
    r.lit(struct.pack(">H", 0))
    r.verifier_ici("logo")
    gx, gy, gim = mt.lire_objets_ciel(os.path.join(DATA, "TITREL.BIN"))[1]
    gcoul = sorted({int(c) for c in gim[gim >= 0].flat})
    hh, ww = gim.shape
    g0, gn = gx // 16, (gx % 16 + ww + 15) // 16
    r.lit(struct.pack(">4H", gy, hh, g0, gn))
    r.src(etat(etat_d))
    r.sprites({k: [tuple(e) for e in v] for k, v in fa.SPRITE_ENTRIES[(etat_d, 0x1EE66)].items()}, numeros)
    r.crop(a_s.WINDOW[0] + xa, ya, xb - xa, yb - ya)
    vd = np.zeros(gim.shape, np.uint8)            # (valeur w = rang de la couleur : make_titre2p, DEVANT)
    for k, c in enumerate(gcoul):
        vd[gim == c] = 1 + k
    r.vers(vd)
    r.boite(16 * gn, hh, gx % 16, 0)
    r.plans(2)
    # ARBRE2P.BIN : en-tete, PAL, decor des lignes 85-174 (fond de chip, 4 plans), grand arbre (sprites, 2 plans)
    ref = open(os.path.join(DATA, "ARBRE2P.BIN"), "rb").read()
    r.out("ARBRE2P.BIN", ref)
    Y0, NL, tw, th, _ = struct.unpack(">5H", ref[:10])
    r.lit(ref[:10])
    etat_a, ay0, ay1, ax0, ax1 = fa.ATTRACT_TREE
    r.couleurs(list(struct.unpack(f">{16 * NL}H", ref[10:10 + 32 * NL])), [chip, etat(etat_a)])
    r.src(chip)
    r.plan(0x74480, 640, 200, 3, 80, 0x3E80)
    r.crop(0, Y0, 320, NL)
    am = r.img
    tables = []
    for y in range(NL):
        row = [(0, 0, 0)] * 8
        for i in range(8):
            pl = np.unique(idx_pl[Y0 + y][am[y] == i])
            assert len(pl) <= 1, (Y0 + y, i, pl)
            if len(pl):
                row[i] = mm.choix(pal_pl[Y0 + y][int(pl[0])], trios_a[Y0 + y], ma2.TMAX, exacte=True)
        tables.append(row)
    r.trame(0, Y0, tables)
    r.double()
    r.plans(4)
    r.verifier_ici("decor")
    r.src(etat(etat_a))
    r.sprites({k: [tuple(e) for e in v] for k, v in fa.SPRITE_ENTRIES[(etat_a, 0x27A58)].items()})
    r.crop(a_s.WINDOW[0] + ax0, ay0, ax1 - ax0, ay1 - ay0)
    r.vers(varbre)
    r.boite(16 * (tw + 2), th, 16, 0)
    r.plans(2)


# --- souterrains, chateau, jetpack (make_souter.py) ------------------------------------------------------------------
def images_souter(r, img):
    """Bloc IMG : repertoire (16 octets par image), plans puis masque de chaque image."""
    import make_souter as ms
    nb = struct.unpack(">L", img[4:8])[0] // 16
    r.lit(img[:16 * nb])
    for k, e in enumerate(struct.iter_unpack(">HHLLhh", img[:16 * nb])):
        w, h, op, om, dx, dy = e
        poser_source(r, ms.SOURCES[k])
        r.crop(dx, dy, 16 * w, h)
        r.vers(index_plans(img[op:], h, w))
        r.plans()
        r.masque()


def fond_souter(r, f, cle):
    """Bloc FOND : PAD lignes nulles, la version 0 (40 groupes par ligne : le motif de 320 px deux fois), les versions 1-15
    nulles, PAD lignes nulles."""
    import make_souter as ms
    r.src(cle)
    r.plan(0, 320, ms.FH, 3)
    bits = np.frombuffer(f, ">u2", count=ms.FH * 40 * 4, offset=ms.PAD * ms.FOND_LIGNE).reshape(ms.FH, 40, 4).astype(int)
    b = (bits[:, :20, :, None] >> np.arange(15, -1, -1)) & 1
    r.vers((b * (1 << np.arange(4))[None, None, :, None]).sum(2).reshape(ms.FH, 320).astype(np.uint8))
    r.double()
    r.zero(ms.PAD * ms.FOND_LIGNE)
    r.plans()
    r.zero(15 * ms.FH * ms.FOND_LIGNE + ms.PAD * ms.FOND_LIGNE)


def souter(r, nom, jet=False, chateau=False):
    import compacte
    import make_assets as ma
    import make_souter as ms
    ms.ZONES_DIR = os.path.join(DATA, "..", "byod", "zones")
    os.makedirs(ms.ZONES_DIR, exist_ok=True)
    brut = open(os.path.join(DATA, nom), "rb").read()
    ref = compacte.compacter("souter", brut)
    r.out(nom, ref)
    sortie = sys.stdout
    sys.stdout = open(os.devnull, "w")
    blocs = ms.chateau_blocs(jet=jet) if chateau else ms.construire_suite(6, True)
    sys.stdout = sortie
    offs = entete_blocs(r, ref)
    noms = [b for b, _ in blocs]
    d = dict(blocs)
    pad = lambda k: r.zero(offs[k + 1] - offs[k] - len(blocs[k][1]))  # noqa: E731

    def jeu_tuiles(k0, suffixe, cle, off, n, carte):
        """Les 7 blocs d'un jeu de tuiles, a partir du bloc k0."""
        if not d["CARTE" + suffixe]:
            for k in range(k0, k0 + 7):
                pad(k)
            return
        r.src(cle)
        r.calcule(OP_TUILES, off >> 16, off, n, 0)
        if n < 256:
            r.calcule(OP_TUILES, 0, 0, 256 - n, 2)
        r.calcule(OP_REMPLIR, 6)
        carte()
        pad(k0)
        c = d["TTYPES" + suffixe], d["TDATA" + suffixe], d["CODE" + suffixe], d["CTAB" + suffixe], d["LMASK" + suffixe], d["CDEB" + suffixe]
        r.calcule(OP_TTS, n=len(c[0]))
        pad(k0 + 1)
        for j, (op, x) in enumerate(zip((OP_TDS, OP_CODES, OP_CTAB, OP_LMASK, OP_CDEB), c[1:])):
            r.calcule(op, n=len(x))
            pad(k0 + 2 + j)
        r.calcule(OP_LIBERE)
        r.verifier_ici("tuiles" + suffixe)

    if chateau:
        cj = fichier(0x38688)

        def carte():
            if jet:
                r.src(fichier(0x386E8))
                r.blocs(0, ms.JET_COLS, ms.JET_RANGEES, ms.JET_RANGEES, ms.RANGEES - ms.JET_RANGEES)
            else:
                r.src(fichier(0x38680))
                r.copie(0, ms.RANGEES * ms.COLS)
            r.zero(ms.COLS_D * ms.RANGEES)       # (bordure vide)
        def carte_b():
            r.zero(ms.COLS_G * ms.RANGEES)
            carte()
        jeu_tuiles(0, "", cj, 0, 256, carte_b)
    else:
        def carte1():
            r.lit(bytes([0x18]) * (ms.COLS_G * ms.RANGEES))
            r.src(etat(ms.ETAT_ARBRE))
            r.copie(0x44E00, ms.RANGEES * ms.COLS)
            r.zero(ms.COLS_D * ms.RANGEES)
        jeu_tuiles(0, "", etat(ms.ETAT_ARBRE), 0x46300, 256, carte1)
    r.verifier_ici("premier jeu")
    k_f = noms.index("FOND")
    pad_f = offs[k_f + 1] - offs[k_f] - len(d["FOND"])
    fj = fichier(0x386F0) if jet else fichier(0x38678) if chateau else fichier(0x38610)
    fond_souter(r, d["FOND"], fj)
    r.zero(pad_f)
    r.verifier_ici("FOND")
    pal = list(struct.unpack(">48H", d["PAL"]))
    zs = [etat("welcome")] if chateau else [etat(ms.ETAT_ARBRE)]
    r.couleurs(pal, zs + [etat("titre1")])
    pad(k_f + 1)
    r.verifier_ici("PAL")
    images_souter(r, d["IMG"])
    pad(k_f + 2)
    r.verifier_ici("IMG")
    cles = ([etat(ma.CREATURES_CH_STATE), etat(ma.JET_STATE), etat(ma.JET9_STATE), etat("chip")] if chateau else
            [etat(ms.ETAT_ARBRE), etat(ms.ETAT_Z2), etat(ma.CREATURES_Z3_STATE), etat("chip")])
    for k_, n_ in ((3, "MORT"), (4, "CREA"), (5, "ENB")):
        r.blob(d[n_], cles)
        pad(k_f + k_)
    apal = d["APAL"]
    r.couleurs(list(struct.unpack(f">{len(apal) // 2}H", apal)), cles + [etat("welcome")])
    pad(k_f + 6)
    r.blob(d["SAUT"], [etat("chip")])
    pad(k_f + 7)
    r.verifier_ici("tables")
    k2 = noms.index("CARTE2")
    if d["CARTE2"]:
        def carte2():
            r.zero(ms.COLS_G * ms.RANGEES)
            r.src(etat(ms.ETAT_PUITS))
            r.copie(0x44E00, ms.RANGEES * ms.COLS)
            r.zero(ms.COLS_D * ms.RANGEES)
        jeu_tuiles(k2, "2", etat(ms.ETAT_Z2), 0x46300, ms.TUILES_Z2, carte2)
    else:
        for k in range(k2, k2 + 7):
            pad(k)


# --- images PhotoChrome de l'intro (make_intro.py, make_pcs.py) --------------------------------------------------------
def intro(r):
    import make_assets as fa
    import make_intro as mi
    pals = mi.palettes_intro()
    pieces = {"psy": 2, "refl": 3, "titre": 4}
    for nom, fich in (("psy", "PSY.PCS"), ("refl", "REFL.PCS"), ("titre", "TITRE.PCS")):
        ref = open(os.path.join(DATA, fich), "rb").read()
        r.out(fich, ref)
        r.src((1, pieces[nom]))
        r.plan(0, 320, 200, 5)
        r.src((1, 0))                            # (les palettes : dans le chargeur)
        r.coult([list(pals[nom])])
        r.calcule(OP_RVB)
        r.calcule(OP_PCSX, 320, 200, 1, n=len(ref))   # (make_pcs.convertir_exact : ces couleurs existent sur le STE)
    ref = open(os.path.join(DATA, "TABLEAU.PCS"), "rb").read()
    r.out("TABLEAU.PCS", ref)
    # le tableau du joueur (BMP de 640 x 400) : conversion complete (k-moyennes) ; celui des disques : les valeurs finales des
    # variables de chaque ligne, calculees ici (make_pcs.convertir, VALS : le meme pour tous les joueurs), le moteur ne fait
    # que le dernier passage (choix des pixels, diffusion d'erreur ; 6,5 min -> quelques secondes)
    import make_pcs
    os.environ["BEAST_TABLEAU"], ancien = "/inexistant", os.environ.get("BEAST_TABLEAU")
    try:
        img = mi.source("tableau")
    finally:
        if ancien is None:
            del os.environ["BEAST_TABLEAU"]
        else:
            os.environ["BEAST_TABLEAU"] = ancien
    make_pcs.VALS = []
    make_pcs.convertir(img)
    vals, make_pcs.VALS = make_pcs.VALS, None
    mots = [int(sum((int(v[k]) // make_pcs.NIV) << sh for k, sh in zip(range(3), (8, 4, 0)))) for val in vals for v in val]
    r.code += [OP_SI_BMP]
    r.code += [OP_BMP, 320, 240]
    k0 = len(r.code)
    r.calcule(OP_PCS, 320, 240, 20, n=0)         # (le BMP : sa conversion complete)
    r.code += [OP_SAUTE]
    k = len(r.code)
    r.code += [0]
    assert k - k0 == 5                           # (op_si_bmp saute OP_BMP w h, OP_PCS w h sy, OP_SAUTE n : 9 mots)
    r.src((1, 5))
    r.code += [OP_PLAN] + r._l(0) + [640, 400, 4, 80] + r._l(80 * 400)
    r.src((1, 0))
    a = fa.INTRO_PAINTING_PAL - fa.INTRO_LOADER
    pal = struct.unpack(">16H", r.d[a:a + 32])
    r.img = np.zeros((1, 1), np.uint8)
    r.coult([list(pal)])
    r.code += [OP_REDUIT_O, 320, 240]
    r.calcule(OP_PCSP, 320, 240, 20, *mots, n=len(ref))
    r.code[k] = len(r.code) - k - 1             # (le BMP : apres la conversion, jusqu'a la fin)


def tables_pcs(sortie):
    """pcs_tables.i : les tables de make_pcs.py (variables, leur couleur, domaines), constantes de nous."""
    import make_pcs as mc
    nv = len(mc.VARS)
    assert nv < 128
    lg = [f"PCS_NV\tequ\t{nv}", "\tsection\tdata", "pcs_a:"]
    for x in range(mc.LARGEUR):
        lg.append("\tdc.b\t" + ",".join(str(int(v)) for v in mc.A[x]))
    lg.append("pcs_ax:\t\t; idem, PCS_NV : indice interdit (convertir_exact, AX)")
    for x in range(mc.LARGEUR):
        lg.append("\tdc.b\t" + ",".join(str(int(v)) for v in mc.AX[x]))
    lg.append("pcs_vc:\t\t; couleur de chaque variable")
    lg.append("\tdc.b\t" + ",".join(str(v[-1]) for v in mc.VARS))
    lg.append("\teven")
    lg.append("pcs_dom:\t\t; premier pixel, nombre de pixels")
    for d in mc.DOM:
        assert len(d) == 0 or list(d) == list(range(d[0], d[-1] + 1))
        lg.append(f"\tdc.w\t{int(d[0]) if len(d) else 0},{len(d)}")
    vid = lambda *v: mc.VID.get(v, -1)            # noqa: E731
    lg.append("pcs_vp:\t\t; [palette 3][couleur 14]")
    for p in range(3):
        lg.append("\tdc.b\t" + ",".join(str(vid("P", p, c)) for c in range(14)))
    lg.append("pcs_vq:\t\t; Q 0-5, puis C 6-15, N 6-11")
    lg.append("\tdc.b\t" + ",".join(str(vid("Q", c)) for c in range(6)))
    lg.append("\tdc.b\t" + ",".join(str(vid("C", c)) for c in range(6, 16)))
    lg.append("\tdc.b\t" + ",".join(str(vid("N", c)) for c in range(6, 12)))
    lg += ["\teven", "pcs_depart:", "\tdc.w\t" + ",".join(str(int(v)) for v in mc.DEPART), "\tsection\ttext", ""]
    open(sortie, "w").write("\n".join(lg))


def construire(seuls=None):
    r = Recette(seuls)
    tables(r)
    sons(r)
    sonprep(r)
    sonprep(r, "SONPREP1")
    sonprep(r, "SONPREPC", 0x38698)
    sonprep(r, "SONPREPJ", 0x386F8)
    sonprep(r, "SONPREPA", 0x38630)
    ecrans(r)
    objets(r)
    objets(r, True)
    objets(r, False, True)               # (OBJ2P.BIN, OBJF2P.BIN : avant la plaine, comme les autres objets)
    objets(r, True, True)
    plaine(r)                            # (et PP2P.BIN)
    deux_plus_deux(r)
    souter(r, "SOUTERR6.BIN")
    souter(r, "CHATEAU.BIN", chateau=True)
    souter(r, "JETPACK.BIN", jet=True, chateau=True)
    intro(r)
    r.fin()
    return r


SOMMES_PAL = {"SONPLAIN.BIN": 0x8F5F6D08, "SONJET.BIN": 0x7067F9B2}       # (leurs banques : 2 octets de plus ou de moins)
LZM_SORTIES = {"PLAINM8.BIN", "SOUTERR6.BIN", "CHATEAU.BIN", "JETPACK.BIN", "OBJETS.BIN", "OBJFIN.BIN", "TITREL.BIN",
               "PSY.PCS", "REFL.PCS", "TITRE.PCS", "TABLEAU.PCS", "MUR2P.BIN", "TITRE2D.BIN", "ARBRE2P.BIN",
               "OBJ2P.BIN", "OBJF2P.BIN"}


def plan_etats():
    """Comment construire les etats utiles en le moins de decompressions : leurs recettes (state_loads.json) ont de longs debuts
    communs. Arbre des recettes parcouru en profondeur ; a chaque embranchement, une sauvegarde (fichier Tnn), dont repartent les
    branches suivantes. -> pas (etat, premier evenement, fin, sauvegarde de depart ou -1, sauvegarde a faire ou -1, etat fini),
    nombre de sauvegardes."""
    d = json.load(open(os.path.join(FALCON, "tools-py", "state_loads.json")))
    recettes = {i: [json.dumps(e) for e in d[NOMS_ETATS[i]]] for i in sorted(ETATS_UTILES)}

    class Noeud:
        def __init__(self):
            self.fils, self.fins, self.un = {}, [], None
    racine = Noeud()
    for i, ev in recettes.items():
        n = racine
        for e in ev:
            n = n.fils.setdefault(e, Noeud())
            n.un = i
        n.fins.append(i)
    pas, nb = [], [0]

    def descendre(n, prof, base, de):
        while len(n.fils) == 1 and not n.fins:
            n = next(iter(n.fils.values()))
            prof += 1
        sauve = -1
        if len(n.fils) + len(n.fins) >= 2:
            sauve = nb[0]
            nb[0] += 1
        pas.append((n.fins[0] if n.fins else n.un, de, prof, base, sauve, 1 if n.fins else 0))
        for i in n.fins[1:]:
            pas.append((i, prof, prof, sauve, -1, 1))
        for f in n.fils.values():
            descendre(f, prof + 1, sauve, prof)
    for f in racine.fils.values():
        descendre(f, 1, -1, 0)
    # verification : chaque etat retrouve sa recette, la sauvegarde de depart existe deja
    vus, faits = {}, {}
    for etat_, de, a, base, sauve, fin in pas:
        assert (base < 0 and de == 0) or base in vus
        ev = (vus[base] if base >= 0 else []) + recettes[etat_][de:a]
        assert ev == recettes[etat_][:a] and len(ev) == a
        if sauve >= 0:
            vus[sauve] = ev
        if fin:
            faits[etat_] = ev
    assert faits == recettes
    return pas, nb[0]


def ecrire_asm(r, sortie):
    """recette_data.bin (morceaux lzm du bytecode), recette_data.i (noms des sorties, tailles attendues, sommes : rol.l #5 +
    octet ; 1 si le fichier est compresse sur le disque)."""
    import lzm
    code = [v & 0xFFFF for v in r.code]
    coupes = [0]
    for m in r.marques[1:]:
        if m - coupes[-1] >= 16384:
            coupes.append(m)
    coupes.append(len(code))
    blob, offs, maxi = bytearray(), [], 0
    for a, b in zip(coupes, coupes[1:]):
        part = code[a:b] + ([OP_SUIVANT] if b < len(code) else [])
        brut = struct.pack(f">{len(part)}H", *part)
        maxi = max(maxi, len(brut))
        offs.append(len(blob))
        blob += lzm.compresser(brut)
        blob += bytes(-len(blob) % 2)
    open(os.path.splitext(sortie)[0] + ".bin", "wb").write(blob)
    pas, sauvegardes = plan_etats()
    lignes = ["; genere par tools-py/recette_ste.py", f"RC_SORTIES\tequ\t{len(r.noms)}", f"RC_CHUNK_MAX\tequ\t{maxi + 64}",
              f"RC_PLAN_N\tequ\t{len(pas)}", f"RC_ETATS_N\tequ\t{len(ETATS_UTILES)}", f"RC_SAUVES\tequ\t{sauvegardes}",
              "\tsection\tdata", "rc_plan:\t\t; etat, premier evenement, fin, sauvegarde de depart, sauvegarde a faire, fini"]
    lignes += ["\tdc.w\t" + ",".join(str(v) for v in q) for q in pas]
    lignes += ["rc_noms:"]
    lignes += [f"\tdc.l\trc_n{k}" for k in range(len(r.noms))]
    lignes += ["rc_tailles:"] + [f"\tdc.l\t{t}" for t in r.tailles]
    lignes += ["rc_sommes:"] + [f"\tdc.l\t${c:x}" for c in r.sommes]
    lignes += ["rc_sommes_pal:"] + [f"\tdc.l\t${SOMMES_PAL.get(n, r.sommes[k]):x}" for k, n in enumerate(r.noms)]
    lignes += ["rc_lz:"] + [f"\tdc.w\t{1 if n in LZM_SORTIES else 0}" for n in r.noms]
    lignes += [f'rc_n{k}:\tdc.b\t"{n}",0' for k, n in enumerate(r.noms)]
    lignes += ["\teven", "rc_chunks:"] + [f"\tdc.l\t{o}" for o in offs]
    lignes += ['rc_code:\tincbin\t"recette_data.bin"', "\teven", "\tsection\ttext", ""]
    open(sortie, "w").write("\n".join(lignes))
    print(f"recette : {2 * len(r.code)} octets, {len(offs)} morceaux, compresses {len(blob)}, plus grand {maxi}")
    print(f"etats : {len(ETATS_UTILES)} sur {len(NOMS_ETATS)}, {len(pas)} pas, {sauvegardes} sauvegardes")


def somme(d):
    c = 0
    for v in d:
        c = (((c << 5) | (c >> 27)) + v) & 0xFFFFFFFF
    return c


def main():
    r = construire()
    # le tableau des disques (sans image du joueur) : sa somme ; avec une image : pas de verification
    import subprocess
    import tempfile
    with tempfile.TemporaryDirectory() as t:
        subprocess.run([sys.executable, os.path.join(ICI, "make_intro.py"), t, "tableau"], check=True, stdout=subprocess.DEVNULL,
                       env=dict(os.environ, BEAST_TABLEAU="/inexistant"))
        r.sommes[r.noms.index("TABLEAU.PCS")] = somme(open(os.path.join(t, "TABLEAU.PCS"), "rb").read())
    print(f"bytecode {2 * len(r.code)} octets, {len(r.noms)} sorties, {r.litteraux} octets en clair ; {len(r.ecarts)} differences")
    if sys.argv[1] == "asm":
        ecrire_asm(r, sys.argv[2])
        tables_pcs(os.path.join(os.path.dirname(sys.argv[2]), "pcs_tables.i"))
    if len(sys.argv) > 2 and sys.argv[1] == "refs":      # (references du test : Rnnn.BIN)
        os.makedirs(sys.argv[2], exist_ok=True)
        for k, b in enumerate(r.refs):
            open(os.path.join(sys.argv[2], f"R{k:03d}.BIN"), "wb").write(b)
    sys.exit(1 if r.ecarts else 0)


if __name__ == "__main__":
    main()

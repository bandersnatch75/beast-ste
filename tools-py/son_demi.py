#!/usr/bin/env python3
"""Banque son de la plaine (SONPLAIN.BIN : image $500-$1e988 du lecteur de David Whittaker) -> version 1 Mo, echantillons
a mi-frequence (docs/version-1mo.md, "Son de la plaine").

Le STE mixe a 6258 Hz : rien au-dela de 3,1 kHz. Des echantillons de 12 516 Hz et plus (instruments a 19 900 Hz,
bruitages a 19 900-23 700 Hz), on garde un octet sur deux, sans filtre : le mixeur du STE prend deja l'echantillon le
plus proche a 6258 Hz, sans filtre : il choisit a peu pres les memes octets qu'avant. Sauf les echantillons faits
surtout d'aigus (plus d'energie au-dessus du quart de leur frequence qu'en dessous : la cymbale, instrument 5, 1520
octets) : le mixeur les replie dans toute la bande, et un octet sur deux changeait ce repli (graves de la musique 2 :
-6,5 dB entre 62 et 125 Hz) ; filtres, ils devenaient deux fois plus faibles. En-tete (longueur.l,
frequence.w) : longueur / 2, frequence telle que le lecteur calcule une periode de base double de l'originale
(3579545 // frequence : meme hauteur, au cycle pres) ; table des instruments du lecteur ($c9a, 12 octets : +4 decalage
de la boucle en octets, -1 sans boucle) : decalage / 2 (pair). Seule difference de jeu : le vibrato garde son pas de
periode (+-1, 2) : moitie moins profond. Les instruments restent a $1d6c
(table parcourue par le lecteur), suivis de leurs 64 octets de silence, puis des donnees qui les suivaient ($14df0-$15cac :
lues relativement a la fin des instruments, pointeur $16e4(a3) = fin + 64 ; le bruitage $300 y lit a + $280), puis
des bruitages (l'ecart `adda.l #$13f40,a0` du lecteur corrige) : l'ordre de l'original, resserre. Code du lecteur
inchange : les corrections (SONPLAIN.COR) restent valables.

Usage : son_demi.py SONPLAIN.BIN sortie.bin
"""
import struct
import sys

import numpy as np


BASE = 0x500
INSTR = 0x1D6C                 # table des instruments (lea $1d6c(pc),a0)
NB_INSTR = 8
SEQ0, SEQ1 = 0x14DF0, 0x15CAC  # donnees lues depuis la fin des instruments ($16e4(a3))
NB_BRUIT = 10
ECART = 0x13F40                # adda.l #$13f40,a0 : table des bruitages - INSTR
ECART_PC = 0x14CE              # adresse de l'instruction (constante en +2)
TABLE_I = 0xC9A                # table des instruments du lecteur (lea $c9a(pc),a5) : 12 octets, +4 boucle
HORLOGE = 0x369E99             # move.l #$369e99,d2 ; divu.w frequence,d2
SEUIL = 2 * 6258               # frequence a partir de laquelle on divise par 2


def table(mem, a, n):
    """[(longueur, frequence, donnees)] de n entrees a partir de a ; et l'adresse de fin."""
    res = []
    for _ in range(n):
        lg, f = struct.unpack(">IH", mem[a:a + 6])
        res.append((lg, f, bytes(mem[a + 6:a + 6 + lg])))
        a += 6 + lg
    return res, a


def demi(donnees):
    """Echantillons 8 bits -> un octet sur deux (longueur paire : le lecteur la compte en mots)."""
    y = donnees[::2]
    return y[:len(y) & ~1]


def frequence_demi(f):
    """Frequence de l'en-tete pour une periode de base double : HORLOGE // nf == 2 * (HORLOGE // f)."""
    p = 2 * (HORLOGE // f)
    nf = HORLOGE // p
    while HORLOGE // nf > p:
        nf += 1
    while HORLOGE // nf < p:
        nf -= 1
    assert HORLOGE // nf == p, (f, nf)
    return nf


def aigu(d):
    """L'echantillon est-il fait surtout d'aigus (au-dela du quart de sa frequence) ?"""
    x = np.frombuffer(d, np.int8).astype(np.float64)
    e = np.abs(np.fft.rfft(x - x.mean())) ** 2
    return e[len(e) // 2:].sum() > e[:len(e) // 2].sum()


def entree(lg, f, d):
    if f < SEUIL or aigu(d):
        return struct.pack(">IH", lg, f) + d, None
    d2 = demi(d)
    return struct.pack(">IH", len(d2), frequence_demi(f)) + d2, (f, lg, len(d2))


def main():
    src, dst = sys.argv[1:3]
    img = open(src, "rb").read()
    mem = bytearray(BASE) + bytearray(img)
    instr, fin_i = table(mem, INSTR, NB_INSTR)
    silence = bytes(mem[fin_i:fin_i + 0x40])
    assert not any(silence)
    bruits, fin_b = table(mem, INSTR + ECART, NB_BRUIT)
    assert fin_b <= len(mem) and INSTR + ECART == SEQ1
    out = bytearray(mem[:INSTR])
    for i, (lg, f, d) in enumerate(instr):
        e, info = entree(lg, f, d)
        out += e
        if info:
            b = struct.unpack(">I", out[TABLE_I + 12 * i + 4:TABLE_I + 12 * i + 8])[0]
            if b != 0xFFFFFFFF:
                struct.pack_into(">I", out, TABLE_I + 12 * i + 4, (b // 2) & ~1)
            print(f"instrument {i} ({f} Hz) : {info[1]} -> {info[2]} octets, boucle "
                  f"{'aucune' if b == 0xFFFFFFFF else f'{b} -> {(b // 2) & ~1}'}")
    out += silence
    assert fin_i + 0x40 == SEQ0
    out += mem[SEQ0:SEQ1]
    tb = len(out)
    for lg, f, d in bruits:
        e, info = entree(lg, f, d)
        out += e
        if info:
            print(f"bruitage {f} Hz : {info[1]} -> {info[2]} octets")
    assert struct.unpack(">I", out[ECART_PC + 2:ECART_PC + 6])[0] == ECART
    struct.pack_into(">I", out, ECART_PC + 2, tb - INSTR)
    res = bytes(out[BASE:])
    open(dst, "wb").write(res)
    print(f"son_demi : {len(img)} -> {len(res)} octets (bruitages a ${tb:x})")


if __name__ == "__main__":
    main()

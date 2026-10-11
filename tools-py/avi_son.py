#!/usr/bin/env python3
"""Extrait la piste son (PCM) d'une video AVI enregistree par Hatari et l'ecrit en WAV ; affiche
la duree et le niveau (crete, RMS) pour verifier qu'il y a du son.

Usage : avi_son.py entree.avi sortie.wav
"""
import struct
import sys
import wave

import numpy as np


def valide(cid):
    return len(cid) == 4 and all(48 <= c < 123 or c == 32 for c in cid)


def lire(avi):
    d = open(avi, "rb").read()
    fmt, son = None, bytearray()

    def parcourir(deb, fin):
        nonlocal fmt
        i = deb
        while i + 8 <= fin:
            cid, taille = d[i:i + 4], struct.unpack("<I", d[i + 4:i + 8])[0]
            if cid in (b"RIFF", b"LIST"):
                if taille == 0 or i + 8 + taille > fin:  # AVI non finalise (Hatari arrete net)
                    taille = fin - i - 8
                parcourir(i + 12, i + 8 + taille)
            elif cid == b"strf" and taille in (16, 18, 20):
                tag, can, taux = struct.unpack("<HHI", d[i + 8:i + 16])
                bits = struct.unpack("<H", d[i + 22:i + 24])[0]
                if tag == 1:  # PCM
                    fmt = (can, taux, bits)
            elif cid[2:] == b"wb" and i + 8 + taille <= fin:
                son.extend(d[i + 8:i + 8 + taille])
            i += 8 + taille
            if taille & 1 and not valide(d[i:i + 4]):  # (Hatari n'aligne pas les blocs impairs)
                i += 1

    parcourir(0, len(d))
    return fmt, bytes(son)


def main():
    fmt, son = lire(sys.argv[1])
    if not fmt:
        sys.exit("pas de piste son PCM")
    can, taux, bits = fmt
    with wave.open(sys.argv[2], "wb") as w:
        w.setnchannels(can)
        w.setsampwidth(bits // 8)
        w.setframerate(taux)
        w.writeframes(son)
    e = np.frombuffer(son, "<i2").astype(float) / 32768
    print(f"{sys.argv[2]} : {len(e) / can / taux:.2f} s, {taux} Hz, {can} voies, "
          f"crete {np.abs(e).max():.3f}, RMS {np.sqrt((e ** 2).mean()):.3f}")


if __name__ == "__main__":
    main()

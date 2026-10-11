"""Compare une capture Hatari (320x200, ou 640x400 doublee) a un rendu de reference 320x200,
couleurs ramenees sur 4 bits par composante (palette du STE = celle de l'Amiga).
Usage : python tools-py/compare_ref.py capture.png reference.png [diff.png]
Affiche le nombre de pixels differents par bande de 25 lignes."""
import sys

import numpy as np
from PIL import Image


def charger(p):
    a = np.array(Image.open(p).convert("RGB")).astype(int)
    if a.shape[0] == 400:
        a = a[::2, ::2]
    return (a + 8) // 17


def main():
    a, b = charger(sys.argv[1]), charger(sys.argv[2])
    d = (a != b).any(axis=2)
    print(f"{d.sum()} pixels differents sur {d.size}")
    for y0 in range(0, 200, 25):
        n = d[y0:y0 + 25].sum()
        if n:
            print(f"  lignes {y0}-{y0 + 24} : {n}")
    if len(sys.argv) > 3:
        img = (a * 17).astype(np.uint8)
        img[d] = [255, 0, 255]
        Image.fromarray(img).resize((640, 400), Image.NEAREST).save(sys.argv[3])
    sys.exit(1 if d.sum() else 0)


if __name__ == "__main__":
    main()

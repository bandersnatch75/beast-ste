"""Planche de captures (verification d'une serie) : python tools-py/planche.py sortie.png a.png b.png ...
(2 colonnes, captures reduites de moitie, nom en haut a gauche)."""
import sys

from PIL import Image, ImageDraw

ims = [Image.open(f).convert("RGB") for f in sys.argv[2:]]
w, h = ims[0].size[0] // 2, ims[0].size[1] // 2
cols = 2
rows = (len(ims) + cols - 1) // cols
out = Image.new("RGB", (cols * w, rows * h))
d = ImageDraw.Draw(out)
for i, (im, f) in enumerate(zip(ims, sys.argv[2:])):
    x, y = (i % cols) * w, (i // cols) * h
    out.paste(im.resize((w, h)), (x, y))
    d.text((x + 2, y + 2), f.split("/")[-1], fill=(255, 255, 0))
out.save(sys.argv[1])

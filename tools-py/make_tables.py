"""Petites tables de l'original utilisees telles quelles par le jeu : lues dans la memoire du jeu (les disques du joueur,
docs/byod-ste.md) et non recopiees dans le programme, comme beast-falcon (ORIG_TABLES de make_assets.py).
-> TABLES.BIN (lu au depart : src/tables.h), tables.h (decalages).

Usage : make_tables.py <dossier de sortie>
"""
import os
import sys

FALCON = os.environ.get("BEAST_FALCON") or os.path.expanduser("~/Projets/beast-falcon")
EXTRACTED = os.path.join(FALCON, "assets", "extracted")

TABLES = [  # nom, adresse, octets
    ("FOSSE", 0x2C7FA, 50),            # fosse : marche, puis 25 : apres un saut
    ("M_CHUTE8", 0x29C24, 23),
    ("EB_CHUTE_TOMBE", 0x2951C, 20),
    ("EB_CHUTE_PROJ", 0x294E4, 20),
    ("CH_CHUTE", 0x2BEBC, 42),         # debris
    ("B_REBOND", 0x2C4CE, 45),         # boule du griffon
    ("MON2", 0x30948, 20),             # monstre de la zone 2
    ("GUERRIER", 0x32476, 36),         # guerriers : venant de droite, de gauche ; squelettes de la zone 10
    ("GUERG", 0x32542, 48),
    ("PF_GUERRIERS", 0x3249A, 12),
    ("PF_GUERRIERSG", 0x32572, 12),
]


def main():
    sortie = sys.argv[1]
    os.makedirs(sortie, exist_ok=True)
    mem = open(os.path.join(EXTRACTED, "mem_jeu.bin"), "rb").read()
    d = bytearray()
    lignes = ["// genere par tools-py/make_tables.py", "#pragma once"]
    for nom, adr, n in TABLES:
        d += bytes(len(d) & 1)         # (les tables de mots : adresse paire)
        lignes.append(f"#define TB_{nom} {len(d)}")
        d += mem[adr:adr + n]
    lignes.append(f"#define TB_TAILLE {len(d)}")
    open(os.path.join(sortie, "TABLES.BIN"), "wb").write(d)
    open(os.path.join(sortie, "tables.h"), "w").write("\n".join(lignes) + "\n")


if __name__ == "__main__":
    main()

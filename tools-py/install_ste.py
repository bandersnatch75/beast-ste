#!/usr/bin/env python3
"""Shadow of the Beast, Atari STE: makes the game's data files from your own copy of the game.
(Conversion on a PC or a Mac; docs/byod-ste.md. Comments in French, like the rest of the project.)

Usage: install_ste.py <folder of your disks> <folder of the game> [picture of the painting]

  folder of your disks  two IPF images (DISK1.IPF, DISK2.IPF), or the files of a WHDLoad install (Init, Disk.1, Disk.2);
                        the US (NTSC) and the European (PAL, SPS 1357) releases are recognised
  folder of the game    where the data files are written, next to BEASTSTE.PRG
  picture               optional: your own picture of the painting of the introduction (PNG, BMP...), instead of the
                        16-colour one of the disks

Needs Python 3 with numpy, pillow and capstone (pip install numpy pillow capstone). Optional: machine68k (pip install
machine68k) for the faster music mixer (SONPREP*.BIN); without it, the game uses the slower one.

Chaine (la meme que le Makefile) : disques.py -> assets/ (a cote de ce dossier, retire a la fin), generateurs make_*.py
et make_assets.py sound -> donnees/, compression (compacte.py, lzm.py) -> dossier du jeu. Ne tourne que dans le dossier
fait par scripts/byod-kit.sh (les outils de beast-falcon et de beast-ste cote a cote), jamais dans un depot : assets/
y est efface.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import time

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(ICI)
sys.path.insert(0, ICI)

# fichiers du jeu : comme le Makefile (regles $(HD)/...)
PCS = ["PSY.PCS", "REFL.PCS", "TITRE.PCS", "TABLEAU.PCS"]
CHARGEMENT = ["CHMARAIS", "CHPUITE", "CHPUITC", "CHPUITS", "CHARBRE", "CHARBRS", "CHCHATE", "CHCHATT", "CHCHATS", "CHJETS"]
BRUT = ["TABLES.BIN", "CRANE.BIN", "FELIC.BIN", "PP2P.BIN"] + [n + ".BIN" for n in CHARGEMENT]
LZM = [("PLAINM8.BIN", "plaine"), ("SOUTERR6.BIN", "souter"), ("CHATEAU.BIN", "souter"), ("JETPACK.BIN", "souter"),
       ("OBJETS.BIN", "brut"), ("OBJFIN.BIN", "brut"), ("TITREL.BIN", "brut"), ("MUR2P.BIN", "brut"),
       ("TITRE2D.BIN", "brut"), ("ARBRE2P.BIN", "brut"), ("OBJ2P.BIN", "brut"), ("OBJF2P.BIN", "brut")] + [(n, "brut") for n in PCS]
SONS = {"SONPLAIN": "plain", "SONPUITS": "well", "SONCHAT": "castle", "SONJET": "jetpack", "SONINTRO": "intro",
        "SONFIN": "end"}


def outil(env, *args):
    r = subprocess.run([sys.executable, *args], env=env, capture_output=True, text=True, cwd=RACINE)
    if r.returncode:
        sys.exit(f"Stopped: {os.path.basename(args[0])}\n{r.stdout[-2000:]}{r.stderr[-2000:]}")


def etape(texte):
    print(f"  {texte}...", flush=True)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__.split("Chaine")[0])
    if os.path.exists(os.path.join(RACINE, ".git")):
        sys.exit("Stopped: run the copy made by scripts/byod-kit.sh, not the one of a repository")
    t0 = time.time()
    dossier, jeu = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    image = os.path.abspath(sys.argv[3]) if len(sys.argv) > 3 else None
    if image and not os.path.exists(image):
        sys.exit(f"Stopped: {image} not found")
    try:
        from PIL import Image                # noqa: F401
        import capstone                      # noqa: F401
        import numpy                         # noqa: F401
    except ImportError as e:
        sys.exit(f"Stopped: {e.name} is missing (pip install numpy pillow capstone)")
    assets = os.path.join(RACINE, "assets")
    shutil.rmtree(assets, ignore_errors=True)
    donnees = tempfile.mkdtemp(prefix="beast")
    env = dict(os.environ, BEAST_FALCON=RACINE, BEAST_OUT=donnees)
    env.pop("BEAST_STATES", None)
    os.environ["BEAST_FALCON"] = RACINE
    try:
        import disques
        etape("Reading the disks")
        try:
            d = disques.lire_source(dossier)
            print(f"  Release: {d.nom}")
            disques.verifier(d)
            disques.ecrire(d, RACINE)
        except disques.DisquesInvalides as e:
            sys.exit(f"Stopped: {e}")
        if image:
            env["BEAST_TABLEAU"] = image
        o = os.path.join(ICI, "%s")
        outil(env, o % "make_tables.py", donnees)
        etape("Sounds")
        outil(env, o % "make_assets.py", "sound")
        etape("The plains (scenery)")
        outil(env, o % "make_plaine.py", donnees, "6", "8", "141")   # (make_plaine.FEUILLES)
        etape("Hero, enemies and objects")
        outil(env, o % "make_objets.py", donnees)
        outil(env, o % "make_objets.py", "--finale", donnees)
        etape("Screens")
        outil(env, o % "make_ecrans.py", donnees)
        etape("Wall, sky and tree in 2 + 2 bitplanes")     # (herbe et mur, ecran de titre : docs/plaine-ste.md, ecrans-ste.md)
        outil(env, o % "make_mur2p.py", os.path.join(donnees, "PLAINM8.BIN"), os.path.join(donnees, "MUR2P.BIN"))
        outil(dict(env, DEVANT="1"), o % "make_titre2p.py", donnees, os.path.join(donnees, "TITRE2D.BIN"))
        outil(env, o % "make_arbre2p.py", donnees, os.path.join(donnees, "ARBRE2P.BIN"))
        etape("Trees in 2 + 2 bitplanes (BEAST2P.PRG)")    # (premier plan de la plaine, ses objets : docs/plaine-ste.md)
        outil(env, o % "make_pp2p.py", donnees, os.path.join(donnees, "PP2P.BIN"))
        outil(dict(env, PP2P="1"), o % "make_objets.py", donnees)
        outil(dict(env, PP2P="1"), o % "make_objets.py", "--finale", donnees)
        etape("The tree, the well and the caverns")
        outil(env, o % "make_souter.py", donnees, "R6")
        etape("The castle and the jetpack")
        outil(env, o % "make_souter.py", "--chateau", donnees)
        etape("Pictures of the introduction")
        outil(env, o % "make_intro.py", donnees)
        sonprep(env, o, donnees)
        etape("Packing the files")
        ecrire_jeu(donnees, jeu)
        print(f"Done in {time.time() - t0:.0f} s: run BEASTSTE.PRG (or BEAST2P.PRG, faster). Your disks' files are no longer needed.")
    finally:
        shutil.rmtree(assets, ignore_errors=True)
        shutil.rmtree(donnees, ignore_errors=True)


def sonprep(env, o, donnees):
    """Musiques de la plaine (morceaux 2-4 : SONPREP.BIN ; ecran de titre, morceau 1 : SONPREP1.BIN) preparees pour le
    mixeur rapide (make_sonprep.py, docs/son-ste.md) : le lecteur de la banque du joueur tourne dans machine68k. Sans
    machine68k : pas de SONPREP*.BIN, le jeu prend le mixeur d'origine (plus lent)."""
    try:
        import machine68k                    # noqa: F401
    except ImportError:
        print("  Music of the plains: skipped, machine68k is missing (pip install machine68k).\n"
              "  The game still runs, with the slower sound mixer. Install machine68k and convert again to get it.")
        return
    etape("Music of the levels and of the title, for the faster mixer")
    outil(env, o % "make_sonprep.py", os.path.join(donnees, "sound_plain.bin"), os.path.join(donnees, "SONPREP.BIN"),
          "2", "3", "4")
    BRUT.append("SONPREP.BIN")
    outil(env, o % "make_sonprep.py", os.path.join(donnees, "sound_plain.bin"), os.path.join(donnees, "SONPREP1.BIN"),
          "1")
    BRUT.append("SONPREP1.BIN")
    for nom, b, arg in (("SONPREPC.BIN", "castle", ("1", "2", "3")), ("SONPREPJ.BIN", "jetpack", ("1", "2", "3")),
                        ("SONPREPA.BIN", "well", ("1", "2", "3", "4", "--sauf", "9d9a"))):   # (arbre et puits : sans
        outil(env, o % "make_sonprep.py", os.path.join(donnees, f"sound_{b}.bin"), os.path.join(donnees, nom), *arg)  # $9d9a)
        BRUT.append(nom)


def ecrire_jeu(donnees, jeu):
    """Fichiers du jeu dans leur format du disque : d'abord dans un dossier de travail, deplaces a la fin (pas de jeu a
    moitie installe si la conversion s'arrete)."""
    import compacte
    import lzm
    os.makedirs(jeu, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="beast", dir=jeu)
    try:
        for nom in BRUT:
            shutil.copy(os.path.join(donnees, nom), os.path.join(tmp, nom))
        for sortie, banque in SONS.items():
            shutil.copy(os.path.join(donnees, f"sound_{banque}.bin"), os.path.join(tmp, sortie + ".BIN"))
            shutil.copy(os.path.join(donnees, f"sound_{banque}_patch.bin"), os.path.join(tmp, sortie + ".COR"))
        for nom, genre in LZM:
            b = open(os.path.join(donnees, nom), "rb").read()
            if genre != "brut":
                b = compacte.compacter(genre, b)
            t = time.time()
            open(os.path.join(tmp, nom), "wb").write(lzm.compresser(b))
            print(f"    {nom} ({time.time() - t:.0f} s)", flush=True)
        for nom in os.listdir(tmp):
            os.replace(os.path.join(tmp, nom), os.path.join(jeu, nom))
        for n in ("SONPREP.BIN", "SONPREP1.BIN", "SONPREPC.BIN", "SONPREPJ.BIN", "SONPREPA.BIN"):   # (pas fait cette fois : celui d'une conversion d'avant, d'une autre
            ancien = os.path.join(jeu, n)           #  edition peut-etre, ne doit pas rester)
            if n not in BRUT and os.path.exists(ancien):
                os.remove(ancien)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()

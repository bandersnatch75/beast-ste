"""Compare deux enregistrements (WAV) : decalage, correlation des enveloppes (energie par tranche
de 20 ms), niveau, et energie par bande de frequence (hauteur des notes).
Usage : python tools-py/compare_son.py essai.wav reference.wav"""
import sys
import wave

import numpy as np


def lire(p):
    w = wave.open(p)
    n, c, r = w.getnframes(), w.getnchannels(), w.getframerate()
    x = np.frombuffer(w.readframes(n), np.int16).astype(float).reshape(-1, c).mean(axis=1) / 32768
    return x, r


def enveloppe(x, r, pas=0.02):
    k = int(r * pas)
    n = len(x) // k
    return np.sqrt((x[:n * k].reshape(n, k) ** 2).mean(axis=1))


def bandes(x, r):
    f = np.abs(np.fft.rfft(x)) ** 2
    fr = np.fft.rfftfreq(len(x), 1 / r)
    lim = [0, 125, 250, 500, 1000, 2000, 4000, 8000]
    e = [f[(fr >= a) & (fr < b)].sum() for a, b in zip(lim, lim[1:])]
    e = np.array(e) / sum(e)
    return 10 * np.log10(e + 1e-12)


def main():
    a, ra = lire(sys.argv[1])
    b, rb = lire(sys.argv[2])
    ea, eb = enveloppe(a, ra), enveloppe(b, rb)
    lim = 500  # decalage cherche : +- 10 s (l'enregistrement de Hatari commence avant le TOS)
    n = min(len(ea), len(eb)) - lim
    best = max(range(-lim, lim + 1), key=lambda d: np.corrcoef(ea[max(d, 0):][:n], eb[max(-d, 0):][:n])[0, 1])
    c = np.corrcoef(ea[max(best, 0):][:n], eb[max(-best, 0):][:n])[0, 1]
    print(f"decalage {best * 20} ms ; correlation des enveloppes {c:.3f} ; "
          f"niveau RMS {np.sqrt((a ** 2).mean()):.4f} / {np.sqrt((b ** 2).mean()):.4f}")
    print("energie par bande (dB, 0-125-250-500-1k-2k-4k-8k Hz) :")
    print("  essai     :", " ".join(f"{v:6.1f}" for v in bandes(a, ra)))
    print("  reference :", " ".join(f"{v:6.1f}" for v in bandes(b, rb)))


if __name__ == "__main__":
    main()

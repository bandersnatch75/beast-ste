/* lzm.c - compression des fichiers de donnees du jeu STE, decompresses par le 68000 (src/lzm.s, lzm_depack ;
 * docs/fichiers-ste.md). Variante "en mots" de lzb (beast-falcon tools-c/lzb.c) : tout se compte en mots de 16 bits
 * (le 68000 ne lit pas de mot long a une adresse impaire : ainsi toutes les copies sont alignees, par mots longs).
 *
 * Usage : lzm entree sortie
 *
 * Format (gros-boutiste, mots) : "LZM1", taille decompressee U (long, en octets, paire : un octet nul ajoute sinon),
 * ecart D (long, pair), puis des sequences : jeton (mot : octet haut L, mots litteraux ; octet bas M, copie de M + 2
 * mots), si L = 255 : mots ajoutes tant qu'ils valent 65535, les L mots litteraux ; fin si U octets sont produits ;
 * sinon distance (mot, en mots, 1-65535), si M = 255 : mots ajoutes comme pour L, puis la copie (peut se recouvrir).
 * Decompression sur place : le flux est lu a l'adresse destination + D (la sortie ne rattrape jamais la lecture), le
 * tampon doit faire max(U, D + taille du flux).
 * Recherche des copies : chaines de hachage (2 mots), parcours limite, choix paresseux.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define FENETRE 65535
#define MINI 2 /* mots */
#define HBITS 16
#define PROFONDEUR 512

static unsigned short *src, *dst;
static long n, nd, nseq; /* en mots */
static int *tete, *prec;

static unsigned hache(long i)
{
	unsigned v = src[i] | (unsigned)src[i + 1] << 16;
	return (v * 2654435761u) >> (32 - HBITS);
}

static void inserer(long i)
{
	if (i + MINI > n)
		return;
	unsigned h = hache(i);
	prec[i] = tete[h];
	tete[h] = (int)i;
}

static long chercher(long i, long *dist)
{
	long meilleure = 0;
	if (i + MINI > n)
		return 0;
	int j = tete[hache(i)];
	for (int k = 0; j >= 0 && k < PROFONDEUR && i - j <= FENETRE; k++, j = prec[j]) {
		if (src[j + meilleure] != src[i + meilleure])
			continue;
		long l = 0;
		while (i + l < n && src[j + l] == src[i + l])
			l++;
		if (l > meilleure) {
			meilleure = l;
			*dist = i - j;
		}
	}
	return meilleure >= MINI ? meilleure : 0;
}

static void longueur(long v)
{
	while (v >= 65535) {
		dst[nd++] = 65535;
		v -= 65535;
	}
	dst[nd++] = (unsigned short)v;
}

int main(int argc, char **argv)
{
	if (argc != 3) {
		fprintf(stderr, "usage : lzm entree sortie\n");
		return 1;
	}
	FILE *f = fopen(argv[1], "rb");
	if (!f) {
		perror(argv[1]);
		return 1;
	}
	fseek(f, 0, SEEK_END);
	long octets = ftell(f);
	fseek(f, 0, SEEK_SET);
	unsigned char *o8 = calloc(octets + 8, 1);
	if (fread(o8, 1, octets, f) != (size_t)octets)
		return 1;
	fclose(f);
	n = (octets + 1) / 2;
	src = malloc(sizeof(short) * (n + 4));
	for (long i = 0; i < n; i++)
		src[i] = (unsigned short)(o8[2 * i] << 8 | o8[2 * i + 1]);
	dst = malloc(sizeof(short) * (n + n / 32 + 64));
	tete = malloc(sizeof(int) << HBITS);
	prec = malloc(sizeof(int) * (n + 1));
	memset(tete, 0xff, sizeof(int) << HBITS);
	long i = 0, lit = 0, ecart = 0;
	nd = 0;
	while (i < n) {
		long d1 = 0, l1 = chercher(i, &d1);
		inserer(i);
		if (!l1) {
			i++;
			continue;
		}
		long d2 = 0, l2 = i + 1 < n ? chercher(i + 1, &d2) : 0;
		if (l2 > l1 + 1) {
			i++;
			continue;
		}
		long L = i - lit, M = l1 - MINI;
		nseq++;
		dst[nd++] = (unsigned short)((L < 255 ? L : 255) << 8 | (M < 255 ? M : 255));
		if (L >= 255)
			longueur(L - 255);
		memcpy(dst + nd, src + lit, L * sizeof(short));
		nd += L;
		dst[nd++] = (unsigned short)d1;
		if (M >= 255)
			longueur(M - 255);
		for (long k = i + 1; k < i + l1; k++)
			inserer(k);
		i += l1;
		lit = i;
		if (i - nd > ecart) /* sortie produite i, flux lu nd (mots) */
			ecart = i - nd;
	}
	if (lit < n) {
		long L = n - lit;
		dst[nd++] = (unsigned short)((L < 255 ? L : 255) << 8);
		if (L >= 255)
			longueur(L - 255);
		memcpy(dst + nd, src + lit, L * sizeof(short));
		nd += L;
	}
	ecart += 8; /* (marge, en mots) */
	/* verification : decompression sur place, dans un tampon de max(U, D + flux) mots */
	long t = n > ecart + nd ? n : ecart + nd;
	unsigned short *b = malloc(sizeof(short) * t);
	memcpy(b + ecart, dst, nd * sizeof(short));
	long o = 0, p = ecart;
	while (o < n) {
		unsigned jeton = b[p++];
		long L = jeton >> 8, M = jeton & 255;
		if (L == 255) {
			unsigned c;
			do { c = b[p++]; L += c; } while (c == 65535);
		}
		for (long k = 0; k < L; k++) {
			if (o >= p) { fprintf(stderr, "lzm : sur place impossible (%ld)\n", o); return 1; }
			b[o++] = b[p++];
		}
		if (o >= n)
			break;
		long d = b[p++];
		if (M == 255) {
			unsigned c;
			do { c = b[p++]; M += c; } while (c == 65535);
		}
		M += MINI;
		for (long k = 0; k < M; k++) {
			if (o >= p) { fprintf(stderr, "lzm : sur place impossible (%ld)\n", o); return 1; }
			b[o] = b[o - d];
			o++;
		}
	}
	if (o != n || memcmp(b, src, n * sizeof(short))) {
		fprintf(stderr, "lzm : verification echouee\n");
		return 1;
	}
	f = fopen(argv[2], "wb");
	if (!f) {
		perror(argv[2]);
		return 1;
	}
	unsigned char e[12] = {'L', 'Z', 'M', '1'};
	for (int k = 0; k < 4; k++) {
		e[4 + k] = (unsigned char)((2 * n) >> (24 - 8 * k));
		e[8 + k] = (unsigned char)((2 * ecart) >> (24 - 8 * k));
	}
	fwrite(e, 1, 12, f);
	for (long k = 0; k < nd; k++) {
		fputc(dst[k] >> 8, f);
		fputc(dst[k] & 255, f);
	}
	fclose(f);
	printf("%s : %ld -> %ld octets (%.1f x), %ld sequences\n", argv[2], octets, 2 * nd + 12,
	       (double)octets / (2 * nd + 12), nseq);
	return 0;
}

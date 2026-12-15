//======================================================================================================================
//	FVTEST.PRG : test du Blitter sur vraie machine (retour du 2026-12-01 : fond des souterrains decale entre les plans,
//	scintillant, sur un vrai STE 4 Mo TOS 1.62 ; rien sous Hatari). fond_versions (src/lzm.s, Blitter sans HOG) calcule
//	les versions 1-15 du fond a l'entree d'un souterrain ; ici avec les memes dimensions (40 groupes, 184 lignes, pas
//	de ligne 320, souter.cpp), sur un motif au hasard, compare au calcul du 68000. Passes : 0-1 = l'ancien transfert (bus
//	partage, relance par bset) ; 2-3 = bus garde (HOG), ligne par ligne (version 1 Mo) ; 4 = 68000 (le jeu).
//======================================================================================================================

#include <mint/sysbind.h>
#include <stdio.h>

#include "agtsys/common_cpp.h"
#include "agtsys/ealloc.h"
#include "agtsys/system.h"
#include "agtsys/spritesheet.h"
#include "agtsys/slabsheet.h"
#include "agtsys/entity.h"

machine machinestate;

S_SUPER_SSP(AGT_CONFIG_STACK);

AGT_MAIN;

extern "C" void fond_versions(u8 *fond, u32 lignes, u32 pas_ligne, u32 pas_version);	// (src/lzm.s)
extern "C" void fond_versions_68k(u8 *fond, u32 lignes, u32 pas_ligne, u32 pas_version);

static const long G = 40, L = 184, PAS_LIGNE = G * 8, PAS_VERSION = PAS_LIGNE * L;
extern "C" u16 fv_partage;
static const int PASSES = 5;
static const char *NOMS[PASSES] = { "Blitter shared", "Blitter shared", "Blitter HOG", "Blitter HOG", "68000" };

static u32 alea = 12345;
static u16 hasard() { alea = alea * 1103515245 + 12345; return (u16)(alea >> 16); }

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);
	printf("FVTEST: Blitter test (shifted background of the dungeons)\r\nPlease wait about a minute...\r\n");
	u16 *fond = (u16 *)Malloc(16 * PAS_VERSION);
	if (!fond)
	{
		printf("not enough memory\r\n");
		Crawcin();
		return 0;
	}
	long total = 0;
	for (int passe = 0; passe < PASSES; passe++)
	{
		for (long k = 0; k < PAS_VERSION / 2; k++)
			fond[k] = hasard();
		for (long k = PAS_VERSION / 2; k < 16 * PAS_VERSION / 2; k++)
			fond[k] = 0x5555;
		fv_partage = passe < 2;
		if (passe < 4)
			fond_versions((u8 *)fond, L, PAS_LIGNE, PAS_VERSION);
		else
			fond_versions_68k((u8 *)fond, L, PAS_LIGNE, PAS_VERSION);
		long err_v[16] = { 0 }, err_p[4] = { 0 }, err_g39 = 0, n = 0;
		int montres = 0;
		for (int s = 1; s < 16; s++)
			for (long y = 0; y < L; y++)
			{
				const u16 *w = fond + y * (PAS_LIGNE / 2);
				const u16 *v = fond + s * (PAS_VERSION / 2) + y * (PAS_LIGNE / 2);
				for (int j = 0; j < G; j++)
					for (int p = 0; p < 4; p++)
					{
						u16 a = w[4 * j + p], b = w[(j + 1 == G ? 0 : 4 * (j + 1)) + p];
						u16 att = (u16)((a << s) | (b >> (16 - s)));
						u16 lu = v[4 * j + p];
						if (lu != att)
						{
							n++;
							err_v[s]++;
							err_p[p]++;
							if (j == G - 1)
								err_g39++;
							if (montres < 2)
							{
								printf(" v%d y%ld g%d p%d: %04x instead of %04x\r\n", s, y, j, p, lu, att);
								montres++;
							}
						}
					}
			}
		printf("pass %d (%s): %ld wrong words", passe, NOMS[passe], n);
		if (n)
		{
			printf(" (planes %ld %ld %ld %ld; group 39: %ld)\r\n versions:", err_p[0], err_p[1], err_p[2], err_p[3],
				err_g39);
			for (int s = 1; s < 16; s++)
				printf(" %ld", err_v[s]);
		}
		printf("\r\n");
		if (passe >= 2)							// (l'ancien transfert : faux attendu sur de vraies machines)
			total += n;
	}
	printf(total ? "\r\nRESULT: ERRORS\r\n" : "\r\nRESULT: OK (shared mode not counted)\r\n");
	printf("Please take a photo of this screen, then press a key.\r\n");
	Crawcin();
	Mfree(fond);
	return 0;
}

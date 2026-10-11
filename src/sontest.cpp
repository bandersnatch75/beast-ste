//======================================================================================================================
//	Essai du son (docs/son-ste.md) : lecteur original de la plaine + mixage par le 68000 (src/son.s).
//	Joue le morceau 2 (depart de la plaine) ; mesure la part du processeur prise par le son (boucle de duree connue,
//	avec et sans le son) : lignes "BENCH" sur la console.
//	Variantes : -DFREQ=0 (6258 Hz) / 1 (12517 Hz), -DMORCEAU=n, -DBRUITAGE=code (un bruitage toutes les 2 s),
//	-DDUREE=n (VBL avant de quitter, defaut 600 ; 0 = Echap), -DSOLO=n (essai : la voix n seule).
//======================================================================================================================

#include <mint/sysbind.h>
#include <stdio.h>

#include "agtsys/common_cpp.h"
#include "agtsys/ealloc.h"
#include "agtsys/system.h"
#include "agtsys/shifter.h"
#include "agtsys/input.h"
#include "agtsys/spritesheet.h"
#include "agtsys/slabsheet.h"
#include "agtsys/entity.h"

machine machinestate;

S_SUPER_SSP(AGT_CONFIG_STACK);

AGT_MAIN;

#ifndef FREQ
#define FREQ 1
#endif
#ifndef MORCEAU
#define MORCEAU 2
#endif
#ifndef BRUITAGE
#define BRUITAGE 0
#endif
#ifndef DUREE
#define DUREE 600
#endif

extern "C"
{
	void son_init(u8 *image, const u8 *corrections, long nb, u8 *tampons, long frequence);
	void son_vbl();
	void son_musique(long n);
	void son_bruitage(long code);
	void son_fin();
	void boucle_etalon(long n);
	extern u16 son_masque;
}

static const long SON_TAMPONS = 2 * 2048 * 2 + 65 * 256 + 16;
static const long ETALON = 1000000;				// 12 M cycles (75 VBL)

static shifter_ste shift;

static u8 *lire(const char *nom, long *taille)
{
	long f = Fopen(nom, 0);
	if (f < 0)
		return 0;
	*taille = Fseek(0, (short)f, 2);
	Fseek(0, (short)f, 0);
	u8 *d = (u8 *)Malloc(*taille);
	if (d)
		Fread((short)f, *taille, d);
	Fclose((short)f);
	return d;
}

// appele par le VBL d'AGT (VBServiceVec)
static volatile s16 son_ok;
extern "C" void vbl_son()
{
	if (son_ok)
		son_vbl();
}

// VBL ecoulees pendant la boucle etalon (compteur $462, incremente par le VBL d'AGT)
static long etalon()
{
	volatile u32 *vbc = (volatile u32 *)0x462;
	u32 v = *vbc;
	while (*vbc == v) { }
	v = *vbc;
	boucle_etalon(ETALON);
	return (long)(*vbc - v);
}

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);
	printf("Essai du son (STE)\r\n");
	machinestate.configure();
	long t_image, t_corr;
	u8 *image = lire("SONPLAIN.BIN", &t_image);
	u8 *corr = lire("SONPLAIN.COR", &t_corr);
	u8 *tampons = (u8 *)Malloc(SON_TAMPONS);
	if (!image || !corr || !tampons)
	{
		printf("SONPLAIN.BIN / .COR : lecture impossible\r\n");
		Crawcin();
		return -1;
	}
	tampons = (u8 *)(((u32)tampons + 1) & ~1);
	long sans = 0, avec = 0;
	{
		machinestate.save();
		shift.configure();
		shift.save();
		machinestate.claim();
		AGT_InstallInputService();
		shift.set_fieldmode(false);
		shift.init(STLow200);
		*(volatile u32 *)0xa0 = (u32)vbl_son;

		sans = etalon();
#ifdef SOLO
		son_masque = 1 << SOLO;			// essai : une seule voix
#endif
		son_init(image, corr, t_corr / 6, tampons, FREQ);
		son_musique(MORCEAU);
		son_ok = 1;
		for (s16 k = 0; k < 25; k++)			// le morceau demarre
			while (*(volatile u32 *)0x462 % 2) { }
		avec = etalon();

		u32 v0 = *(volatile u32 *)0x462;
		for (;;)
		{
			u32 v = *(volatile u32 *)0x462 - v0;
			if (key_states[1] || (DUREE && v >= DUREE))
				break;
#if BRUITAGE
			static u32 dernier = 0;
			if (v - dernier >= 100)
			{
				son_bruitage(BRUITAGE);
				dernier = v;
			}
#endif
		}
		son_ok = 0;
		son_fin();
		*(volatile u32 *)0xa0 = 0;
		shift.restore();
		AGT_RemoveInputService();
		machinestate.restore();
	}
	// part du processeur prise par le son = 1 - sans / avec
	long p10 = (avec - sans) * 1000 / avec;
	printf("BENCH son %ld Hz : etalon %ld VBL sans son, %ld avec : %ld.%ld %% du processeur\r\n",
		FREQ ? 12517L : 6258L, sans, avec, p10 / 10, p10 % 10);
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

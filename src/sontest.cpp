//======================================================================================================================
//	Essai du son (docs/son-ste.md) : lecteur original de la plaine + mixage par le 68000 (src/son.s).
//	Joue le morceau 2 (depart de la plaine) ; mesure la part du processeur prise par le son (boucle de duree connue,
//	avec et sans le son) : lignes "BENCH" sur la console.
//	Variantes : -DFREQ=0 (6258 Hz) / 1 (12517 Hz), -DMORCEAU=n, -DBRUITAGE=code (un bruitage toutes les 2 s),
//	-DDUREE=n (VBL avant de quitter, defaut 600 ; 0 = Echap), -DSOLO=n (essai : la voix n seule) ; -DMORCEAU=-1 : sans
//	musique ; -DBRUITAGES="{ codes }" : ces bruitages a tour de role, toutes les 2 s ; -DSON_DEMI : banque a mi-frequence
//	de la version 1 Mo (SONPL1M.BIN, tools-py/son_demi.py) ; -DPREP : mixeur prepare (SONPREP.BIN, son_prep).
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
	void son_prep(u8 *fichier);
	extern u32 son_prep_notes;
	extern u8 *son_cap_arme;
	void son_vbl();
	void son_attente();
	extern u16 son_avance_ms;
	void son_musique(long n);
	void son_bruitage(long code);
	void son_fin();
	void boucle_etalon(long n);
	extern u16 son_masque;
	extern u16 son_essai;
	extern u32 son_cycles, mx_appels, mx_morceaux;
}

static const long SON_TAMPONS = 2 * 2048 + 65 * 256 + 16;	// (src/son.s : anneau DMA, tables de volume)
#ifndef ETALON_N
#define ETALON_N 1000000
#endif
static const long ETALON = ETALON_N;			// 1000000 : 12 M cycles (75 VBL)

static shifter_ste shift;
static long mesure_mix, mesure_lect, mesure_sb, mesure_rien;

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
#ifndef SON_BIN									// (-DSON_BIN=\"SONPUITS.BIN\" -DSON_COR=\"SONPUITS.COR\" : une autre banque)
#define SON_BIN "SONPLAIN.BIN"
#define SON_COR "SONPLAIN.COR"
#endif
	u8 *image = lire(SON_BIN, &t_image);
	u8 *corr = lire(SON_COR, &t_corr);
	u8 *tampons = (u8 *)Malloc(SON_TAMPONS);
	if (!image || !corr || !tampons)
	{
		printf("SONPLAIN.BIN / .COR : lecture impossible\r\n");
		Crawcin();
		return -1;
	}
	tampons = (u8 *)(((u32)tampons + 1) & ~1);
#ifdef CAPTURE
	static const long CAP_TAILLE = 8 + 4000 + 2L * 125 * 1200;
	u8 *cap = (u8 *)Malloc(CAP_TAILLE);
	if (cap)
	{
		((long *)cap)[0] = 0;
		((long *)cap)[1] = CAP_TAILLE - 8 - 4000;
	}
#endif
#ifdef PREP
	long t_prep;
	u8 *prep = lire("SONPREP.BIN", &t_prep);
	if (!prep)
	{
		printf("SONPREP.BIN : lecture impossible\r\n");
		Crawcin();
		return -1;
	}
#endif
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
#ifdef SON_AVANCE
		son_avance_ms = SON_AVANCE;
#endif
		son_init(image, corr, t_corr / 6, tampons, FREQ);
#ifdef PREP
		son_prep(prep);
#endif
#ifdef CAPTURE									// (trames produites recopiees : SONCAP.BIN, tools-py/make_sonprep.py --cap)
		if (cap)
			son_cap_arme = cap;
#endif
		if (MORCEAU >= 0)
			son_musique(MORCEAU);
		son_ok = 1;
		for (s16 k = 0; k < 25; k++)			// le morceau demarre
			while (*(volatile u32 *)0x462 % 2) { }
		avec = etalon();
#ifdef ESSAI
		son_essai = 1;					// sans le lecteur : mixage seul
		long mix = etalon();
		son_essai = 2;					// sans le mixage : lecteur seul
		long lect = etalon();
#ifdef PREP
		son_essai = 5;					// sans le lecteur ni les boucles du mixeur prepare
		mesure_sb = etalon();
		son_essai = 3;					// ni lecteur ni mixage : la production seule (position, ticks)
		mesure_rien = etalon();
#endif
		son_essai = 0;
		printf("");
		mesure_mix = mix;
		mesure_lect = lect;
#endif

		u32 v0 = *(volatile u32 *)0x462;
		for (;;)
		{
			u32 v = *(volatile u32 *)0x462 - v0;
			if (key_states[1] || (DUREE && v >= DUREE))
				break;
#ifdef SON_AVANCE
			son_attente();						// (le son d'avance dans la boucle, comme les temps morts du jeu)
#endif
#if BRUITAGE
			static u32 dernier = 0;
			if (v - dernier >= 100)
			{
				son_bruitage(BRUITAGE);
				dernier = v;
			}
#endif
#ifdef BRUITAGES
			static const u16 codes[] = BRUITAGES;
			static u32 dernier_b = 0;
			static s16 ib = 0;
			if (v - dernier_b >= 100)
			{
				son_bruitage(codes[ib]);
				ib = (s16)((ib + 1) % (s16)(sizeof(codes) / sizeof(codes[0])));
				dernier_b = v;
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
#ifdef CAPTURE
	if (cap)
	{
		long f = Fcreate("SONCAP.BIN", 0);
		if (f >= 0)
		{
			Fwrite((short)f, CAP_TAILLE - ((long *)cap)[1], cap);
			Fclose((short)f);
		}
	}
#endif
	// part du processeur prise par le son = 1 - sans / avec
	long p10 = (avec - sans) * 1000 / avec;
#ifdef ESSAI
	printf("BENCH appels %ld, trames %ld (%ld par appel), morceaux %ld\r\n", (long)mx_appels, (long)son_cycles,
		(long)(son_cycles / mx_appels), (long)mx_morceaux);
	printf("BENCH mixage seul %ld.%ld %%, lecteur seul %ld.%ld %%\r\n", (mesure_mix - sans) * 1000 / mesure_mix / 10,
		(mesure_mix - sans) * 1000 / mesure_mix % 10, (mesure_lect - sans) * 1000 / mesure_lect / 10,
		(mesure_lect - sans) * 1000 / mesure_lect % 10);
#ifdef PREP
	printf("BENCH mixeur prepare sans ses boucles : %ld.%ld %%\r\n", (mesure_sb - sans) * 1000 / mesure_sb / 10,
		(mesure_sb - sans) * 1000 / mesure_sb % 10);
	printf("BENCH ni lecteur ni mixage : %ld.%ld %%\r\n", (mesure_rien - sans) * 1000 / mesure_rien / 10,
		(mesure_rien - sans) * 1000 / mesure_rien % 10);
#endif
#endif
	{
		extern u32 son_retards;
		printf("BENCH son : %ld retards de l'ecriture\r\n", (long)son_retards);
#ifdef PREP
		printf("BENCH son : %ld notes du mixeur prepare\r\n", (long)son_prep_notes);
#endif
	}
	printf("BENCH son %ld Hz : etalon %ld VBL sans son, %ld avec : %ld.%ld %% du processeur\r\n",
		FREQ ? 12517L : 6258L, sans, avec, p10 / 10, p10 % 10);
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

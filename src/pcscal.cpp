//======================================================================================================================
//	Calibration de l'affichage PhotoChrome (src/pcs.s) : a quel pixel chaque couleur change-t-elle de valeur ?
//	Ligne y : tous ses pixels de la couleur y mod 16. Palettes : Blitter 0 rouge, 1 vert, 2 bleu ; 68000 (couleurs
//	6-15) blanc, jaune avant la ligne 0. Capture avec les bordures (HATARI_EXTRA="--borders on"), lue par
//	tools-py/pcs_calibre.py : table des positions (tools-py/make_pcs.py).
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

extern "C"
{
	void pcs_ouvrir();
	void pcs_fermer();
	void pcs_montrer(const u8 *image, const u16 *bch, const u16 *cch, long lignes);
	long pcs_entree();
	extern volatile u32 pcs_vbls;
	extern void *pcs_suite;
}

#ifndef LIGNES
#define LIGNES 226
#endif
#ifndef MOTIF
#define MOTIF 0
#endif
#ifndef DUREE
#define DUREE 3000								// VBL avant de quitter
#endif

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);
	machinestate.configure();
	if (!bSTE)
		return -1;
	const long n_img = 160 + 224L * (LIGNES + 4);
	u8 *img0 = (u8 *)Malloc(n_img + 256);
	u16 *bch = (u16 *)Malloc(2 * 42L * LIGNES);
	u16 *cch = (u16 *)Malloc(2 * 10L * (LIGNES + 1));
	if (!img0 || !bch || !cch)
		return -1;
	u8 *img = (u8 *)(((u32)img0 + 255) & ~255);
	for (long k = 0; k < n_img; k++)
		img[k] = 0;
	for (s16 y = 0; y < LIGNES; y++)
	{
		u16 *l = (u16 *)(img + 160 + 224L * y);
		s16 c = y & 15;
		for (s16 g = 0; g < 28; g++)			// (26 groupes visibles + les 16 octets caches)
		{
#if MOTIF											// MOTIF : groupes alternes (couleurs 14 et 15), pixel 0 de chaque
			c = (g & 1) ? 15 : 14;						//  groupe en couleur 13 (alignement image / ecran)
			for (s16 p = 0; p < 4; p++)
				*l++ = (u16)(((c >> p) & 1 ? 0x7fff : 0) | ((13 >> p) & 1 ? 0x8000 : 0));
#else
			for (s16 p = 0; p < 4; p++)
				*l++ = (c >> p) & 1 ? 0xffff : 0;
#endif
		}
	}
	static const u16 coul[3] = { 0xf00, 0x0f0, 0x00f };
	for (s16 y = 0; y < LIGNES; y++)
		for (s16 p = 0; p < 3; p++)
			for (s16 k = 0; k < 14; k++)
				bch[42 * y + 14 * p + k] = coul[p];
	for (s16 k = 0; k < 10; k++)
		cch[k] = 0xff0;
	for (s16 y = 0; y < LIGNES; y++)
		for (s16 k = 0; k < 10; k++)
			cch[10 + 10 * y + k] = MOTIF ? (k == 8 ? 0x0ff : 0xf0f) : 0xfff;

	machinestate.save();
	machinestate.claim();
	pcs_ouvrir();
	pcs_montrer(img, bch, cch, LIGNES);
	u32 v0 = pcs_vbls;
	while (pcs_vbls - v0 < DUREE)
		if (pcs_entree() & 3)
			break;
	pcs_fermer();
	machinestate.restore();
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

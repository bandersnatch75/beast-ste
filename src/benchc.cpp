//======================================================================================================================
//	Banc de mesure des primitives de composition de la plaine (voir docs/plaine-ste.md)
//	Chaque primitive traite 175 lignes x 21 groupes, REPET fois ; duree comptee en VBL (_vbclock).
//	Resultat : cycles par groupe de 16 px (8 MHz, 160256 cycles par VBL), sur la console TOS.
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
	void b_vide(void *dst, void *src, long lignes);
	void b_vide_movem(void *dst, void *src, long lignes);
	void b_vide_d16(void *dst, void *src, long lignes);
	void b_melange_reg(void *dst, void *src, long lignes);
	void b_melange_imm(void *dst, void *src, long lignes);
	void b_sprite_melange(void *dst, void *src, long lignes);
	void b_sprite_plein(void *dst, void *src, long lignes);
	void b_vide_blit(void *dst, void *src, long lignes);
}

typedef void (*primitive_t)(void *, void *, long);

static const int LIGNES = 175;
static const int GROUPES = 21;
static const int REPET = 40;
static const long CYCLES_VBL = 160256;

static volatile u32 *const vbclock = (volatile u32 *)0x462;

// tampons : source et destination de 175 lignes x 21 groupes x 8 octets
static u8 tampon_src[LIGNES * GROUPES * 8];
static u8 tampon_dst[LIGNES * GROUPES * 8];

static void mesurer(const char *nom, primitive_t f)
{
	// se caler sur une VBL pour ne pas compter une fraction
	u32 t = *vbclock;
	while (*vbclock == t) { }
	t = *vbclock;
	for (int n = 0; n < REPET; n++)
		f(tampon_dst, tampon_src, LIGNES);
	u32 vbl = *vbclock - t;
	// cycles par groupe x 10 (une decimale), en entiers
	long c10 = (long)vbl * CYCLES_VBL * 10 / ((long)REPET * LIGNES * GROUPES);
	printf("BENCH %-16s %4ld.%ld cycles/groupe (%ld VBL)\r\n", nom, c10 / 10, c10 % 10, (long)vbl);
}

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);

	printf("Banc composition plaine (STE)\r\n");
	mesurer("vide", b_vide);
	mesurer("vide_movem", b_vide_movem);
	mesurer("vide_d16", b_vide_d16);
	mesurer("vide_blit", b_vide_blit);
	mesurer("melange_reg", b_melange_reg);
	mesurer("melange_imm", b_melange_imm);
	mesurer("sprite_melange", b_sprite_melange);
	mesurer("sprite_plein", b_sprite_plein);
	printf("BENCH fin\r\n");

	Crawcin();
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

// Petites tables de l'original : lues dans TABLES.BIN au depart (tools-py/make_tables.py : depuis les disques du joueur,
// docs/byod-ste.md), pas dans le programme. Inclus par plaine.cpp et souter.cpp, avant leur logique.
#ifndef TABLES_SRC_H
#define TABLES_SRC_H
#include "../build/data/tables.h"

static u8 tables_bin[TB_TAILLE] __attribute__((aligned(2)));

#define TB_S8(t) ((const s8 *)(tables_bin + (t)))
#define TB_S16(t) ((const s16 *)(tables_bin + (t)))
#define fosse_marche TB_S8(TB_FOSSE)
#define fosse_saut TB_S8(TB_FOSSE + 25)
#define m_chute8 TB_S8(TB_M_CHUTE8)
#define eb_chute_tombe TB_S8(TB_EB_CHUTE_TOMBE)
#define eb_chute_proj TB_S8(TB_EB_CHUTE_PROJ)
#define ch_chute TB_S8(TB_CH_CHUTE)
#define b_rebond TB_S8(TB_B_REBOND)
#define mon2_table ((const s16 (*)[2])(tables_bin + TB_MON2))
#define guerrier_table ((const s16 (*)[6])(tables_bin + TB_GUERRIER))
#define guerg_table ((const s16 (*)[6])(tables_bin + TB_GUERG))
#define pf_guerriers TB_S16(TB_PF_GUERRIERS)
#define pf_guerriersg TB_S16(TB_PF_GUERRIERSG)

static bool tables_lire()
{
	long f = Fopen("TABLES.BIN", 0);
	if (f < 0)
		return false;
	long n = Fread((short)f, TB_TAILLE, tables_bin);
	Fclose((short)f);
	return n == TB_TAILLE;
}
#endif

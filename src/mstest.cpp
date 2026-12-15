//======================================================================================================================
//	MSTEST.PRG : Mega STE, $ffff8e21 = 0 (8 MHz), 1, 2, 3 (16 MHz et cache), pour la version 16 MHz du jeu. Les
//	documentations se contredisent sur 1 et 2 (Paranoid : bit 0 = vitesse ; Hatari : bit 1) : les vitesses le diront.
//	1. compteur d'adresse video ($ff8207/09) : part de la ligne ou il reste sur la fin de ligne (bord : ~37 % a toutes les
//	   vitesses ; Hatari a 16 MHz : ~69 %, defaut de l'emulateur) ; c'est ce que la liste d'affichage attend ;
//	2. cache et Blitter : memoire lue par le 68000, ecrite par le Blitter, relue : mots perimes ;
//	3. vitesses (tics de 5 ms) : calcul, copie par le 68000, copie par le Blitter.
//	Resultats a l'ecran (photo).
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

#define dire printf

#define REG8(a) (*(volatile u8 *)(a))
#define REG16(a) (*(volatile u16 *)(a))
#define REG32(a) (*(volatile u32 *)(a))

static const int N = 2400;					// (dans la meme image)
static u16 lu[N];

static void relever()							// N lectures du compteur, interruptions coupees
{
	__asm__ volatile(
		"	move.w	%%sr,-(%%sp)\n"
		"	move.w	#0x2700,%%sr\n"
		"	lea	0xffff8207.w,%%a0\n"
		"	move.l	%0,%%a1\n"
		"	move.w	%1,%%d1\n"
		"1:	movep.w	0(%%a0),%%d0\n"
		"	move.w	%%d0,(%%a1)+\n"
		"	dbra	%%d1,1b\n"
		"	move.w	(%%sp)+,%%sr\n"
		: : "g"((u16 *)lu), "i"(N - 1) : "d0", "d1", "a0", "a1", "cc", "memory");
}

static void blitter(const u16 *src, u16 *dst, u16 mots, u16 lignes, bool copie)
{
	REG16(0xffff8a20) = 2;
	REG16(0xffff8a22) = 2;
	REG32(0xffff8a24) = (u32)src;
	REG16(0xffff8a28) = 0xffff;
	REG16(0xffff8a2a) = 0xffff;
	REG16(0xffff8a2c) = 0xffff;
	REG16(0xffff8a2e) = 2;
	REG16(0xffff8a30) = 2;
	REG32(0xffff8a32) = (u32)dst;
	REG16(0xffff8a36) = mots;
	REG16(0xffff8a38) = lignes;
	REG8(0xffff8a3a) = 2;
	REG8(0xffff8a3b) = copie ? 3 : 15;
	REG8(0xffff8a3d) = 0;
	REG8(0xffff8a3c) = 0xc0;						// bus garde
	while (REG8(0xffff8a3c) & 0x80) { }
}

static u32 tics() { return REG32(0x4ba); }
static u32 debut()
{
	u32 t = tics();
	while (tics() == t) { }
	return t + 1;
}

static bool mega_ste()							// cookie _MCH = $00010010 (bMegaSTE d'AGT : pas lu sans configure)
{
	const u32 *c = (const u32 *)REG32(0x5a0);
	for (; c && c[0]; c += 2)
		if (c[0] == 0x5f4d4348)
			return c[1] == 0x00010010;
	return false;
}

int AGT_EntryPoint()
{
	bool mega = mega_ste();
	g_tracked_allocation_ += (int)(&end);
	static const u8 VIT[4] = { 0, 1, 2, 3 };
	static const char *NOM[4] = { "mode 0: 8 MHz", "mode 1", "mode 2", "mode 3: 16 MHz+cache" };
	dire("MSTEST: Mega STE 8/16 MHz test%s\r\n\r\n", mega ? "" : " (not a Mega STE: speed unchanged)");
	u16 *a = (u16 *)Malloc(65536), *b = a + 16384;	// 2 x 32 Ko
	if (!a)
	{
		dire("not enough memory\r\n");
		Crawcin();
		return 0;
	}
	for (int v = 0; v < 4; v++)
	{
		if (mega)
			REG8(0xffff8e21) = VIT[v];
		// 1. compteur video : apres le haut de l'ecran (le compteur a bouge de 10 lignes)
		u16 base = (u16)(((u32)REG8(0xffff8201) << 16 | (u32)REG8(0xffff8203) << 8 | REG8(0xffff820d)) & 0xffff);
		do { } while ((u16)(((u16)REG8(0xffff8207) << 8 | REG8(0xffff8209)) - base) != 0);
		while (((u16)(((u16)REG8(0xffff8207) << 8 | REG8(0xffff8209)) - base)) < 1600) { }
		relever();
		long bord = 0, total = 0, lignes = 0;
		int deb = -1;
		for (int i = 1; i < N; i++)					// debut d'un bord : premiere valeur multiple de 160, qui reste
			if (lu[i] != lu[i - 1] && (u16)(lu[i] - base) % 160 == 0 && i + 1 < N && lu[i + 1] == lu[i])
			{
				int j = i;
				while (j < N && lu[j] == lu[i])
					j++;
				if (j == N)
					break;
				if (deb >= 0)
				{
					total += i - deb;
					lignes++;
				}
				deb = i;
				bord += lignes || deb == i ? j - i : 0;
			}
		long nb = lignes + 1;
		dire("%s ($8e21=%02x)\r\n", NOM[v], REG8(0xffff8e21));
		if (lignes > 0)
		{
			dire("  counter: %ld lines, %ld.%ld reads/line, border %ld%%\r\n", lignes, total / lignes,
				total * 10 / lignes % 10, bord * 100 * lignes / nb / total);
		}
		else
			dire("  counter: no line found (%04x %04x %04x)\r\n", lu[0], lu[1], lu[2]);
		// 2. cache et Blitter : 8 Ko lus (dans le cache), remplis par le Blitter, relus
		long faux = 0, faux2 = 0;
		for (int passe = 0; passe < 20; passe++)
		{
			for (int i = 0; i < 4096; i++)
				a[i] = 0x1234;
			u16 s = 0;
			for (int i = 0; i < 4096; i++)
				s += ((volatile u16 *)a)[i];
			blitter(b, a, 64, 64, false);
			for (int i = 0; i < 4096; i++)
				faux += ((volatile u16 *)a)[i] != 0xffff;
			for (int i = 0; i < 4096; i++)			// et l'inverse : ecrit par le 68000, copie par le Blitter
				a[i] = (u16)(i * 7 + passe);
			blitter(a, b, 64, 64, true);
			for (int i = 0; i < 4096; i++)
				faux2 += ((volatile u16 *)b)[i] != (u16)(i * 7 + passe);
		}
		dire("  stale words: Blitter->CPU %ld, CPU->Blitter->CPU %ld\r\n", faux, faux2);
		// 3. vitesses
		u32 t0 = debut();
		for (int k = 0; k < 10; k++)
			__asm__ volatile("	move.w	#19999,%%d1\n1:	mulu	#3,%%d0\n	dbra	%%d1,1b\n" : : : "d0", "d1", "cc");
		u32 t1 = debut();
		for (int k = 0; k < 20; k++)
			__asm__ volatile("	move.l	%0,%%a0\n	move.l	%1,%%a1\n	move.w	#1023,%%d1\n"
				"1:	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n"
				"	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n	move.l	(%%a0)+,(%%a1)+\n"
				"	dbra	%%d1,1b\n" : : "g"(a), "g"(b) : "d1", "a0", "a1", "cc", "memory");
		u32 t2 = debut();
		for (int k = 0; k < 20; k++)
			blitter(a, b, 64, 256, true);
		u32 t3 = debut();
		dire("  time: multiply %ld, copy CPU %ld, copy Blitter %ld\r\n", (long)(t1 - t0), (long)(t2 - t1), (long)(t3 - t2));
	}
	if (mega)
		REG8(0xffff8e21) = 0;
	printf("\r\nPlease take a photo of this screen, then press a key.\r\n");
	Crawcin();
	Mfree(a);
	return 0;
}

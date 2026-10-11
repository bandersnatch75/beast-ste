//======================================================================================================================
//	Prototype de la plaine (STE, AGT) : voir docs/plaine-ste.md
//
//	Lignes 0-174 : "ruban" (lignes de 21 groupes de 16 px qui se suivent en memoire) qui defile en materiel avec le
//	premier plan (arbres) : un groupe d'arbre a toujours la meme adresse, quelle que soit la camera. A chaque image,
//	le fond est recompose dans les groupes vides (copie) et melanges (masque) ; les groupes pleins deja dessines dans ce
//	tampon ne coutent rien. Lignes 175-199 : herbe, recopiee (le mur viendra ensuite).
//	Palette par zone, changee en cours d'image par Nickel (AGT).
//
//	Variantes : -DCAMERA=n (camera de depart, px du premier plan), -DAUTOTEST=1 (marche a droite en continu ; 2 : a gauche),
//	-DBENCH=n (mesure : n images sans attente, temps par image sur la console), -DFIGE=n (un tick par image,
//	l'image n reste affichee : captures comparables au pixel pres).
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

#include "plaine.h"

machine machinestate;

S_SUPER_SSP(AGT_CONFIG_STACK);

AGT_MAIN;

#ifndef CAMERA
#define CAMERA (2 * PL_BASE_DEPART)			// depart de l'original : camera $c1c = 2 x base $60e
#endif
#ifndef AUTOTEST
#define AUTOTEST 0
#endif
#ifndef BENCH
#define BENCH 0
#endif
#ifndef FIGE
#define FIGE 0
#endif
#ifndef SANS_COULEURS
#define SANS_COULEURS 0
#endif
#ifndef MODE200
#define MODE200 0
#endif
#ifndef BENCH_PARTIE
#define BENCH_PARTIE 0
#endif
#ifndef BENCH_ETAPES
#define BENCH_ETAPES 0
#endif
#ifndef BENCH_ETALON
#define BENCH_ETALON 0
#endif
#ifndef BENCH_DOUBLE
#define BENCH_DOUBLE 0
#endif
#ifndef COMPILE
#define COMPILE 1
#endif
#ifndef FICHIER
#define FICHIER "PLAINE.BIN"
#endif
#ifndef COMPO_C
#define COMPO_C 0
#endif

static const int H = 200;
static const int AP_H = 175;					// lignes du premier plan (7 rangees de 25)
static const int NG = 21;						// groupes par ligne du ruban (320 px + 1 pour le defilement fin)
static const int RUBAN_LIGNE = NG * 8;			// 168 octets
static const int NG_SRC = 40;					// groupes par ligne de fond (2 motifs de 320 px)
static const int RANGEES = 7;
static const int RUBAN_TAILLE = RUBAN_LIGNE * (H + 1) + 8 * (PL_CARTE_COLS * 2 + NG) + 256;
// Ligne Nickel ou commence l'affichage : 28, une ligne avant la zone standard des 200 lignes (Hatari, bordures
// visibles : zone standard = lignes 29-228 ; a 29, le changement d'ecran arrive trop tard et l'affichage ne commence
// qu'a la zone standard). La ligne 28 montre la ligne -1 du ruban, effacee a chaque image (noire).
static const int LIGNE_ECRAN0 = 28;

// donnees (PLAINE.BIN)
static u8 *dat;
static const u8 *fond;
static const u16 *phases;
static const u8 *carte;
static const u8 *ttypes;
static const u32 *tdata;
static const u16 *pal;
static u32 *ctab;								// tuiles compilees : [variante 3][tuile][ligne 25] adresses

// deux rubans (double tampon) et la fenetre (premier groupe) de leur derniere image
static u8 *ruban[2];
static s16 fenetre_prec[2] = { -1000, -1000 };

static shifter_ste shift;

// composition en assembleur (src/compo.s)
struct bande_t { s16 n; s16 libre; const u8 *src; };
struct compo_t { u8 *dst; const u8 *carte; const u32 *tuiles; s16 nb; s16 libre; bande_t b[12]; };
extern "C"
{
	void composer_plan(const compo_t *cfg);
	void composer_code(const compo_t *cfg);
	void code_copie();
	void code_fin_ligne();
	void composer_bord(u8 *dst, const u8 *carte, const u32 *tuiles, long groupe, const compo_t *cfg, long k8);
	void copier_lignes(u8 *dst, const u8 *src, long lignes);
	extern long compo_impair;
	void boucle_etalon(long n);
}
static const int REC = 32;						// enregistrement d'une ligne de tuile (voir compo.s)
static u8 *recs;								// [tuile][ligne 25] enregistrements
static u32 tuile_recs[PL_NTUILES];				// tuile -> ses enregistrements
static u8 *carte_r;								// carte de rendu : tuiles vides -> 0
static s16 bandes_y0[16], nb_bandes;			// bandes du fond (lignes de meme decalage), y0 et fin (H)
static const u8 *fond_bandes[16];				// fond de la premiere ligne de chaque bande (version 0, groupe 0)

// ---------------------------------------------------------------------------------------------------------------------

static bool charger(const char *nom)
{
	long f = Fopen(nom, 0);
	if (f < 0)
		return false;
	// taille du fichier (variable : le code des tuiles compilees depend du seuil des trous figes)
	long taille = Fseek(0, (short)f, 2);
	Fseek(0, (short)f, 0);
	dat = (u8 *)Malloc(taille);
	if (!dat)
		return false;
	long lu = Fread((short)f, taille, dat);
	Fclose((short)f);
	if (lu != taille)
		return false;
	const u32 *offs = (const u32 *)dat;
	fond = dat + offs[PL_FOND];
	phases = (const u16 *)(dat + offs[PL_PHASES]);
	carte = dat + offs[PL_CARTE];
	ttypes = dat + offs[PL_TTYPES];
	tdata = (const u32 *)(dat + offs[PL_TDATA]);
	pal = (const u16 *)(dat + offs[PL_PAL]);
	ctab = (u32 *)(dat + offs[PL_CTAB]);
	u32 code = (u32)(dat + offs[PL_CODE]);
	for (s32 i = 0; i < 3L * PL_NTUILES * 25; i++)
		ctab[i] += code;						// offsets -> adresses
	return true;
}

static bool meme_bande(s16 a, s16 b)
{
	return phases[a * 3] == phases[b * 3] && phases[a * 3 + 1] == phases[b * 3 + 1]
		&& phases[a * 3 + 2] == phases[b * 3 + 2];
}

// enregistrements des lignes de tuiles et carte de rendu (compo.s)
static bool preparer_compo()
{
	recs = (u8 *)Malloc((s32)PL_NTUILES * 25 * REC);
	carte_r = (u8 *)Malloc((s32)PL_CARTE_COLS * RANGEES);
	if (!recs || !carte_r)
		return false;
	static u8 vide[PL_NTUILES];
	for (s16 t = 0; t < PL_NTUILES; t++)
	{
		tuile_recs[t] = (u32)(recs + (s32)t * 25 * REC);
		vide[t] = 1;
		for (s16 ly = 0; ly < 25; ly++)
		{
			s32 i = ((s32)t * 25 + ly) * 2;
			u8 t0 = ttypes[i], t1 = ttypes[i + 1];
			if (t0 || t1)
				vide[t] = 0;
			u8 *r = recs + ((s32)t * 25 + ly) * REC;
			*(u16 *)r = (u16)((t0 * 4 + t1) * 4);
			r[2] = t0 * 4;
			r[3] = t1 * 4;
			u32 *d = (u32 *)(r + 4);
			for (s16 k = 0; k < 6; k++)
				d[k] = tdata[i * 3 + k];
		}
	}
	for (s32 i = 0; i < (s32)PL_CARTE_COLS * RANGEES; i++)
		carte_r[i] = vide[carte[i]] ? 0 : carte[i];
	nb_bandes = 0;
	for (s16 y = 0; y < H; y++)
		if (y == 0 || y == AP_H || !meme_bande(y, y - 1))
			bandes_y0[nb_bandes++] = y;
	bandes_y0[nb_bandes] = H;
	for (s16 k = 0; k < nb_bandes; k++)
		fond_bandes[k] = fond + (s32)bandes_y0[k] * 16 * NG_SRC * 8;
	return true;
}

// decalage o de la bande de la ligne y (comme l'original : fonction de la base seule)
static inline s16 decalage(s16 y, s32 base)
{
	const u16 *p = &phases[y * 3];
	u32 v = ((u32)base * p[0] + p[1]) / p[2];
	return (s16)(v % 320);
}

// ---------------------------------------------------------------------------------------------------------------------
//	Composition d'une image dans le ruban b, camera = px du premier plan (2 x base)

static void composer(s16 b, s32 camera)
{
	s32 base = camera >> 1;
	s16 w0 = (s16)((camera + 3) >> 4);			// premier groupe du monde visible
	s16 pw0 = fenetre_prec[b];
	u8 *r = ruban[b];
	s16 o = -1;

	// ligne -1 (affichee dans la bordure, juste avant l'image) : noire
	u32 *noir = (u32 *)(r - RUBAN_LIGNE + 8 * (s32)w0);
	for (s16 k = 0; k < 2 * NG; k++)
		*noir++ = 0;

	for (s16 y = 0; y < H; y++)
	{
		// meme bande que la ligne precedente : meme decalage
		if (y == 0 || phases[y * 3] != phases[(y - 1) * 3] || phases[y * 3 + 1] != phases[(y - 1) * 3 + 1]
			|| phases[y * 3 + 2] != phases[(y - 1) * 3 + 2])
			o = decalage(y, base);
		s32 u = ((s32)o - camera - 19) % 320;
		if (u < 0)
			u += 320;
		s16 v = (s16)(u & 15);
		s16 j0 = (s16)((w0 + (u >> 4)) % 20);
		const u32 *src = (const u32 *)(fond + (((s32)y * 16 + v) * NG_SRC + j0) * 8);
		u32 *dst = (u32 *)(r + (s32)RUBAN_LIGNE * y + 8 * (s32)w0);

		if (y >= AP_H)
		{
			for (s16 k = 0; k < NG; k++)
			{
				*dst++ = *src++;
				*dst++ = *src++;
			}
			continue;
		}

		s16 rangee = y / 25, ly = y % 25;
		for (s16 k = 0; k < NG; k++)
		{
			s16 w = w0 + k;
			u8 tuile = carte[(w >> 1) * RANGEES + rangee];
			s32 i = ((s32)tuile * 25 + ly) * 2 + (w & 1);
			u8 type = ttypes[i];
			if (type == 0)
			{
				dst[0] = src[0];
				dst[1] = src[1];
			}
			else
			{
				const u32 *t = &tdata[i * 3];
				if (type == 1)
				{
					u32 m = t[0];
					dst[0] = (src[0] & m) | t[1];
					dst[1] = (src[1] & m) | t[2];
				}
				else if (w < pw0 || w >= pw0 + NG)		// plein, pas encore dans ce tampon
				{
					dst[0] = t[1];
					dst[1] = t[2];
				}
			}
			dst += 2;
			src += 2;
		}
	}
	fenetre_prec[b] = w0;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Divisions 16 bits (divu.w) : les valeurs de la plaine tiennent sur 16 bits ; gcc appellerait sa division 32 bits
//	logicielle (~0.3 VBL par image pour les 11 bandes)

static inline u16 divu16(u32 n, u16 d, u16 *reste)
{
	__asm__("divu.w %1,%0" : "+d"(n) : "dm"(d) : "cc");
	*reste = (u16)(n >> 16);
	return (u16)n;
}

static inline u16 decalage16(s16 y, u16 base)
{
	const u16 *p = &phases[y * 3];
	u16 r, q = divu16((u32)base * p[0] + p[1], p[2], &r);
	divu16(q, 320, &r);
	return r;
}

// plans des rangees de tuiles (compo.s, composer_plan) : PLAN_TAILLE octets par rangee
static const int PLAN_TAILLE = 256;
enum { P_COPIE = 0, P_PAIRE = 4, P_G0 = 8, P_G1 = 12, P_FIN = 16 };
static u8 plans[RANGEES * PLAN_TAILLE];

static void preparer_plans(s16 w0)
{
	for (s16 rg = 0; rg < RANGEES; rg++)
	{
		u16 *e = (u16 *)(plans + rg * PLAN_TAILLE);
		s16 vides = 0;
		for (s16 w = w0; w < w0 + NG; )
		{
			u8 t = carte_r[(s32)(w >> 1) * RANGEES + rg];
			s16 n = (w & 1) ? 1 : (w + 1 < w0 + NG ? 2 : 1);	// groupes de cette tuile dans la fenetre
			if (t == 0)
				vides += n;
			else
			{
				if (vides)
				{
					*e++ = P_COPIE;
					*e++ = (u16)((NG - vides) * 4);
					vides = 0;
				}
				*e++ = n == 2 ? P_PAIRE : (w & 1) ? P_G1 : P_G0;
				*(u32 *)e = tuile_recs[t];
				e += 2;
			}
			w += n;
		}
		if (vides)
		{
			*e++ = P_COPIE;
			*e++ = (u16)((NG - vides) * 4);
		}
		*e = P_FIN;
	}
}

// plans pour les tuiles compilees (composer_code) : pointeurs de tables de 25 adresses de code
static u32 tab_copie[NG + 1][25];				// suite de n groupes vides
static u32 tab_fin[25];							// fin de ligne

static void preparer_tables_code()
{
	for (s16 n = 1; n <= NG; n++)
		for (s16 ly = 0; ly < 25; ly++)
			tab_copie[n][ly] = (u32)code_copie + (NG - n) * 4;
	for (s16 ly = 0; ly < 25; ly++)
		tab_fin[ly] = (u32)code_fin_ligne;
}

static void preparer_plans_code(s16 w0)
{
	for (s16 rg = 0; rg < RANGEES; rg++)
	{
		u32 *e = (u32 *)(plans + rg * PLAN_TAILLE);
		s16 vides = 0;
		for (s16 w = w0; w < w0 + NG; )
		{
			u8 t = carte_r[(s32)(w >> 1) * RANGEES + rg];
			s16 n = (w & 1) ? 1 : (w + 1 < w0 + NG ? 2 : 1);
			if (t == 0)
				vides += n;
			else
			{
				if (vides)
				{
					*e++ = (u32)tab_copie[vides];
					vides = 0;
				}
				s16 var = n == 2 ? 0 : (w & 1) ? 2 : 1;
				*e++ = (u32)&ctab[((s32)var * PL_NTUILES + t) * 25];
			}
			w += n;
		}
		if (vides)
			*e++ = (u32)tab_copie[vides];
		*e = (u32)tab_fin;
	}
}

// ---------------------------------------------------------------------------------------------------------------------
//	Meme composition, en assembleur (src/compo.s)

static void composer_asm(s16 b, s32 camera)
{
	s32 base = camera >> 1;
	s16 w0 = (s16)((camera + 3) >> 4);
	s16 pw0 = fenetre_prec[b];
	u8 *r = ruban[b];

	u32 *noir = (u32 *)(r - RUBAN_LIGNE + 8 * (s32)w0);
	for (s16 k = 0; k < 2 * NG; k++)
		*noir++ = 0;

	static compo_t cfg;
	cfg.dst = r + 8 * (s32)w0;
#if COMPILE
	// les plans ne dependent que de la fenetre (w0) : refaits seulement quand elle avance d'un groupe
	static s16 plans_w0 = -1000;
	if (w0 != plans_w0)
	{
		preparer_plans_code(w0);
		plans_w0 = w0;
	}
#if BENCH_PARTIE == 4
	preparer_plans_code(w0);
#endif
#else
	preparer_plans(w0);
#endif
	cfg.carte = plans;
	cfg.tuiles = tuile_recs;
	cfg.nb = 0;
	compo_impair = w0 & 1;
	u16 c, w0m;
	divu16((u32)(camera + 19), 320, &c);		// (camera + 19) mod 320
	divu16((u32)w0, 20, &w0m);					// w0 mod 20
	for (s16 k = 0; k < nb_bandes; k++)
	{
		s16 y0 = bandes_y0[k], y1 = bandes_y0[k + 1];
		s16 u = (s16)decalage16(y0, (u16)base) - (s16)c;	// (o - camera - 19) mod 320
		if (u < 0)
			u += 320;
		s16 j0 = w0m + (u >> 4);
		if (j0 >= 20)
			j0 -= 20;
		const u8 *src = fond_bandes[k] + ((u & 15) * NG_SRC + j0) * 8;
		if (y0 < AP_H)
		{
			cfg.b[cfg.nb].n = y1 - y0;
			cfg.b[cfg.nb].src = src;
			cfg.nb++;
		}
		else
		{
			copier_lignes(r + (s32)RUBAN_LIGNE * y0 + 8 * (s32)w0, src, y1 - y0);
#if BENCH_PARTIE == 2
			copier_lignes(r + (s32)RUBAN_LIGNE * y0 + 8 * (s32)w0, src, y1 - y0);
#endif
		}
	}
#if COMPILE
	#define COMPOSER_AVANT composer_code
#else
	#define COMPOSER_AVANT composer_plan
#endif
	COMPOSER_AVANT(&cfg);
#if BENCH_PARTIE == 1
	COMPOSER_AVANT(&cfg);
#endif
	// groupes pleins des colonnes qui n'etaient pas dans la fenetre de ce ruban
#if BENCH_PARTIE == 5
	for (s16 w = w0; w < w0 + NG; w++)
		if (w < pw0 || w >= pw0 + NG)
			composer_bord(r + 8 * (s32)w, carte_r + (s32)(w >> 1) * RANGEES, tuile_recs, w & 1, &cfg, 8 * (w - w0));
#endif
	for (s16 w = w0; w < w0 + NG; w++)
		if (w < pw0 || w >= pw0 + NG)
			composer_bord(r + 8 * (s32)w, carte_r + (s32)(w >> 1) * RANGEES, tuile_recs, w & 1, &cfg, 8 * (w - w0));
	fenetre_prec[b] = w0;
}

#if !COMPO_C
#define composer composer_asm
#endif

// ---------------------------------------------------------------------------------------------------------------------
//	Palette : couleurs de la ligne 0 dans les deux tampons, puis un ColourBurst a chaque ligne ou elle change

static nickel_op_t nickel[24];

static void palette_ligne0()
{
	// apres shift.init() (comme les exemples d'AGT)
	for (s16 b = 0; b < 2; b++)
		for (s16 c = 0; c < 16; c++)
			shift.setcolour(b, 0, c, pal[c]);
}

static void preparer_palette()
{
	s16 n = 0;
	nickel[n].type = NE_PortSelect;
	nickel[n].line = LIGNE_ECRAN0;
	nickel[n].index = NickelPort0;
	n++;
	for (s16 y = 1; y < H; y++)
	{
		const u16 *p = &pal[y * 16], *q = &pal[(y - 1) * 16];
		s16 a = 16, z = -1;
		for (s16 c = 0; c < 16; c++)
			if (p[c] != q[c])
			{
				if (a == 16)
					a = c;
				z = c;
			}
		if (z < 0 || SANS_COULEURS)
			continue;
		nickel[n].type = NE_ColourBurst;
		nickel[n].line = LIGNE_ECRAN0 + 1 + y;
		nickel[n].index = a;
		nickel[n].count = z - a + 1;
		nickel[n].pvalues = (void *)&p[a];
		n++;
	}
	nickel[n].type = NE_Stop;
	nickel[n].line = LIGNE_ECRAN0 + H;
	n++;
	shift.load_nickel(nickel, 1);
}

// ---------------------------------------------------------------------------------------------------------------------

static void montrer(s16 b, s32 camera)
{
	shift.setdisplay(0, (u32)(ruban[b] - RUBAN_LIGNE), 320, 336, (u16)(camera + 3), 0, 0);
	shift.advance(0);
}

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);

	printf("Plaine (STE) : chargement...\r\n");
	machinestate.configure();
	if (!bSTE)
	{
		printf("STE requis\r\n");
		Crawcin();
		return -1;
	}
	if (!charger(FICHIER))
	{
		printf("PLAINE.BIN : lecture impossible\r\n");
		Crawcin();
		return -1;
	}
	preparer_tables_code();
	if (!preparer_compo())
	{
		printf("memoire insuffisante\r\n");
		Crawcin();
		return -1;
	}
	for (s16 b = 0; b < 2; b++)
	{
		ruban[b] = (u8 *)Malloc(RUBAN_TAILLE);
		if (!ruban[b])
		{
			printf("memoire insuffisante\r\n");
			Crawcin();
			return -1;
		}
		ruban[b] = (u8 *)(((u32)ruban[b] + RUBAN_LIGNE + 255) & ~255);	// (+ la ligne -1)
	}

	s32 camera = CAMERA;
	s16 dir = AUTOTEST == 2 ? -1 : 1;
	long bench_vbl = 0;

#if BENCH_ETAPES
	static long etapes[4];
	#define ETALON(k) { volatile u32 *vbc = (volatile u32 *)0x462; u32 v0 = *vbc; boucle_etalon(BENCH_ETAPES); etapes[k] = *vbc - v0; }
#else
	#define ETALON(k)
#endif
	{
		ETALON(0);
		machinestate.save();
		shift.configure();
		shift.save();
		machinestate.claim();
		ETALON(1);
		AGT_InstallInputService();
		ETALON(2);

		shift.set_fieldmode(false);
#if MODE200
		shift.init(STLow200);		// mesure : sans Nickel
#else
		preparer_palette();
		shift.init(Nickel);
#endif
		palette_ligne0();
		ETALON(3);
#if BENCH_ETAPES
		key_states[1] = 1;
#endif

		// premiere image dans les deux tampons
		composer(0, camera);
		montrer(0, camera);
		composer(1, camera);

		s16 b = 1;
		s16 vbl_prec = g_vbl;
		s16 image = 0;
#if BENCH
		s16 vbl_debut = g_vbl;
#endif
		for (;;)
		{
			if (key_states[1])			// Echap
				break;
#if BENCH_ETALON
			{
				s16 v0 = g_vbl;
				boucle_etalon(BENCH_ETALON);
				bench_vbl = (s16)(v0 - g_vbl);
				break;
			}
#endif
#if BENCH
			if (image == BENCH)
			{
				bench_vbl = (s16)(vbl_debut - g_vbl);	// (g_vbl d'AGT decroit)
				break;
			}
			s16 ticks = 2;
#else
			// Quality : 25 img/s, une image toutes les 2 VBL au moins ; logique a 50 Hz
			// (g_vbl d'AGT decroit a chaque VBL)
			while ((s16)(vbl_prec - g_vbl) < 2) { }
			s16 ticks = (s16)(vbl_prec - g_vbl);
			vbl_prec = g_vbl;
			if (ticks > 4)
				ticks = 4;
#endif
#if FIGE
			ticks = 1;
			if (image >= FIGE)
				continue;
#endif
			for (s16 t = 0; t < ticks; t++)
			{
#if AUTOTEST || BENCH
				camera += 2 * dir;		// marche : base + 1 px par tick, premier plan 2
				if (camera > 24000)		// demi-tour aux extremites de la carte
					dir = -1;
				if (camera < 32)
					dir = 1;
#else
				if (key_states[0x4d])			// droite
					camera += 2;
				if (key_states[0x4b] && camera > 2)	// gauche
					camera -= 2;
#endif
			}
#if BENCH_PARTIE != 9
			composer(b, camera);		// (9 : mesure des frais hors composition)
#endif
#if BENCH_DOUBLE
			composer(b, camera);		// mesure : cout de la composition = difference avec BENCH seul
#endif
			montrer(b, camera);
			b ^= 1;
			image++;
		}

		shift.restore();
		AGT_RemoveInputService();
		machinestate.restore();
	}

#if BENCH_ETAPES
	printf("BENCH etapes (VBL, %ld sans interruption) : TOS %ld, claim %ld, +entrees %ld, +affichage %ld\r\n",
		(long)BENCH_ETAPES * 10 / 160256, etapes[0], etapes[1], etapes[2], etapes[3]);
#endif
#if BENCH_ETALON
	printf("BENCH etalon : %ld VBL pour %ld cycles (%ld.%02ld VBL sans interruption)\r\n", bench_vbl,
		(long)BENCH_ETALON * 10, (long)BENCH_ETALON * 10 / 160256, ((long)BENCH_ETALON * 10 % 160256) * 100 / 160256);
#elif BENCH
	long c100 = bench_vbl * 100 / BENCH;
	printf("BENCH camera %ld : %ld.%02ld VBL par image (%d images)\r\n", (long)CAMERA, c100 / 100, c100 % 100, BENCH);
#endif
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

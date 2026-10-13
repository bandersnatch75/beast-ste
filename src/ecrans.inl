//======================================================================================================================
//	Ecrans du jeu complet (BEAST.PRG, -DECRANS=1 ; inclus par plaine.cpp), d'apres beast-falcon :
//	- ecran du materiel (ajout du portage, avant l'intro) : machine, TOS, ecran, memoire, Blitter, dans la police du
//	  menu de l'ecran de titre ; materiel incompatible (STF, TT, Falcon, moniteur monochrome, moins de 4 Mo) : message,
//	  une touche, retour au bureau. Dessine par le TOS (XBIOS), avant qu'AGT ne prenne la machine ; pendant ce temps,
//	  chargement de l'intro et calcul de ses fondus ;
//	- intro (beast-falcon src/intro.i) : "Psygnosis presents", "An Amiga game by Reflections", titre "Beast", puis le
//	  grand tableau, en images PhotoChrome (src/pcs.s, tools-py/make_pcs.py), sur la musique de l'intro, aux instants
//	  de l'original ; le bouton (ou Espace) abrege les premiers ecrans, Echap passe l'intro ;
//	- fin de partie (beast-falcon ecran_fin) : crane du Beast, musique de fin, fondus.
//======================================================================================================================

#include "ecrans.h"

extern "C"
{
	void pcs_ouvrir();
	void pcs_fermer();
	void pcs_fondu(const u16 *src, u16 *dst, long mots, const u16 *table);
	void pcs_table(u16 *table, const u16 *niveaux);
	void pcs_montrer(const u8 *image, const u16 *bch, const u16 *cch, long lignes);
	long pcs_entree();
	extern volatile u32 pcs_vbls;
	extern void *pcs_suite;
	extern volatile u32 pcs_sauts;
	void son_fondu();
	void son_arret();
	extern volatile u16 son_fini;
}

static const char VERSION_STE[] = "V0.1";

// XBIOS 5 (Setscreen du ST ; le 4e mot ne sert qu'au Falcon avec rez = 3)
static inline void Setscreen(void *log, void *phys, s16 rez) { VsetScreen(log, phys, rez, 0); }

// ---------------------------------------------------------------------------------------------------------------------
//	Texte en police 5 x 7 dans un ecran du ST : basse resolution (4 plans), ou haute (1 plan, police doublee)

struct ecran_st { u8 *adr; bool haute; };

static void ec_point(const ecran_st &e, s16 x, s16 y, u8 c)
{
	if (e.haute)
	{
		for (s16 dy = 0; dy < 2; dy++)
			for (s16 dx = 0; dx < 2; dx++)
			{
				s16 X = 2 * x + dx, Y = 2 * y + dy;
				u8 *o = e.adr + 80L * Y + (X >> 3);
				if (c)
					*o |= (u8)(0x80 >> (X & 7));
				else
					*o &= (u8)~(0x80 >> (X & 7));
			}
		return;
	}
	u16 *g = (u16 *)(e.adr + 160L * y + ((x >> 4) << 3));
	u16 m = (u16)(0x8000 >> (x & 15));
	for (s16 p = 0; p < 4; p++)
		if ((c >> p) & 1)
			g[p] |= m;
		else
			g[p] &= (u16)~m;
}

static void ec_texte(const ecran_st &e, s16 x, s16 y, const char *t, u8 c)
{
	for (; *t; t++, x += 6)
	{
		u8 ch = (u8)*t;
		if (ch >= 'a' && ch <= 'z')
			ch -= 32;
		if (ch < 32 || ch > 95)
			ch = ' ';
		const u8 *g = police5x7[ch - 32];
		for (s16 r = 0; r < 7; r++)
			for (s16 k = 0; k < 5; k++)
				if (g[r] & (0x10 >> k))
					ec_point(e, x + k, y + r, c);
	}
}

static s16 ec_longueur(const char *t)
{
	s16 n = 0;
	while (t[n])
		n++;
	return n;
}

static void ec_centre(const ecran_st &e, s16 y, const char *t, u8 c)
{
	ec_texte(e, (s16)((320 - 6 * ec_longueur(t)) / 2), y, t, c);
}

// petites aides de mise en forme (pas de sprintf dans l'edition de liens minimale d'AGT)
static char *ec_copie(char *d, const char *s)
{
	while (*s)
		*d++ = *s++;
	*d = 0;
	return d;
}

static char *ec_nombre(char *d, u32 n)
{
	char t[12];
	s16 k = 0;
	do
	{
		t[k++] = (char)('0' + n % 10);
		n /= 10;
	} while (n);
	while (k)
		*d++ = t[--k];
	*d = 0;
	return d;
}

static char *ec_hexa(char *d, u32 n, s16 chiffres)	// BCD (versions, annees)
{
	for (s16 k = chiffres - 1; k >= 0; k--)
		*d++ = "0123456789ABCDEF"[(n >> (4 * k)) & 15];
	*d = 0;
	return d;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Materiel

enum { M_ST, M_STE, M_MEGASTE, M_TT, M_FALCON, M_AUTRE };
struct materiel_t
{
	s16 machine;
	u16 tos, annee;
	bool emutos;
	u8 etos[3];
	bool mono;
	s16 hz;
	u32 memoire;
	bool blitter;
};

static bool cookie(u32 id, u32 *v)
{
	const u32 *jar = *(const u32 *const *)0x5a0;
	if (!jar)
		return false;
	for (; jar[0]; jar += 2)
		if (jar[0] == id)
		{
			*v = jar[1];
			return true;
		}
	return false;
}

static void detecter(materiel_t &m)
{
	u32 mch;
	m.machine = M_ST;							// pas de boite a cookies (TOS 1.0-1.04) : un ST
	if (cookie(0x5f4d4348, &mch))				// '_MCH'
	{
		u16 h = (u16)(mch >> 16);
		m.machine = h == 0 ? M_ST : h == 1 ? ((mch & 0xffff) == 0x10 ? M_MEGASTE : (mch & 0xffff) ? M_AUTRE : M_STE) :
			h == 2 ? M_TT : h == 3 ? M_FALCON : M_AUTRE;
	}
	const u8 *os = *(const u8 *const *)0x4f2;	// _sysbase : en-tete du TOS
	m.tos = *(const u16 *)(os + 2);
	m.annee = (u16)*(const u32 *)(os + 0x18);	// os_date : $MMDDYYYY en BCD
	m.emutos = *(const u32 *)(os + 0x2c) == 0x45544f53;	// 'ETOS'
	m.etos[0] = m.etos[1] = m.etos[2] = 0;
	if (m.emutos && *(const u32 *)(os + 0x34) == 0x4f535848)	// 'OSXH' : version d'EmuTOS
		for (s16 k = 0; k < 3; k++)
			m.etos[k] = os[0x3c + k];
	m.mono = Getrez() == 2 || (m.machine <= M_MEGASTE && !(*(volatile u8 *)0xfffffa01 & 0x80));
	m.hz = (*(volatile u8 *)0xffff820a & 2) ? 50 : 60;
	m.memoire = *(const u32 *)0x42e;			// phystop
	m.blitter = (Blitmode(-1) & 2) != 0;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Images PhotoChrome (tools-py/make_pcs.py) et leurs fondus : 16 paliers comme l'original (palier k : chaque
//	composante - k, sans descendre sous 0 ; 15 = noir), calcules au chargement (pendant l'affichage, le 68000 n'a que
//	~35 lignes libres par trame : trop peu pour les recalculer)

struct image_pcs_t
{
	u8 *fichier;
	const u8 *image;
	u16 *pal[15];								// palettes (Blitter, puis 68000) des paliers 0-14
	s16 lignes;
	long mots;									// mots de palette par palier
};

static u8 *lire_fichier(const char *nom, long *taille);

static bool pcs_charger(image_pcs_t &p, const char *nom)
{
	long t;
	p.fichier = lire_fichier(nom, &t);
	if (!p.fichier || *(const u32 *)p.fichier != 0x50435331)	// 'PCS1'
		return false;
	p.lignes = *(const s16 *)(p.fichier + 4);
	p.image = p.fichier + 8;
	p.pal[0] = (u16 *)(p.fichier + 8 + 160 + 224L * (p.lignes + 2));
	p.mots = 42L * p.lignes + 10L * (p.lignes + 1);
	for (s16 k = 1; k < 15; k++)
		p.pal[k] = 0;
	return true;
}

// composante STE (bit de poids faible en bit 3) <-> niveau 0-15
static inline u16 niv(u16 n) { return (u16)(((n & 7) << 1) | (n >> 3)); }
static inline u16 ste_n(u16 v) { return (u16)(((v & 1) << 3) | (v >> 1)); }

static u16 fondu_ste(u16 c, s16 k)
{
	u16 r = 0;
	for (s16 sh = 0; sh <= 8; sh += 4)
	{
		s16 v = (s16)niv((u16)((c >> sh) & 15)) - k;
		r |= (u16)(ste_n((u16)(v < 0 ? 0 : v)) << sh);
	}
	return r;
}

// tables des 14 paliers intermediaires (4096 mots chacune), puis les palettes de chaque palier (src/pcs.s : ~30 cycles
// par couleur)
static bool pcs_paliers(image_pcs_t &p, u16 *tables)
{
	for (s16 k = 1; k < 15; k++)
	{
		p.pal[k] = (u16 *)Malloc(2 * p.mots);
		if (!p.pal[k])
			return false;
		pcs_fondu(p.pal[0], p.pal[k], p.mots, tables + 4096L * (k - 1));
	}
	return true;
}

static void tables_fondu(u16 *tables)
{
	for (s16 k = 1; k < 15; k++)
	{
		u16 niveaux[16];
		for (u16 n = 0; n < 16; n++)
			niveaux[n] = fondu_ste(n, k);
		pcs_table(tables + 4096L * (k - 1), niveaux);
	}
}

static void pcs_liberer(image_pcs_t &p)
{
	for (s16 k = 14; k >= 1; k--)
		if (p.pal[k])
			Mfree(p.pal[k]);
	if (p.fichier)
		Mfree(p.fichier);
	p.fichier = 0;
}

static void pcs_palier(const image_pcs_t &p, s16 k)
{
	if (k >= 15)
		pcs_montrer(0, 0, 0, 2);
	else
		pcs_montrer(p.image, p.pal[k], p.pal[k] + 42L * p.lignes, p.lignes);
}

// ---------------------------------------------------------------------------------------------------------------------
//	Ecran du materiel (TOS) et chargement de l'intro

static void *tos_log, *tos_phys;
static s16 tos_rez;
static u16 tos_pal[16];
static u8 *ecran_tos, *ecran_tos_bloc;			// ecran de cet ecran (libere apres l'intro)

static const int INTRO_NB = 4;
static image_pcs_t intro_img[INTRO_NB];
static const char *const intro_noms[INTRO_NB] = { "PSY.PCS", "REFL.PCS", "TITRE.PCS", "TABLEAU.PCS" };
static u8 *intro_son, *intro_corr;
static long intro_t_corr;

#ifndef MATERIEL_VBL
#define MATERIEL_VBL 150						// ecran du materiel : au moins 3 s (une touche l'abrege)
#endif

static void tos_restaurer()
{
	Setscreen(tos_log, tos_phys, tos_rez);
	Setpalette(tos_pal);
	Vsync();
}

// apres l'intro : ecran du bureau, palette noire jusqu'a la fin (AGT sauve cet etat ; tos_restaurer remet la
// palette du bureau), ecran du materiel libere
static void tos_rendre()
{
	static const u16 noir[16] = { 0 };
	Setscreen(tos_log, tos_phys, tos_rez);
	Setpalette((void *)noir);
	Vsync();
	Vsync();
	Mfree(ecran_tos_bloc);
	ecran_tos = 0;
}

static bool charger_intro()
{
	for (s16 i = 0; i < INTRO_NB; i++)
		if (!pcs_charger(intro_img[i], intro_noms[i]))
			return false;
	intro_son = lire_fichier("SONINTRO.BIN", &intro_t_corr);
	intro_corr = lire_fichier("SONINTRO.COR", &intro_t_corr);
	if (!intro_son || !intro_corr)
		return false;
	u16 *tables = (u16 *)Malloc(2L * 4096 * 14);
	if (!tables)
		return false;
	tables_fondu(tables);
	bool ok = true;
	for (s16 i = 0; i < INTRO_NB && ok; i++)
		ok = pcs_paliers(intro_img[i], tables);
	Mfree(tables);
	return ok;
}

static void liberer_intro()
{
	if (intro_corr)
		Mfree(intro_corr);
	if (intro_son)
		Mfree(intro_son);
	intro_son = intro_corr = 0;
	for (s16 i = INTRO_NB - 1; i >= 0; i--)
		pcs_liberer(intro_img[i]);
}

// Couleurs de l'ecran du materiel (valeurs du ST : memes sur STF et STE)
enum { EC_NOIR, EC_BLANC, EC_GRIS, EC_VERT, EC_ROUGE, EC_OR, EC_BLEU };
static const u16 ec_palette[16] = { 0x000, 0x777, 0x444, 0x272, 0x722, 0x750, 0x467 };

// false : materiel incompatible (message affiche, touche attendue, ecran du TOS remis)
static bool ecran_materiel()
{
	tos_log = Logbase();
	tos_phys = Physbase();
	tos_rez = Getrez();
	for (s16 c = 0; c < 16; c++)
		tos_pal[c] = (u16)Setcolor(c, -1);
	materiel_t m;
	detecter(m);
	u8 *e0 = (u8 *)Malloc(32000 + 256);
	if (!e0)
		return false;
	ecran_tos_bloc = e0;
	ecran_tos = (u8 *)(((u32)e0 + 255) & ~255);
	son_tampons = son_tampons_allouer();		// (avant les donnees de l'intro, liberees ensuite)
#ifdef MEM_ATTENTE
	printf("BENCH debut : plus grand bloc libre %ld\r\n", (long)Malloc(-1));
#endif
	for (s16 k = 0; k < 32000 / 4; k++)
		((u32 *)ecran_tos)[k] = 0;
	ecran_st e = { ecran_tos, m.mono };
	Setscreen(ecran_tos, ecran_tos, m.mono ? -1 : 0);
	if (!m.mono)
		Setpalette((void *)ec_palette);
	Vsync();

	ec_centre(e, 16, "SHADOW OF THE BEAST", EC_OR);
	ec_centre(e, 28, "ATARI STE VERSION", EC_GRIS);
	static const char *const machines[] = { "ATARI ST", "ATARI STE", "ATARI MEGA STE", "ATARI TT", "ATARI FALCON",
		"UNKNOWN" };
	char t[64], *d;
	s16 y = 56;
	ec_texte(e, 40, y, "MACHINE", EC_GRIS);
	ec_texte(e, 112, y, machines[m.machine], EC_BLANC);
	y += 14;
	ec_texte(e, 40, y, "TOS", EC_GRIS);
	if (m.emutos)
	{
		d = ec_copie(t, "EMUTOS ");
		d = ec_nombre(d, m.etos[0]);
		*d++ = '.';
		d = ec_nombre(d, m.etos[1]);
		if (m.etos[2])
		{
			*d++ = '.';
			d = ec_nombre(d, m.etos[2]);
		}
		d = ec_copie(d, " (");
	}
	else
		d = t;
	d = ec_hexa(d, m.tos >> 8, 1);
	*d++ = '.';
	d = ec_hexa(d, m.tos & 0xff, 2);
	if (!m.emutos)
		d = ec_copie(d, " (");
	else
		d = ec_copie(d, ", ");
	d = ec_hexa(d, m.annee, 4);
	ec_copie(d, ")");
	ec_texte(e, 112, y, t, EC_BLANC);
	y += 14;
	ec_texte(e, 40, y, "SCREEN", EC_GRIS);
	if (m.mono)
		ec_texte(e, 112, y, "MONOCHROME MONITOR", EC_BLANC);
	else
	{
		d = ec_copie(t, "COLOUR (RGB / TV), ");
		d = ec_nombre(d, (u32)m.hz);
		ec_copie(d, " HZ");
		ec_texte(e, 112, y, t, EC_BLANC);
	}
	y += 14;
	ec_texte(e, 40, y, "MEMORY", EC_GRIS);
	d = ec_nombre(t, m.memoire >> 10);
	ec_copie(d, " KB");
	ec_texte(e, 112, y, t, EC_BLANC);
	y += 14;
	ec_texte(e, 40, y, "BLITTER", EC_GRIS);
	ec_texte(e, 112, y, m.blitter ? "YES" : "NO", EC_BLANC);
	ec_texte(e, 318 - 6 * ec_longueur(VERSION_STE), 190, VERSION_STE, EC_GRIS);

	bool ste = m.machine == M_STE || m.machine == M_MEGASTE;
	bool ok = ste && !m.mono && m.memoire >= 0x400000 && m.blitter && bSTE;
	y = 132;
	if (!ok)
	{
		ec_centre(e, y, "SORRY, THIS GAME NEEDS:", EC_ROUGE);
		y += 12;
		const char *manque[4];
		s16 n = 0;
		if (!ste || !bSTE)
			manque[n++] = "AN ATARI STE OR MEGA STE";
		if (m.memoire < 0x400000)
			manque[n++] = "4 MB OF MEMORY";
		if (m.mono)
			manque[n++] = "A COLOUR MONITOR OR TV";
		if (!m.blitter && ste)
			manque[n++] = "A BLITTER";
		for (s16 i = 0; i < n; i++, y += 10)
			ec_centre(e, y, manque[i], EC_ROUGE);
		ec_centre(e, 178, "PRESS A KEY TO RETURN TO THE DESKTOP", EC_GRIS);
		while (Bconstat(2))
			Bconin(2);
		Bconin(2);
		tos_restaurer();
		return false;
	}
	ec_centre(e, 140, "LOADING...", EC_VERT);
	long v0 = *(volatile long *)0x462;
	bool charge = charger_intro();
	if (!charge)
	{
		ec_centre(e, 154, "INTRO FILES MISSING", EC_ROUGE);
		liberer_intro();
	}
	while (*(volatile long *)0x462 - v0 < MATERIEL_VBL && !Bconstat(2))
		Vsync();
	while (Bconstat(2))
		Bconin(2);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Intro (beast-falcon src/intro.i) : instants en VBL depuis le lancement de la musique (valeurs PAL de l'original)

static const u32 INTRO_PSY_FIN = 0x2a8, INTRO_REFL_FIN = 0x58e, INTRO_TITRE = 0x600, INTRO_TITRE_FIN = 0xc30;
static const s16 INTRO_PALIER = 5;				// VBL par palier de fondu (sub_6851e)
#ifndef INTRO_AUTO
#define INTRO_AUTO (10 * 50)					// tableau sans appui : suite apres 10 s (l'original attend le bouton)
#endif
static const s16 INTRO_FONDU_MAXI = 5 * 50;		// attente maximale du fondu de la musique
static u32 intro_t0;
static bool intro_echap;

static bool intro_vbl()							// une VBL ; true : bouton, Espace, Entree ou Echap
{
	u32 v = pcs_vbls;
	while (pcs_vbls == v) { }
	long e = pcs_entree();
	if (e & 2)
		intro_echap = true;
	return (e & 3) != 0;
}

static bool intro_attendre(u32 fin)
{
	while (pcs_vbls - intro_t0 < fin)
		if (intro_vbl())
			return true;
	return false;
}

// fondu d'entree (paliers 15 -> 0), affichee jusqu'a la VBL fin, fondu de sortie ; true : bouton (ecran noir)
static bool intro_image(const image_pcs_t &p, u32 fin)
{
	for (s16 k = 15; k >= 0; k--)
	{
		pcs_palier(p, k);
		for (s16 v = 0; v < INTRO_PALIER; v++)
			if (intro_vbl())
			{
				pcs_palier(p, 15);
				return true;
			}
	}
	if (intro_attendre(fin))
	{
		pcs_palier(p, 15);
		return true;
	}
	for (s16 k = 0; k <= 15; k++)
	{
		pcs_palier(p, k);
		for (s16 v = 0; v < INTRO_PALIER; v++)
			intro_vbl();
	}
	return false;
}

static void intro_tableau(const image_pcs_t &p)
{
	for (s16 k = 15; k >= 0; k--)
	{
		pcs_palier(p, k);
		for (s16 v = 0; v < INTRO_PALIER; v++)
			intro_vbl();
	}
	pcs_entree();								// (un appui pendant le fondu ne compte pas)
	for (s16 v = 0; v < INTRO_AUTO && !intro_echap; v++)
		if (intro_vbl())
			break;
	son_fondu();								// fondu de la musique ($554), jusqu'a sa fin
	for (s16 v = 0; v < INTRO_FONDU_MAXI && !son_fini; v++)
		intro_vbl();
	for (s16 k = 0; k <= 15; k++)
	{
		pcs_palier(p, k);
		for (s16 v = 0; v < INTRO_PALIER; v++)
			intro_vbl();
	}
	son_arret();
	intro_vbl();
}

#ifndef INTRO
#define INTRO 1									// 0 : pas d'intro (variantes de test)
#endif

static bool etape_son(const char *t)			// (mesure, MEM_ATTENTE : trames ou le son n'etait pas fini)
{
#ifdef MEM_ATTENTE
	static u32 s0;
	printf("BENCH %s : son pas fini %ld fois\r\n", t, (long)(pcs_sauts - s0));
	s0 = pcs_sauts;
#else
	(void)t;
#endif
	return false;
}

static void intro()
{
	if (!INTRO || !intro_img[0].fichier)					// (fichiers absents : pas d'intro)
		return;
	intro_echap = false;
#ifndef INTRO_FREQ
#define INTRO_FREQ 0							// 6258 Hz (12517 : le mixage ne tient plus dans le temps libre de
#endif											//  l'affichage PhotoChrome : 68000 sature, voir docs/ecrans-ste.md)
	son_init(intro_son, intro_corr, intro_t_corr / 6, son_tampons, INTRO_FREQ);
	son_musique(0);
#ifndef INTRO_SON
#define INTRO_SON 1
#endif
	pcs_suite = INTRO_SON ? (void *)son_vbl : 0;
	pcs_ouvrir();
	intro_t0 = pcs_vbls;
#define ETAPE(t) etape_son(t)
	bool saut = intro_image(intro_img[0], INTRO_PSY_FIN) || ETAPE("psy") || intro_image(intro_img[1], INTRO_REFL_FIN)
		|| ETAPE("refl") || intro_attendre(INTRO_TITRE) || ETAPE("noir") || intro_image(intro_img[2], INTRO_TITRE_FIN)
		|| ETAPE("titre");
	(void)saut;
	if (!intro_echap)
		intro_tableau(intro_img[3]);
	ETAPE("tableau");
	pcs_montrer(0, 0, 0, 2);
	intro_vbl();
	pcs_fermer();
	pcs_suite = 0;
	son_fin();
#ifdef MEM_ATTENTE
	printf("BENCH intro : %ld VBL, son pas fini a temps %ld fois\r\n", (long)(pcs_vbls - intro_t0), (long)pcs_sauts);
#endif
	*(volatile u16 *)0xffff8240 = 0;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Fin de partie (beast-falcon ecran_fin, loc_2a190 de l'original) : crane du Beast (CRANE.BIN, 16 couleurs), musique
//	de fin (SONFIN, morceau 0) jusqu'a sa fin (au plus FIN_ATTENTE VBL), fondus de 16 paliers de FIN_PALIER VBL. Affiche
//	par la liste d'affichage : une liste sans entree (ligne 0 : adresse ; palette : liste_pal0). Fichiers lus a la
//	mort (memoire : ~110 Ko de moins en permanence).

static const s16 FIN_ATTENTE = 60 * 50, FIN_PALIER = 4;
static u16 crane_pal[16][16];					// paliers 0 (l'image) a 15 (noir)
static volatile u16 liste_crane[LISTE_ENTETE + 2];

// a la mort, dans les copies du fond (fond0b_bloc, 192 Ko, recopiees ensuite) : crane (32 Ko, de quoi afficher), puis
// la banque son de fin et ses corrections (corrigee a chaque fois : image neuve)
static long lire_dans(const char *nom, u8 *d, long max)
{
	long f = Fopen(nom, 0);
	if (f < 0)
		return -1;
	long n = Fread((short)f, max, d);
	Fclose((short)f);
	return n;
}

static void attendre_vbl(s16 n)
{
	for (; n > 0; n--)
	{
		s16 v = g_vbl;
		while (g_vbl == v) { }
	}
}

static void ecran_fin()
{
	static const u16 noir[16] = { 0 };
	son_fin();
	volatile u16 *l = liste_crane;				// liste sans entree : ecran noir d'abord (les copies du fond
	l[0] = 0;									//  vont etre ecrasees)
	l[1] = 0;
	u8 *crane = fond0b_bloc;
	l[4] = (u16)((u32)crane >> 16);
	l[5] = (u16)(u32)crane;
	l[6] = 0;									// HSCROLL, LINEWID
	l[8] = l[9] = 0;							// palette : liste_pal0 (fondus)
	liste_pal0 = noir;
	while (liste_attente) { }
	liste_attente = (u8 *)l;
	while (*(u8 *volatile *)&liste_active != (u8 *)l) { }
	attendre_vbl(1);
	u8 *fs = crane + 32000, *fc = fs + 80000;
	long nc = -1;
	bool ok = lire_dans("CRANE.BIN", (u8 *)crane_pal[0], 32) == 32 && lire_dans("CRANE.BIN", crane, 32032) == 32032;
	if (ok)
	{
		for (s16 k = 0; k < 32000; k++)			// (l'image apres la palette)
			crane[k] = crane[k + 32];
		ok = lire_dans("SONFIN.BIN", fs, 80000) > 0 && (nc = lire_dans("SONFIN.COR", fc, 4096)) > 0;
	}
	if (ok)
	{
		for (s16 k = 1; k < 16; k++)
			for (s16 c = 0; c < 16; c++)
				crane_pal[k][c] = fondu_ste(crane_pal[0][c], k);
		son_init(fs, fc, nc / 6, son_tampons, SON_FREQ);
		for (s16 k = 15; k >= 0; k--)			// fondu d'entree
		{
			attendre_vbl(FIN_PALIER);
			*(const u16 *volatile *)&liste_pal0 = crane_pal[k];
		}
		son_musique(0);							// musique de fin ($2a2ca), jusqu'a son dernier temps
		bool relache = false;					// bouton : il faut l'avoir relache (tenu a la mort)
		for (s16 v = 0; v < FIN_ATTENTE; v++)
		{
			attendre_vbl(1);
			if (key_states[1])
				break;
			bool feu = (joy1 & 0x80) || key_states[0x39];
			if (!feu)
				relache = true;
			else if (relache)
				break;
			if (son_fini && v > 10)
				break;
		}
		for (s16 k = 0; k < 16; k++)			// fondu de sortie
		{
			attendre_vbl(FIN_PALIER);
			*(const u16 *volatile *)&liste_pal0 = crane_pal[k];
		}
		son_fin();
	}
	liste_pal0 = noir;							// (reste noire : seule la liste du crane n'a pas sa palette ;
	attendre_vbl(1);							//  la premiere image de l'ecran de titre la remplace)
	recopier_fond0b();
	son_init(son_image, son_corr, 0, son_tampons, SON_FREQ);	// banque de la plaine (deja corrigee)
}

// ---------------------------------------------------------------------------------------------------------------------
//	Ecran de titre (beast-falcon src/attract.i, attract mode de l'original loc_2a4b8) : la plaine sans heros qui defile
//	comme une marche a droite, sur la musique de la plaine (morceau 1) ; le logo BEAST et le menu dans un bandeau fixe
//	(lignes 0 a TITRE_BANDE - 1 : le ciel, fige) : ses places 9-15 (couleurs des arbres, absents du bandeau) prennent
//	les couleurs du logo, ligne par ligne (degrade de la copperlist de l'original), changees par la liste d'affichage
//	au plus toutes les TITRE_ECART lignes. Menu : la difficulte (Normal, Easy, Story : energie + 0, 10, 30), gauche /
//	droite ou touches 1-3. Bouton (ou Espace) : fondu de la musique, puis la partie. Echap (relachee depuis l'arrivee) :
//	retour au bureau. (Pas de mode graphique : un seul affichage sur STE ; pas de grand arbre.)

#include "titre.h"

static const s16 TITRE_ECART = 3;
static u8 *titre_logo;							// TITREL.BIN (make_ecrans.py)
static u8 *titre_bande;							// bandeau fixe : TITRE_BANDE lignes de 160 octets
static u16 *pal_origine, *pal_jeu;				// palette des lignes 0 a TITRE_BANDE - 1 : d'origine (ciel), en jeu
static u8 *bandeau_jeu[NB_TAMPONS];
static s16 difficulte;
static s16 titre_bouton;						// 0, ou ticks restants du fondu de la musique
static bool titre_echap;						// Echap relachee depuis l'arrivee sur l'ecran de titre
static u8 titre_joy;							// commandes au tick precedent
static const s32 TITRE_CAM0 = 2 * PL_BASE_DEPART, TITRE_CAM_FIN = 2 * (ZONE4_DEBUT - 400);	// (avant la zone 4)
static const char *const diff_noms[3] = { "NORMAL", "EASY", "STORY" };
static const s16 diff_bonus[3] = { 0, 10, 30 };

static inline u16 tl_mot(s16 k) { return *(const u16 *)(titre_logo + 2 * k); }

static bool charger_titre()
{
	long t;
	titre_logo = lire_fichier("TITREL.BIN", &t);
	titre_bande = (u8 *)Malloc((long)TITRE_BANDE * BANDEAU_LIGNE + 2);
	pal_origine = (u16 *)Malloc(2L * 16 * TITRE_BANDE);
	pal_jeu = (u16 *)Malloc(2L * 16 * TITRE_BANDE);
	if (!titre_logo || !titre_bande || !pal_origine || !pal_jeu)
		return false;
	for (s16 k = 0; k < 16 * TITRE_BANDE; k++)	// (avant le bandeau du jeu)
		pal_origine[k] = pal[k];
	return true;
}

// texte bord de noir (police 5 x 7) dans le bandeau
static void titre_texte(s16 x, s16 y, const char *t, u8 c)
{
	ecran_st e = { titre_bande, false };
	for (const char *s = t; *s; s++, x += 6)
	{
		u8 ch = (u8)*s;
		if (ch < 32 || ch > 95)
			ch = ' ';
		const u8 *g = police5x7[ch - 32];
		for (s16 r = 0; r < 7; r++)
			for (s16 k = 0; k < 5; k++)
				if (g[r] & (0x10 >> k))
					for (s16 dy = -1; dy <= 1; dy++)
						for (s16 dx = -1; dx <= 1; dx++)
							ec_point(e, x + k + dx, y + r + dy, 0);
	}
	ec_texte(e, x - 6 * ec_longueur(t), y, t, c);
}

static void titre_menu()
{
	s16 y = (s16)tl_mot(4);
	u32 *d = (u32 *)(titre_bande + (long)BANDEAU_LIGNE * (y - 1));	// fond (ciel) des lignes du menu
	const u32 *s = (const u32 *)(fond0 + (long)FOND0_LIGNE * (y - 1));
	for (s16 l = 0; l < 9; l++, s += FOND0_LIGNE / 4)
		for (s16 k = 0; k < BANDEAU_LIGNE / 4; k++)
			*d++ = s[k];
	char t[40], *p = ec_copie(t, "DIFFICULTY  < ");
	p = ec_copie(p, diff_noms[difficulte]);
	ec_copie(p, " >");
	titre_texte((s16)((320 - 6 * ec_longueur(t)) / 2), y, t, 9);
	titre_texte((s16)(316 - 6 * ec_longueur(VERSION_STE)), y, VERSION_STE, 10);
}

static void titre_bandeau()
{
	for (s16 y = 0; y < TITRE_BANDE; y++)		// le ciel (fond0, decalage 0)
	{
		const u32 *s = (const u32 *)(fond0 + (long)FOND0_LIGNE * y);
		u32 *d = (u32 *)(titre_bande + (long)BANDEAU_LIGNE * y);
		for (s16 k = 0; k < BANDEAU_LIGNE / 4; k++)
			d[k] = s[k];
	}
	s16 ng = (s16)tl_mot(0), h = (s16)tl_mot(1), x = (s16)tl_mot(2), y0 = (s16)tl_mot(3);
	const u16 *s = (const u16 *)(titre_logo + 10 + 14L * TITRE_BANDE);
#ifdef SANS_LOGO
	h = 0;
#endif
	for (s16 y = 0; y < h; y++)
	{
		u16 *d = (u16 *)(titre_bande + (long)BANDEAU_LIGNE * (y0 + y) + (x >> 1));
		for (s16 g = 0; g < ng; g++, s += 5, d += 4)
		{
			u16 m = (u16)~s[0];
			for (s16 p = 0; p < 4; p++)
				d[p] = (u16)((d[p] & m) | s[1 + p]);
		}
	}
	titre_menu();
}

// palette des lignes du bandeau : ciel d'origine (places 0-8) et logo (9-15), changements du logo seulement aux lignes
// ou le ciel change deja, ou a TITRE_ECART lignes au moins des autres entrees de la liste
static void titre_palette()
{
	u16 *pw = (u16 *)pal;
	for (s16 k = 0; k < 16 * TITRE_BANDE; k++)
		pw[k] = pal_origine[k];
	const u16 *lp = (const u16 *)(titre_logo + 10);
	bool ciel[TITRE_BANDE + 1];
	for (s16 y = 1; y < TITRE_BANDE; y++)
	{
		ciel[y] = false;
		for (s16 k = 0; k < 16; k++)
			if (pal_origine[16 * y + k] != pal_origine[16 * (y - 1) + k])
				ciel[y] = true;
	}
	ciel[TITRE_BANDE] = true;					// (fin du bandeau : entree de la liste)
	const u16 *cour = lp;
	s16 dernier = 0;
	for (s16 y = 0; y < TITRE_BANDE; y++)
	{
		const u16 *v = lp + 7 * y;
		bool diff = false;
		for (s16 k = 0; k < 7; k++)
			diff |= v[k] != cour[k];
		bool libre = y >= 2 && y - dernier >= TITRE_ECART && !ciel[y - 1] && !ciel[y + 1] && (y + 2 > TITRE_BANDE
			|| !ciel[y + 2]) && (y < 3 || !ciel[y - 2]);
		if (y == 0 || (diff && (ciel[y] || libre)))
		{
			cour = v;
			if (!ciel[y])
				dernier = y;
		}
		if (ciel[y])
			dernier = y;
		for (s16 k = 0; k < 7; k++)
			pw[16 * y + 9 + k] = cour[k];
	}
	for (s16 k = 0; k < 16; k++)
		pal0_titre[k] = pw[k];
	preparer_palette();
}

static void jeu_palette()
{
	u16 *pw = (u16 *)pal;
	for (s16 k = 0; k < 16 * TITRE_BANDE; k++)
		pw[k] = pal_jeu[k];
	preparer_palette();
}

static void titre_entrer()
{
	ticks_jeu = 0;
	en_titre = true;
	bandeau_h = TITRE_BANDE;
	for (s16 b = 0; b < NB_TAMPONS; b++)
		bandeau[b] = titre_bande;
	titre_bandeau();
	titre_palette();
	plans_deja = false;
	structure_ver++;
	depart_plaine(TITRE_CAM0, false);			// (etat du jeu remis : rien ne bouge que le decor)
	musique = -1;
	son_musique(1);								// musique de l'attract mode (sub_1ea5c)
	titre_bouton = 0;
	titre_echap = false;
	titre_joy = 0xff;							// (directions deja tenues : pas de bascule)
}

static void titre_sortir()
{
	en_titre = false;
	bandeau_h = BANDEAU;
	for (s16 b = 0; b < NB_TAMPONS; b++)
		bandeau[b] = bandeau_jeu[b];
	jeu_palette();
	plans_deja = false;
	structure_ver++;
	energie_bonus = diff_bonus[difficulte];
	depart_plaine(CAMERA, CAMERA == 2 * PL_BASE_DEPART);
	ticks_jeu = 0;
}

// un tick de l'ecran de titre : 0 rien, 1 la partie commence, 2 retour au bureau
static s16 titre_tick(u8 j)
{
	ticks_jeu++;
	cam += 2;									// le fond : un pas de marche a droite (sub_2f840)
	if (cam >= TITRE_CAM_FIN)
		cam = TITRE_CAM0;
	passages_pp();
	if (titre_bouton)							// fondu de la musique ($554), jusqu'a sa fin ($af0)
		return son_fini || --titre_bouton == 0 ? 1 : 0;
#ifdef ECHAP_AUTO
	if (ticks_jeu == ECHAP_AUTO)				// (test : Echap au tick ECHAP_AUTO de l'ecran de titre)
		return 2;
#endif
	if (!key_states[1])
		titre_echap = true;
	else if (titre_echap)
		return 2;
	u8 nouveau = (u8)(j & ~titre_joy);
	titre_joy = j;
#ifdef TITRE_AUTO
	if (ticks_jeu % 100000 == TITRE_AUTO)		// (test : bouton au tick TITRE_AUTO de l'ecran de titre)
		nouveau |= J_FEU;
#endif
	s16 d = difficulte;
	if (nouveau & J_GAUCHE)
		d = d ? d - 1 : 2;
	if (nouveau & J_DROITE)
		d = d < 2 ? d + 1 : 0;
	static const u8 chiffres[3][2] = { { 0x6d, 0x02 }, { 0x6e, 0x03 }, { 0x6f, 0x04 } };	// pave, rangee : 1-3
	for (s16 k = 0; k < 3; k++)
		if (key_states[chiffres[k][0]] || key_states[chiffres[k][1]])
			d = k;
	if (d != difficulte)
	{
		difficulte = d;
		titre_menu();
	}
	if (nouveau & J_FEU)
	{
		son_fondu();
		titre_bouton = INTRO_FONDU_MAXI;
	}
	return 0;
}

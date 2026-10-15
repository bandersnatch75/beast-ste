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

static const char VERSION_STE[] = "V0.3.2";	// (meme numero que beast-falcon depuis la 0.3.2)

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

static const s16 FIN_ATTENTE = 60 * 50, FIN_PALIER = 4, FIN_JINGLE = 175;	// (jingle : 3,5 s)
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

static void ecran_fin(bool jingle = true)
{
	static const u16 noir[16] = { 0 };
	if (jingle)									// jingle de mort : morceau 0 de la banque en cours, dans l'ecran de
	{											//  jeu ($2a1a4 ; l'original le coupe une fois le crane charge, ici
		son_musique(0);							//  une duree fixe : sa 1re phrase ; souterrains : souter.cpp)
		attendre_vbl(FIN_JINGLE);
	}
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

// Fin du jeu (beast-falcon ecran_felicitations ; $386a8, $36350-$3642a de l'original) : boss de la zone 10 abattu,
// fondu de la musique, ecran "Congratulations" (FELIC.BIN, make_ecrans.py felic : couleurs 0-7), fondu d'entree comme
// l'ecran de fin de partie ; l'original s'arrete la (boucle sans fin) : ici jusqu'au bouton (relache puis appuye) ou
// Echap (ou FIN_AUTO VBL, test), fondu de sortie, puis l'ecran de titre.
static void ecran_felicitations()
{
	static const u16 noir[16] = { 0 };
	son_fondu();
	for (s16 v = 0; v < INTRO_FONDU_MAXI && !son_fini; v++)
		attendre_vbl(1);
	son_fin();
	volatile u16 *l = liste_crane;				// liste sans entree : ecran noir d'abord
	l[0] = 0;
	l[1] = 0;
	u8 *img = fond0b_bloc;
	l[4] = (u16)((u32)img >> 16);
	l[5] = (u16)(u32)img;
	l[6] = 0;
	l[8] = l[9] = 0;
	liste_pal0 = noir;
	while (liste_attente) { }
	liste_attente = (u8 *)l;
	while (*(u8 *volatile *)&liste_active != (u8 *)l) { }
	attendre_vbl(1);
	if (lire_dans("FELIC.BIN", (u8 *)crane_pal[0], 32) == 32 && lire_dans("FELIC.BIN", img, 32032) == 32032)
	{
		for (s16 k = 0; k < 32000; k++)			// (l'image apres la palette)
			img[k] = img[k + 32];
		for (s16 k = 1; k < 16; k++)
			for (s16 c = 0; c < 16; c++)
				crane_pal[k][c] = fondu_ste(crane_pal[0][c], k);
		for (s16 k = 15; k >= 0; k--)			// fondu d'entree
		{
			attendre_vbl(FIN_PALIER);
			*(const u16 *volatile *)&liste_pal0 = crane_pal[k];
		}
		bool relache = false;
		for (s16 v = 0; ; v++)
		{
			attendre_vbl(1);
#ifdef FIN_AUTO
			if (v >= FIN_AUTO)
				break;
			continue;
#endif
			if (key_states[1])
				break;
			bool feu = (joy1 & 0x80) || key_states[0x39];
			if (!feu)
				relache = true;
			else if (relache)
				break;
		}
		for (s16 k = 0; k < 16; k++)			// fondu de sortie
		{
			attendre_vbl(FIN_PALIER);
			*(const u16 *volatile *)&liste_pal0 = crane_pal[k];
		}
	}
	liste_pal0 = noir;
	attendre_vbl(1);
	recopier_fond0b();
}

// ---------------------------------------------------------------------------------------------------------------------
//	Ecran de chargement (beast-falcon src/chargement.i, loc_2a74e-$2aa16 de l'original), entre l'ecran de titre et la
//	partie : image (CH<nom>.BIN, make_ecrans.py : 224 x 117 en x 48, y 20) et texte qui defile dessous, 2 px de haute
//	resolution par VBL. L'Amiga affiche le texte en haute resolution (lignes 175-190, 1 plan) : ici en **moyenne
//	resolution** (640 px, 4 couleurs), par la liste d'affichage : a la ligne 175, $ff8260 = 1 et la couleur 1 = celle du
//	texte ; a la ligne 192, retour en basse resolution (la VBL suivante remet la palette de l'image). (Sous Hatari,
//	une resolution ecrite dans la bordure droite de la ligne y - 1 vaut deja pour cette ligne : retour a la ligne 191,
//	la derniere ligne du texte s'affichait en basse resolution ; lignes 174 et 191 vides : sans effet dans les deux cas.) Meme memoire : 160
//	octets par ligne dans les deux resolutions ; en moyenne resolution, 2 plans entrelaces (un mot par plan et par
//	groupe de 16 px) : le texte dans le plan 0. A la VBL t, les bits 2t + 2 a 2t + 577 de la bande du texte, recopies
//	par le 68000 aux pixels 32-607 (36 mots, ~80 lignes de temps, finies avant la ligne 175). Ecran dans les copies du
//	fond (fond0b_bloc, comme le crane), puis recopiees. L'original charge la plaine pendant cet ecran ; ici elle est
//	deja en memoire (ecran de titre). Fin : bouton ou Espace (relache depuis l'arrivee), ou 360 VBL apres la fin du
//	texte ; Echap : retour a l'ecran de titre (comme en jeu).

static const s16 CHARG_X = 48, CHARG_Y = 20, CHARG_H = 117, CHARG_G = 14;	// image : x, y, lignes, groupes de 16 px
static const s16 CHARG_TXT_Y = 175, CHARG_TXT_H = 16;	// texte : premiere ligne, lignes
static const s16 CHARG_TXT_G0 = 2, CHARG_TXT_G = 36;	// groupes de 16 px (moyenne resolution) : x 32 a 607
static u16 liste_charg[LISTE_ENTETE + 100];
static u16 liste_noire[LISTE_ENTETE];

static void montrer_liste(u16 *l)
{
	while (liste_attente) { }
	liste_attente = (u8 *)l;
	while (*(u8 *volatile *)&liste_active != (u8 *)l) { }
}

static inline void liste_ecran(u16 *l, const u8 *ecran, const u16 *palette)
{
	l[4] = (u16)((u32)ecran >> 16);				// adresse video de la ligne 0
	l[5] = (u16)(u32)ecran;
	l[6] = 0;									// HSCROLL, LINEWID
	*(const u16 **)&l[8] = palette;
}

// true : la partie ; false : Echap (retour a l'ecran de titre)
static bool ecran_chargement(const char *nom)
{
	static const u16 noir[16] = { 0 };
	u8 *ecran = fond0b_bloc;
	liste_noire[0] = 0;							// ecran noir (sans entree) pendant la lecture
	liste_ecran(liste_noire, ecran, noir);
	montrer_liste(liste_noire);
	attendre_vbl(1);
	u16 *f = (u16 *)(ecran + 32000);			// fichier : palette (16), couleur du texte, octets par ligne de la bande,
	const s32 TETE = 19 * 2, IMAGE = (s32)CHARG_H * CHARG_G * 8;	//  derniere VBL ; image ; bande du texte
	long n = lire_dans(nom, (u8 *)f, (s32)NB_TAMPONS * H * FOND0_LIGNE - 32000);
	bool partie = true;
	if (n > TETE + IMAGE)
	{
		u16 coul = f[16], bande = f[17], fin = f[18];
		const u32 *img = (const u32 *)(f + 19);
		const u8 *txt = (const u8 *)img + IMAGE;
		u32 *e = (u32 *)ecran;
		for (s16 k = 0; k < 8000; k++)
			e[k] = 0;
		for (s16 y = 0; y < CHARG_H; y++)
		{
			u32 *d = (u32 *)(ecran + (u16)(160 * (CHARG_Y + y)) + CHARG_X / 2);
			for (s16 k = 0; k < 2 * CHARG_G; k++)
				*d++ = *img++;
		}
		u16 *l = liste_charg;					// changements de resolution (lignes 175 et 192)
		code_t c = { l + LISTE_ENTETE, 0 };
		etat_liste es = { 0, 0, 0, 0 };
		entree(c, l, es, CHARG_TXT_Y, (u16)(u32)(ecran + 160 * CHARG_TXT_Y));
		c.octet(1, 0x8260);						// moyenne resolution
		c.mot_(coul, 0x8242);
		fin_entree(c, es);
		entree(c, l, es, CHARG_TXT_Y + CHARG_TXT_H + 1, (u16)(u32)(ecran + 160 * (CHARG_TXT_Y + CHARG_TXT_H + 1)));
		c.octet(0, 0x8260);						// basse resolution
		fin_entree(c, es);
		liste_ecran(l, ecran, f);				// palette de l'image d'un coup (comme l'original)
		montrer_liste(l);
		bool relache = false, echap = false;	// (bouton de l'ecran de titre encore tenu)
		for (u16 v = 0; v <= fin; v++)
		{
			attendre_vbl(1);
			u16 o = (u16)(2 * v + 2);			// texte de la VBL v : bits o a o + 575 de la bande
			const u16 *s0 = (const u16 *)txt + (o >> 4);
			u16 dec = (u16)(16 - (o & 15));
			u16 *dl = (u16 *)(ecran + 160 * CHARG_TXT_Y) + 2 * CHARG_TXT_G0;
			for (s16 y = 0; y < CHARG_TXT_H; y++, s0 += bande / 2, dl += 80)
			{
				const u16 *s = s0;
				u16 *d = dl;
				for (s16 k = 0; k < CHARG_TXT_G; k++, s++, d += 2)
					*d = (u16)(*(const u32 *)s >> dec);
			}
#ifdef CHARG_AUTO
			if (v == CHARG_AUTO)				// (test : fin apres CHARG_AUTO VBL)
				break;
#endif
			if (!key_states[1])
				echap = true;
			else if (echap)
			{
				partie = false;
				break;
			}
			bool feu = (joy1 & 0x80) || key_states[0x39];
			if (!feu)
				relache = true;
			else if (relache)
				break;
		}
	}
	montrer_liste(liste_noire);
	attendre_vbl(1);
	*(volatile u8 *)0xffff8260 = 0;				// (basse resolution, si la liste a ete quittee entre les lignes 175 et 191)
	recopier_fond0b();
	return partie;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Ecran de titre (beast-falcon src/attract.i, attract mode de l'original loc_2a4b8) : la plaine qui defile comme une
//	marche a droite, sans heros ni premier plan (ni arbres, ni puits : lignes en mode B, defilement materiel), le mur,
//	le grand arbre de l'attract mode ($33ae8 : de droite a gauche, pause hors de l'ecran), sur la musique de la plaine
//	(morceau 1). En haut, un bandeau fixe (lignes 0 a TITRE_BANDE - 1) : le ciel fige, la lune, le gros dirigeable
//	(fixe, a gauche : TITRE_GROS_X), le logo BEAST. Palette du bandeau : places 0-7 du ciel (la place 8, 778,
//	fusionnee avec 777), 8-10 les bleus du gros dirigeable, 11-15 les couleurs 3-7 du logo (ses couleurs 1 et 2, 60
//	pixels sur ~8900, prennent le gris aaa du ciel et la plus proche des autres). Sous le bandeau, les places 9-11 : les
//	couleurs du grand arbre. Le menu (difficulte : Normal, Easy, Story = energie + 0, 10, 30 ; gauche / droite ou
//	touches 1-3) et la version sont des objets dessines a chaque image sur les montagnes. Bouton (ou Espace) : fondu
//	de la musique, puis la partie. Echap (relachee depuis l'arrivee) : retour au bureau. (Pas de mode graphique.)

#include "titre.h"

static u8 *titre_logo;							// TITREL.BIN (make_ecrans.py)
static u8 *titre_bande;							// bandeau fixe : TITRE_BANDE lignes de 160 octets
static u16 *pal_origine, *pal_jeu;				// palette des lignes 0-174 : d'origine, en jeu
static u8 *bandeau_jeu[NB_TAMPONS];
static s16 difficulte;
static s16 titre_bouton;						// 0, ou ticks restants du fondu de la musique
static bool titre_echap;						// Echap relachee depuis l'arrivee sur l'ecran de titre
static u8 titre_joy;							// commandes au tick precedent
static bool titre_mur_foret;					// (le mur est toujours visible sur l'ecran de titre)
static const s32 TITRE_CAM0 = 2 * PL_BASE_DEPART, TITRE_CAM_FIN = 2 * (ZONE4_DEBUT - 400);	// (avant la zone 4)
static s32 titre_retour;						// recul de la camera en fin de parcours : multiple de la periode du decor

// periode (en base) du decor sous le bandeau : le decalage d'une bande, (base num + P) / den mod 320, revient
// apres 320 den / pgcd(num, 320 den) ; le mur ((base 7 + 45) mod 320) apres 320 ; ppcm de tout
static s32 pgcd(s32 a, s32 b) { while (b) { s32 t = a % b; a = b; b = t; } return a; }
static void titre_periode()
{
	s32 per = 320 / pgcd(PL_MUR_NUM, 320);
	for (s16 y = TITRE_BANDE; y < H; y++)
	{
		const u16 *p = &phases[3 * y];
		s32 t = 320L * p[2] / pgcd(p[0], 320L * p[2]);
		per = per / pgcd(per, t) * t;
	}
	s32 n = (TITRE_CAM_FIN - TITRE_CAM0) / (2 * per);
	titre_retour = 2 * per * (n > 0 ? n : 1);
}
static const char *const diff_noms[3] = { "NORMAL", "EASY", "STORY" };
static const s16 diff_bonus[3] = { 0, 10, 30 };
// grand arbre (attract.i : AT_ARBRE_*, HSTART / 2 = $37b69, pause $37b6a) : x ecran = 2 h - 128 ; depart et pause a
// h = $e0 (l'original : $d8 et $dc, x = 304 et 312, caches par la fenetre de 288 px de l'Amiga ; le STE montre 320 px)
static const s16 ARBRE_H0 = 0xe0, ARBRE_P0 = 400, ARBRE_HP = 0xe0, ARBRE_P = 125;
static s16 arbre_h, arbre_p;
static u8 arbre_e[OB_ENTREE], menu_e[2][OB_ENTREE];			// entrees d'objet (format de make_objets.py) ; menu : texte, version
static const u8 *arbre_base;
static s16 arbre_y;
static const u16 *arbre_coul;					// 3 couleurs (places 9-11 sous le bandeau)
static const s16 MENU_PLACE = 12;				// texte du menu sous le bandeau : place libre (pas de premier plan), gris
static const u16 MENU_GRIS = 0xccc;				//  999 comme beast-falcon (mot STE : bit de poids faible en bit 3)
// lune (beast-falcon dessiner_ciel) : fixe, dans le bandeau, derriere les nuages (sur le bleu du ciel seulement) et le
// logo ; couleurs : les places 1-8 les plus proches sur chaque ligne ; dessinee une fois. (Dirigeables : pas pour
// l'instant : les redessiner dans le bandeau a chaque pas coutait trop, docs/ecrans-ste.md.)
struct ciel_obj_t { s16 w, h, x, y, ng; u16 *lignes; };	// lignes : h x ng x 5 mots (masque, 4 plans)
#ifndef TITRE_GROS_X
#define TITRE_GROS_X 0							// gros dirigeable fixe, a gauche (x ; -1 : pas de dirigeable)
#endif
static ciel_obj_t lune, gros;
// place 8 (778, quasi 777) libre pour le gros dirigeable : seulement sur ses lignes, d'un bloc (ligne par ligne, selon
// la couleur dominante, elle changeait sur des lignes consecutives : entrees de liste trop proches, image decalee)
static inline bool place8_libre(s16 y) { return y >= gros.y && y < gros.y + gros.h; }
static u8 bleu[TITRE_BANDE];					// place du bleu du ciel de chaque ligne du bandeau
static const s16 MENU_W = 20, MENU_H = 9;		// (largeur maximale en groupes)
static u8 *menu_obj[2];							// masque et plans du texte du menu, de la version
static s16 menu_y, menu_x[2];

static inline u16 tl_mot(s16 k) { return *(const u16 *)(titre_logo + 2 * k); }

static void entree_objet(u8 *e8, s16 w, s16 h, u32 o_masque, u32 o_plans)
{
	u16 *e = (u16 *)e8;
	e[0] = (u16)w;
	e[1] = (u16)h;
	*(u32 *)&e[2] = o_masque;
	for (s16 z = 0; z < 4; z++)					// (memes couleurs dans toutes les zones)
		*(u32 *)&e[4 + 2 * z] = o_plans;
	e[12] = e[13] = 0;							// (pas de recadrage : dx, dy)
}

static bool charger_titre()
{
	long t;
	titre_logo = lire_fichier("TITREL.BIN", &t);
	titre_bande = (u8 *)alloc((long)TITRE_BANDE * BANDEAU_LIGNE + 2);
	menu_obj[0] = (u8 *)alloc((long)MENU_H * (MENU_W + 2) * 10);
	menu_obj[1] = (u8 *)alloc((long)MENU_H * (MENU_W + 2) * 10);
	pal_origine = (u16 *)alloc(2L * 16 * AP_H);
	pal_jeu = (u16 *)alloc(2L * 16 * AP_H);
	if (!titre_logo || !titre_bande || !menu_obj[0] || !menu_obj[1] || !pal_origine || !pal_jeu)
		return false;
	for (s16 k = 0; k < 16 * AP_H; k++)			// (avant le bandeau du jeu)
		pal_origine[k] = pal[k];
	// apres le logo (en-tete, palettes, ng x h x 5 mots) : le grand arbre
	s16 ng = (s16)tl_mot(0), h = (s16)tl_mot(1);
	u32 o = 10 + 16L * TITRE_BANDE + 10L * ng * h;
	const u16 *a = (const u16 *)(titre_logo + o);
	s16 w = (s16)a[0], ha = (s16)a[1];
	arbre_y = (s16)a[2];
	arbre_coul = a + 3;
	o += 12;
	entree_objet(arbre_e, w, ha, o, o + 2L * ha * (w + 2));
	arbre_base = titre_logo;
	menu_y = (s16)tl_mot(4);
	titre_periode();
	// apres l'arbre (en-tete 6 mots, masque et plans) : lune et dirigeables
	o += (long)ha * (w + 2) * 10;
	const u16 *c = (const u16 *)(titre_logo + o) + 1;
	{											// (lignes du dirigeable d'abord : place8_libre, couleurs de la lune)
		const u16 *g = c + 4 + (long)c[0] * c[1];
		gros.y = (s16)g[3];
		gros.h = (s16)g[1];
	}
	for (s16 k = 0; k < 2; k++)
	{
		ciel_obj_t &co = k ? gros : lune;
		co.w = (s16)c[0];
		co.h = (s16)c[1];
		co.x = (s16)c[2];
		co.y = (s16)c[3];
		co.ng = (s16)((co.w + 15) / 16 + 1);
		c += 4;
		co.lignes = (u16 *)alloc(10L * co.h * co.ng);
		if (!co.lignes)
			return false;
		u16 *d = co.lignes;
		for (s16 r = 0; r < co.h; r++)
		{
			u16 pl[11];								// couleur la plus proche parmi les places 1-10 de la ligne du bandeau
			for (s16 kk = 1; kk <= 7; kk++)			//  (1-7 : le ciel ; 8-10 : les bleus du dirigeable)
				pl[kk] = pal_origine[16 * (co.y + r) + kk];
			for (s16 kk = 8; kk <= 10; kk++)
				pl[kk] = *(const u16 *)(titre_logo + 10 + 16L * (co.y + r) + 2 * (kk - 8));
			if (!place8_libre((s16)(co.y + r)))
				pl[8] = pal_origine[16 * (co.y + r) + 8];
			for (s16 g = 0; g < co.ng; g++, d += 5)
			{
				d[0] = d[1] = d[2] = d[3] = d[4] = 0;
				for (s16 i = 0; i < 16; i++)
				{
					s16 xx = (s16)(16 * g + i);
					if (xx >= co.w || !(c[xx] & 0x8000))
						continue;
					u16 v = c[xx];
					s16 r0 = (s16)((v >> 8) & 15), g0 = (s16)((v >> 4) & 15), b0 = (s16)(v & 15), best = 1;
					long db = 1L << 30;
					for (s16 kk = 1; kk <= 10; kk++)
					{
						if (niv((u16)((pl[kk] >> 8) & 15)) == 6 && niv((u16)((pl[kk] >> 4) & 15)) == 7
							&& niv((u16)(pl[kk] & 15)) == 8)	// (pas le bleu du ciel : l'objet y disparaitrait)
							continue;
						s16 dr = (s16)(niv((u16)((pl[kk] >> 8) & 15)) - r0), dg = (s16)(niv((u16)((pl[kk] >> 4) & 15)) - g0),
							dbb = (s16)(niv((u16)(pl[kk] & 15)) - b0);
						long dd = 3L * dr * dr + 4L * dg * dg + 2L * dbb * dbb;
						if (dd < db)
						{
							db = dd;
							best = kk;
						}
					}
					u16 bit = (u16)(0x8000 >> i);
					d[0] |= bit;
					for (s16 pp = 0; pp < 4; pp++)
						if ((best >> pp) & 1)
							d[1 + pp] |= bit;
				}
			}
			c += co.w;
		}
	}
	return true;
}

// groupe de l'objet (ligne r) pour le groupe g de l'ecran, l'objet a x : masque et plans decales (5 mots)
static inline void ciel_groupe(const ciel_obj_t &co, s16 r, s16 x, s16 g, u16 *out)
{
	s16 rel = (s16)(g - (x >> 4)), sh = (s16)(x & 15);
	const u16 *l = co.lignes + 5L * co.ng * r;
	for (s16 k = 0; k < 5; k++)
	{
		u16 cur = rel >= 0 && rel < co.ng ? l[5 * rel + k] : 0;
		u16 prev = rel >= 1 && rel - 1 < co.ng ? l[5 * (rel - 1) + k] : 0;
		out[k] = sh ? (u16)((cur >> sh) | (prev << (16 - sh))) : cur;
	}
}

// objet derriere les nuages (sur le bleu du ciel seulement) dans les plans p (groupe g, ligne y)
static inline void ciel_poser(const ciel_obj_t &co, s16 x, s16 y, s16 g, u16 *p)
{
	s16 r = (s16)(y - co.y);
	if (r < 0 || r >= co.h || g < (x >> 4) || g > (x >> 4) + co.ng)
		return;
	u16 o[5];
	ciel_groupe(co, r, x, g, o);
	if (!o[0])
		return;
	u16 ciel = 0xffff;
	for (s16 pp = 0; pp < 4; pp++)
		ciel &= (bleu[y] >> pp) & 1 ? p[pp] : (u16)~p[pp];
	u16 m = o[0] & ciel;
	for (s16 pp = 0; pp < 4; pp++)
		p[pp] = (u16)((p[pp] & ~m) | (o[1 + pp] & m));
}

// menu (texte bord de noir, police 5 x 7) -> deux objets a la largeur des textes (lignes de w + 2 groupes, le premier
// vide), places comme sur beast-falcon : le selecteur au centre (ligne menu_y, sur les montagnes), la version a droite
// 10 lignes plus bas (beast-falcon : en bas a droite, sur l'herbe, ou les objets ne vont pas ici)
static void titre_menu()
{
	char tx[40], *q = ec_copie(tx, "DIFFICULTY  < ");
	q = ec_copie(q, diff_noms[difficulte]);
	ec_copie(q, " >");
	const char *textes[2] = { tx, VERSION_STE };
	s16 xs[2] = { (s16)((320 - 6 * ec_longueur(tx)) / 2), (s16)(316 - 6 * ec_longueur(VERSION_STE)) };
	const u8 coul[2] = { MENU_PLACE, MENU_PLACE };
	for (s16 i = 0; i < 2; i++)
	{
		static u8 pix[MENU_H][16 * MENU_W];
		s16 lpx = (s16)(6 * ec_longueur(textes[i]) + 1), w = (s16)((lpx + 15) / 16);
		for (s16 y = 0; y < MENU_H; y++)
			for (s16 x = 0; x < 16 * w; x++)
				pix[y][x] = 0xff;				// transparent
		for (s16 passe = 0; passe < 2; passe++)	// bordure noire, puis les lettres
		{
			s16 x = 1;
			for (const char *c = textes[i]; *c; c++, x += 6)
			{
				u8 ch = (u8)*c;
				if (ch < 32 || ch > 95)
					ch = ' ';
				const u8 *g = police5x7[ch - 32];
				for (s16 r = 0; r < 7; r++)
					for (s16 k = 0; k < 5; k++)
						if (g[r] & (0x10 >> k))
						{
							if (passe)
								pix[1 + r][x + k] = coul[i];
							else
								for (s16 dy = 0; dy <= 2; dy++)
									for (s16 dx = -1; dx <= 1; dx++)
										pix[r + dy][x + k + dx] = 0;
						}
			}
		}
		u16 *m = (u16 *)menu_obj[i], *pl = m + MENU_H * (w + 2);
		for (s16 y = 0; y < MENU_H; y++)
			for (s16 g = 0; g < w + 2; g++)
			{
				u16 mm = 0, p4[4] = { 0, 0, 0, 0 };
				if (g > 0 && g <= w)
					for (s16 k = 0; k < 16; k++)
					{
						u8 c = pix[y][16 * (g - 1) + k];
						if (c == 0xff)
							continue;
						u16 bit = (u16)(0x8000 >> k);
						mm |= bit;
						for (s16 pp = 0; pp < 4; pp++)
							if ((c >> pp) & 1)
								p4[pp] |= bit;
					}
				*m++ = mm;
				for (s16 pp = 0; pp < 4; pp++)
					*pl++ = p4[pp];
			}
		entree_objet(menu_e[i], w, MENU_H, 0, 2L * MENU_H * (w + 2));
		menu_x[i] = (s16)(xs[i] - 1);
	}
}

// le ciel (fond0, decalage 0), la lune et le logo dans le bandeau fixe ; bleu du ciel de chaque ligne : sa couleur la
// plus frequente
static void titre_bandeau()
{
	for (s16 y = 0; y < TITRE_BANDE; y++)
	{
		const u32 *s = (const u32 *)(fond0 + (long)FOND0_LIGNE * y);
		u32 *d = (u32 *)(titre_bande + (long)BANDEAU_LIGNE * y);
		for (s16 k = 0; k < BANDEAU_LIGNE / 4; k++)
			d[k] = s[k];
		u16 nb[16] = { 0 };
		const u16 *w = (const u16 *)d;
		for (s16 g = 0; g < 20; g++, w += 4)
			for (s16 i = 0; i < 16; i += 2)		// (un pixel sur deux suffit)
			{
				u16 bit = (u16)(0x8000 >> i);
				s16 c = (s16)(((w[0] & bit) ? 1 : 0) | ((w[1] & bit) ? 2 : 0) | ((w[2] & bit) ? 4 : 0) | ((w[3] & bit) ? 8 : 0));
				nb[c]++;
			}
		s16 m = 0;
		for (s16 c = 1; c < 16; c++)
			if (nb[c] > nb[m])
				m = c;
		bleu[y] = (u8)m;
		if (place8_libre(y))					// place 8 (778) -> 6 (777) sur les lignes du gros dirigeable
		{
			u16 *dw = (u16 *)d;
			for (s16 g = 0; g < 20; g++, dw += 4)
			{
				u16 m8 = (u16)(dw[3] & ~dw[2] & ~dw[1] & ~dw[0]);
				dw[3] &= (u16)~m8;
				dw[2] |= m8;
				dw[1] |= m8;
			}
		}
	}
	for (s16 y = lune.y; y < lune.y + lune.h; y++)
	{
		u16 *d = (u16 *)(titre_bande + (long)BANDEAU_LIGNE * y);
		for (s16 g = (s16)(lune.x >> 4); g <= (lune.x >> 4) + lune.ng && g < 20; g++)
			ciel_poser(lune, lune.x, y, g, d + 4 * g);
	}
#if TITRE_GROS_X >= 0
	for (s16 y = gros.y; y < gros.y + gros.h; y++)	// gros dirigeable fixe
	{
		u16 *d = (u16 *)(titre_bande + (long)BANDEAU_LIGNE * y);
		for (s16 g = (s16)(TITRE_GROS_X >> 4); g <= (TITRE_GROS_X >> 4) + gros.ng && g < 20; g++)
			ciel_poser(gros, TITRE_GROS_X, y, g, d + 4 * g);
	}
#endif
	s16 ng = (s16)tl_mot(0), h = (s16)tl_mot(1), x = (s16)tl_mot(2), y0 = (s16)tl_mot(3);
	const u16 *s = (const u16 *)(titre_logo + 10 + 16L * TITRE_BANDE);
	for (s16 y = 0; y < h; y++)
	{
		u16 *d = (u16 *)(titre_bande + (long)BANDEAU_LIGNE * (y0 + y) + (x >> 1));
		for (s16 g = 0; g < ng; g++, s += 5, d += 4)
		{
			u16 mm = (u16)~s[0];
			for (s16 p = 0; p < 4; p++)
				d[p] = (u16)((d[p] & mm) | s[1 + p]);
		}
	}
}

// objets de l'ecran de titre (dessiner_objets) : le grand arbre (derriere le bandeau : coupe a sa fin), le menu
static void titre_dessiner()
{
	s16 x = (s16)(2 * arbre_h - 128);
#ifdef TITRE_SANS_ARBRE
	x = 320;
#endif
	if (x > -128 && x < 320)
		objet_e(arbre_e, arbre_base, x, arbre_y);
	for (s16 i = 0; i < 2; i++)
		objet_e(menu_e[i], menu_obj[i], menu_x[i], (s16)(menu_y - 1 + 10 * i));
}

// palette des lignes 0-174 : celle d'origine ; dans le bandeau, places 8-15 de TITREL.BIN (bleus du dirigeable,
// couleurs du logo : fixes, pas d'entree de liste en plus) ; dessous, places 9-11 : le grand arbre, place 12 : le texte
// du menu
static void titre_palette()
{
	u16 *pw = (u16 *)pal;
	for (s16 k = 0; k < 16 * AP_H; k++)
		pw[k] = pal_origine[k];
	const u16 *lp = (const u16 *)(titre_logo + 10);	// places 8-15 de chaque ligne du bandeau : les bleus du
	for (s16 y = 0; y < TITRE_BANDE; y++)				//  dirigeable, les couleurs du logo (place 8 : seulement
		for (s16 k = place8_libre(y) ? 0 : 1; k < 8; k++)	//  si elle est libre)
			pw[16 * y + 8 + k] = lp[8 * y + k];
	for (s16 y = TITRE_BANDE; y < AP_H; y++)
	{
		for (s16 k = 0; k < 7; k++)
			pw[16 * y + 9 + k] = arbre_coul[k < 3 ? k : 0];
		pw[16 * y + MENU_PLACE] = MENU_GRIS;	// (meme couleur sur toutes les lignes : pas d'entree de liste en plus)
	}
	for (s16 k = 0; k < 16; k++)
		pal0_titre[k] = pw[k];
	preparer_palette();
}

static void jeu_palette()
{
	u16 *pw = (u16 *)pal;
	for (s16 k = 0; k < 16 * AP_H; k++)
		pw[k] = pal_jeu[k];
	preparer_palette();
}

static void mur_toujours(bool v)				// mur visible meme en foret (ecran de titre : pas d'arbres)
{
	if (mur_foret == v)
		return;
	mur_foret = v;
	mur_bascule = true;
	plan_mur_w0 = -1000;
}

static void titre_entrer()
{
	finale_quitter();							// (zone 10 : la plaine de la zone 0 relue)
	ticks_jeu = 0;
	en_titre = true;
	bandeau_h = TITRE_BANDE;
	titre_ciel = AP_H;
	for (s16 b = 0; b < NB_TAMPONS; b++)
		bandeau[b] = titre_bande;
	titre_bandeau();
	titre_menu();
	titre_palette();
	titre_mur_foret = mur_foret;
	mur_toujours(true);
	plans_deja = false;
	structure_ver++;
	depart_plaine(TITRE_CAM0, false);			// (etat du jeu remis : rien ne bouge que le decor)
	arbre_h = ARBRE_H0;
	arbre_p = ARBRE_P0;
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
	titre_ciel = 0;
	for (s16 b = 0; b < NB_TAMPONS; b++)
		bandeau[b] = bandeau_jeu[b];
	jeu_palette();
	mur_toujours(titre_mur_foret);
	plans_deja = false;
	structure_ver++;
	energie_bonus = diff_bonus[difficulte];
	souterrain_nouvelle_partie(energie_bonus);	// (etat des souterrains : objets pris, levier... de zero)
	depart_plaine(CAMERA, CAMERA == 2 * PL_BASE_DEPART);
	ticks_jeu = 0;
}

// un tick de l'ecran de titre : 0 rien, 1 la partie commence, 2 retour au bureau
static s16 titre_tick(u8 j)
{
	ticks_jeu++;
	cam += 2;									// le fond : un pas de marche a droite (sub_2f840)
	if (cam >= TITRE_CAM_FIN)					// (avant la zone 4 : retour d'un multiple de la periode du decor
		cam -= titre_retour;					//  visible : pas de saut)
	if (arbre_p)								// grand arbre ($33ae8)
		arbre_p--;
	else
	{
		if (arbre_h == ARBRE_HP)
			arbre_p = ARBRE_P;
		arbre_h = (s16)((arbre_h - 1) & 0xff);
	}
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

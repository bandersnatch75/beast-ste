//======================================================================================================================
//	Prototype de la plaine (STE, AGT) : voir docs/plaine-ste.md
//
//	Lignes 0-174 : "ruban" (lignes de 21 groupes de 16 px qui se suivent en memoire) qui defile en materiel avec le
//	premier plan (arbres) : un groupe d'arbre a toujours la meme adresse, quelle que soit la camera. A chaque image,
//	le fond est recompose dans les groupes vides (copie) et melanges (masque) par des tuiles compilees (src/compo.s,
//	code genere par tools-py/make_plaine.py) ; les groupes pleins et figes deja dans ce ruban ne coutent rien.
//	Mode B : une ligne sans arbre dans la fenetre (et l'herbe, lignes 175-199) montre directement le fond (fond0 :
//	version 0, 320 octets par ligne) avec le decalage de sa bande : rien a composer.
//	Liste d'affichage (src/liste.s) : le Timer B change adresse video, HSCROLL, LINEWID et couleurs aux lignes qui le
//	demandent (changements de mode, de bande en mode B, de palette).
//
//	Variantes : -DCAMERA=n (camera de depart, px du premier plan), -DAUTOTEST=1 (marche a droite en continu ; 2 : a
//	gauche), -DBENCH=n (mesure : n images sans attente, temps par image sur la console), -DFIGE=n (un tick par image,
//	l'image n reste affichee : captures comparables au pixel pres), -DFICHIER=\"PLAINE.BIN\" (donnees ; defaut PLAINM8.BIN :
//	trous remplis, voir docs/plaine-ste.md),
//	-DMODE_B=0 (toutes les lignes composees), -DBENCH_PARTIE=n (mesure : 1 lignes 0-174 en double, 5 colonnes du bord
//	en double, 9 sans composition), -DBENCH_TOUR=1 (histogramme de la duree des images, camera jusqu'a 24000),
//	-DLISTE_TEST=n (essai du Timer B : la couleur n change a des lignes connues), -DLISTE_DUMP=1 (releve des entrees de
//	la liste : ligne, cible du compteur video, attente restante).
//======================================================================================================================

#include <mint/sysbind.h>
#include <stdio.h>
#include <string.h>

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
#ifndef FICHIER
#define FICHIER "PLAINM8.BIN"		// choix du proprietaire (docs/plaine-ste.md) ; PLAINE.BIN : rendu exact
#endif
#ifndef MODE_B
#define MODE_B 1
#endif
#ifndef LISTE_TEST
#define LISTE_TEST 0
#endif
#ifndef SON
#define SON 1						// son (docs/son-ste.md) : 0 = muet
#endif
#ifndef MUR_FORET
#define MUR_FORET 1					// mur en foret : 1 visible (comme l'original), 0 cache (touche M : bascule)
#endif
#ifndef SON_FREQ
#define SON_FREQ 0					// 0 = 6258 Hz (choix du proprietaire), 1 = 12517 Hz
#endif
#ifndef ETALON_PLAINE
#define ETALON_PLAINE 0
#endif
#ifndef PROFIL
#define PROFIL 0
#endif
#ifndef BENCH_TOUR
#define BENCH_TOUR 0
#endif
#ifndef LISTE_DUMP
#define LISTE_DUMP 0
#endif
#ifndef BENCH_PARTIE
#define BENCH_PARTIE 0
#endif

static const int H = 200;
static const int AP_H = 175;					// lignes du premier plan (7 rangees de 25)
static const int NG = 21;						// groupes par ligne du ruban (320 px + 1 pour le defilement fin)
static const int RUBAN_LIGNE = NG * 8;			// 168 octets
static const int NG_SRC = 40;					// groupes par ligne de fond (2 motifs de 320 px)
static const int FOND0_LIGNE = NG_SRC * 8;		// 320 octets (fond0)
static const int RANGEES = 7;
static const int RUBAN_TAILLE = RUBAN_LIGNE * H + 8 * (PL_CARTE_COLS * 2 + NG) + 256;

// donnees (PLAINE.BIN)
static u8 *dat;
static const u8 *fond;
static const u16 *phases;
static const u8 *carte;
static const u8 *ttypes;
static const u32 *tdata;
static const u16 *pal;
static u32 *ctab;								// tuiles compilees : [variante 3][tuile][ligne 25] adresses
static u8 *fond0;								// fond, version 0, 320 octets par ligne (mode B) : l'original
static u8 *fond0b[3];							// sa copie pour chaque tampon (le heros y est dessine, puis efface)
static const u8 *heros_dat;						// images du heros (make_plaine.py, HEROS)

// deux rubans (double tampon) et la fenetre (premier groupe) de leur derniere image
static const int NB_TAMPONS = 3;				// triple tampon : affiche, en attente, en cours de dessin
static u8 *ruban[NB_TAMPONS];
static s16 fenetre_prec[NB_TAMPONS] = { -1000, -1000, -1000 };

static shifter_ste shift;

// ruban du mur (lignes 179-199) : defile en materiel avec le mur ; groupe du monde w a mur_ruban + 168 y + 8 w
static const int MUR_W_MAX = (PL_MUR_NUM * 12400L + PL_MUR_P + 320) / 16 + 32;
static const int MUR_TAILLE = RUBAN_LIGNE * PL_MUR_H + 8 * MUR_W_MAX + 256;
static u8 *mur_ruban[NB_TAMPONS];
static s16 mur_w0, mur_hs;						// fenetre et decalage fin du mur de l'image en cours

// assembleur (src/compo.s, src/liste.s)
struct bande_t { s16 n; s16 libre; const u8 *src; };
struct compo_t { u8 *dst; const u32 *lignes; const u32 *tuiles; s16 nb; s16 libre; bande_t b[12]; };
extern "C"
{
	void composer_code(const compo_t *cfg);
	void code_copie();
	void code_fin_ligne();
	void composer_lignes(const compo_t *cfg);
	void code_copie2();
	void code_fin_ligne2();
	struct ligne_t;
	void retoucher_lignes(long w0, const u8 *mode, ligne_t *lg, u32 *plans, const u16 *code_saut, const u32 *plan_vide,
		long n);
	void composer_bord(u8 *dst, const u16 *carte, const u32 *tuiles, long groupe, const compo_t *cfg, long k8,
		long rangees, long rang0);
	void dessiner_heros(const u32 *lignes, long n);
	void effacer_heros(u8 * const *dst, long n, long delta);
	void sauver_heros(u8 * const *dst, long n, u8 *sauve);
	void restaurer_heros(u8 * const *dst, long n, const u8 *sauve);
	void liste_vbl();
	void liste_arret();
	extern void *vbl_suite;
	void son_init(u8 *image, const u8 *corrections, long nb, u8 *tampons, long frequence);
	void son_vbl();
	void son_musique(long n);
	void son_bruitage(long code);
	void son_fin();
	void boucle_etalon(long n);
	extern u8 *liste_active;
	extern u8 * volatile liste_attente;
	extern u16 liste_rythme;
	extern u32 liste_hist[8];
	extern const u16 *liste_pal0;
	extern u8 * volatile liste_armee;
}
static const int REC = 32;						// enregistrement d'une ligne de tuile (composer_bord)
static u8 *recs;								// [tuile][ligne 25] enregistrements
static u32 tuile_recs[PL_NTUILES];				// tuile -> ses enregistrements
static const u16 *carte_r;						// carte de rendu (PLAINE.BIN) : tuile de rendu (tuile, rangee), 0 = vide
static u32 lignes_arbre[PL_NTUILES][2];			// [tuile][groupe] : bit ly = cette ligne a un pixel d'arbre
static s16 bandes_y0[16], nb_bandes;			// bandes du fond (lignes de meme decalage), y0 et fin (H)
static const u8 *fond_bandes[16];				// fond de la premiere ligne de chaque bande (version 0, groupe 0)
static s16 bande_de[H];							// ligne -> bande

// ---------------------------------------------------------------------------------------------------------------------

// fichier entier en memoire (taille dans *taille)
static u8 *lire_fichier(const char *nom, long *taille)
{
	long f = Fopen(nom, 0);
	if (f < 0)
		return 0;
	*taille = Fseek(0, (short)f, 2);
	Fseek(0, (short)f, 0);
	u8 *d = (u8 *)Malloc(*taille);
	if (d && Fread((short)f, *taille, d) != *taille)
		d = 0;
	Fclose((short)f);
	return d;
}

// son de la plaine : lecteur original (SONPLAIN.BIN) et ses corrections (SONPLAIN.COR), voir src/son.s
static u8 *son_image, *son_corr, *son_tampons;
static long son_t_corr;

static bool charger_son()
{
	long t;
	son_image = lire_fichier("SONPLAIN.BIN", &t);
	son_corr = lire_fichier("SONPLAIN.COR", &son_t_corr);
	son_tampons = (u8 *)Malloc(2 * 2048 * 2 + 65 * 256 + 16);
	if (!son_image || !son_corr || !son_tampons)
		return false;
	son_tampons = (u8 *)(((u32)son_tampons + 1) & ~1);
	return true;
}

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
	carte_r = (const u16 *)(dat + offs[PL_CARTER]);
	heros_dat = dat + offs[PL_HEROS];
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

// enregistrements des lignes de tuiles (composer_bord), carte de rendu, lignes d'arbre, bandes, fond0
static bool preparer()
{
	recs = (u8 *)Malloc((s32)PL_NTUILES * 25 * REC);
	fond0 = (u8 *)Malloc((s32)H * FOND0_LIGNE);
	if (!recs || !fond0)
		return false;
	for (s16 t = 0; t < PL_NTUILES; t++)
	{
		tuile_recs[t] = (u32)(recs + (s32)t * 25 * REC);
		lignes_arbre[t][0] = lignes_arbre[t][1] = 0;
		for (s16 ly = 0; ly < 25; ly++)
		{
			s32 i = ((s32)t * 25 + ly) * 2;
			u8 t0 = ttypes[i], t1 = ttypes[i + 1];
			if (t0)
				lignes_arbre[t][0] |= 1UL << ly;
			if (t1)
				lignes_arbre[t][1] |= 1UL << ly;
			u8 *r = recs + ((s32)t * 25 + ly) * REC;
			*(u16 *)r = (u16)((t0 * 4 + t1) * 4);
			r[2] = t0 * 4;
			r[3] = t1 * 4;
			u32 *d = (u32 *)(r + 4);
			for (s16 k = 0; k < 6; k++)
				d[k] = tdata[i * 3 + k];
		}
	}
	nb_bandes = 0;
	for (s16 y = 0; y < H; y++)
	{
		if (y == 0 || y == AP_H || !meme_bande(y, y - 1))
			bandes_y0[nb_bandes++] = y;
		bande_de[y] = nb_bandes - 1;
	}
	bandes_y0[nb_bandes] = H;
	for (s16 k = 0; k < nb_bandes; k++)
		fond_bandes[k] = fond + (s32)bandes_y0[k] * 16 * NG_SRC * 8;
	for (s16 y = 0; y < H; y++)
	{
		const u32 *s = (const u32 *)(fond + (s32)y * 16 * NG_SRC * 8);	// version 0
		u32 *d = (u32 *)(fond0 + (s32)y * FOND0_LIGNE);
		for (s16 k = 0; k < FOND0_LIGNE / 4; k++)
			*d++ = *s++;
	}
	return true;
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

static inline u32 mulu16(u16 a, u16 b)			// 16 x 16 -> 32 bits (gcc appelle une routine 32 bits)
{
	u32 r = a;
	__asm__("mulu.w %1,%0" : "+d"(r) : "dm"(b) : "cc");
	return r;
}

// decalage o de la bande k (comme l'original : fonction de la base seule)
static inline u16 decalage16(s16 k, u16 base)
{
	const u16 *p = &phases[bandes_y0[k] * 3];
	u16 r, q = divu16(mulu16(base, p[0]) + p[1], p[2], &r);
	divu16(q, 320, &r);
	return r;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Plans des lignes 0-174 (arbres, src/compo.s : composer_lignes) : pour chaque ligne, la liste des morceaux de code de
//	toute la largeur du monde (plans du monde, faits au chargement) ; les tuiles qui sur cette ligne ne font que
//	recopier le fond (E) ou sauter des groupes pleins ou figes (S) sont fusionnees en une entree (n groupes), les autres
//	(X) ont leur morceau (paire de groupes). Le plan d'une fenetre est une tranche de cette liste : seuls trois mots
//	sont retouches (entree de gauche et de droite rognees, fin de ligne apres), et remis quand la fenetre bouge.
//	Mur : plans par rangee (tables de 25 adresses, composer_code).

static u32 tab_fin[25];							// fin de ligne (mur)
static u32 plan_vide2[1];						// ligne en mode B : rien
static u32 plans_lignes[AP_H];					// ligne -> premiere entree de son plan
// mode de chaque ligne : A = ruban des arbres (compose) ; B = fond0 direct (ligne sans arbre dans la fenetre, herbe
// 175-178) ; M = ruban du mur (lignes 179-199 : mur compose sur l'herbe)
enum { LIGNE_A = 0, LIGNE_B = 1, LIGNE_M = 2 };
static u8 mode_l[H];
static u16 structure_ver = 1;					// change avec mode_l (liste d'affichage a regenerer)

enum { G_E = 0, G_S = 1, G_X = 2 };				// genre d'une entree : recopie, saut, morceau
// (structures lues par retoucher_lignes, src/compo.s)
struct info_t { u16 n, t100; u8 g, libre[3]; };	// entree : groupes, tuile * 100 (X : octets dans ct1/ct2), genre
struct ligne_t
{
	u32 *pse;									// entree de gauche (dans les adresses de code du plan du monde)
	info_t *psi;								// son info
	u32 *pee;									// entree de droite
	info_t *pei;
	s16 sg, eg;									// leur premier groupe
	u32 v[3];									// mots d'origine sous les retouches
	const u32 *ct1, *ct2;						// morceaux des demi-tuiles (variantes 1, 2) de cette ligne
	s16 retouche, libre;
};
static_assert(sizeof(ligne_t) == 44, "ligne_t : voir LG_TAILLE dans compo.s");
static_assert(sizeof(info_t) == 8, "info_t : 8 octets");
static ligne_t lg[AP_H];
static u8 modes_a[AP_H];						// toutes les lignes en mode A (mesure)
static u32 plans_essai[AP_H];
static u16 code_saut[NG * 6];					// saut de n groupes : lea 8n(a0),a0 ; lea 8n(a1),a1 ; suite2 (12 octets)

static void preparer_tables_code()
{
	for (s16 ly = 0; ly < 25; ly++)
		tab_fin[ly] = (u32)code_fin_ligne;
	plan_vide2[0] = (u32)code_fin_ligne2;
	for (s16 n = 1; n <= NG; n++)
	{
		u16 *c = &code_saut[(n - 1) * 6];
		c[0] = 0x41E8; c[1] = 8 * n; c[2] = 0x43E9; c[3] = 8 * n; c[4] = 0x2A5A; c[5] = 0x4ED5;
	}
}

static inline u32 adr_suite(u8 g, s16 n)		// recopie ou saut de n groupes (1-21)
{
	return g == G_E ? (u32)code_copie2 + (NG - n) * 4 : (u32)&code_saut[(n - 1) * 6];
}

// genres des lignes de tuiles (paire de groupes)
static u8 genres[PL_NTUILES * 25];

static bool preparer_lignes()
{
	for (s16 t = 0; t < PL_NTUILES; t++)
		for (s16 ly = 0; ly < 25; ly++)
		{
			s32 i = ((s32)t * 25 + ly) * 2;
			u8 a = ttypes[i], b = ttypes[i + 1];
			genres[t * 25 + ly] = (!t || (!a && !b)) ? G_E : (a >= 2 && b >= 2) ? G_S : G_X;
		}
	// 1re passe : nombre d'entrees
	s32 total = 0;
	for (s16 y = 0; y < AP_H; y++)
	{
		const u16 *ct = carte_r + y / 25;
		s16 ly = y % 25, n = 0;
		u8 prec = 255;
		for (s16 c = 0; c < PL_CARTE_COLS; c++, ct += RANGEES)
		{
			u8 g = genres[*ct * 25 + ly];
			if (g == G_X || g != prec)
				n++;
			prec = g == G_X ? 255 : g;
		}
		total += n + 1;
	}
	u8 *m = (u8 *)Malloc(total * (4 + sizeof(info_t)));
	if (!m)
		return false;
	u32 *pe = (u32 *)m;
	info_t *pi = (info_t *)(pe + total);
	// 2e passe : entrees
	for (s16 y = 0; y < AP_H; y++)
	{
		ligne_t &L = lg[y];
		L.pse = L.pee = pe;
		L.psi = L.pei = pi;
		const u16 *ct = carte_r + y / 25;
		s16 ly = y % 25, k = -1;
		u8 prec = 255;
		for (s16 c = 0; c < PL_CARTE_COLS; c++, ct += RANGEES)
		{
			u16 t = *ct;
			u8 g = genres[t * 25 + ly];
			if (g == G_X || g != prec)
			{
				k++;
				pi[k].n = 0;
				pi[k].g = g;
				pi[k].t100 = t * 100;
				pe[k] = g == G_X ? ctab[t * 25 + ly] : 0;
			}
			pi[k].n += 2;
			prec = g == G_X ? 255 : g;
		}
		for (s16 i = 0; i <= k; i++)
			if (pi[i].g != G_X)
				pe[i] = adr_suite(pi[i].g, pi[i].n < NG ? pi[i].n : NG);	// (> 21 : toujours rognee)
		k++;
		pe[k] = (u32)code_fin_ligne2;			// fin du monde (jamais atteinte)
		pi[k].n = 0x4000;						// (premier groupe + n tient sur 16 bits signes)
		pi[k].g = G_E;
		pi[k].t100 = 0;
		L.sg = L.eg = 0;
		L.retouche = 0;
		L.ct1 = ctab + PL_NTUILES * 25 + ly;
		L.ct2 = ctab + 2 * PL_NTUILES * 25 + ly;
		pe += k + 1;
		pi += k + 1;
	}
	return true;
}

// changements de palette (fixes) : premiere et derniere couleur changees a chaque ligne (z < 0 : aucune)
static s8 pal_a[H], pal_z[H];
static u8 bande_debut[H];						// premiere ligne d'une bande

static void preparer_palette()
{
	for (s16 y = 1; y < H; y++)
	{
		const u16 *p = &pal[y * 16], *q = &pal[(y - 1) * 16];
		s16 a = 16, z = -1;
		for (s16 k = 0; k < 16; k++)
			if (p[k] != q[k])
			{
				if (a == 16)
					a = k;
				z = k;
			}
		pal_a[y] = (s8)a;
		pal_z[y] = (s8)z;
		bande_debut[y] = bande_de[y] != bande_de[y - 1];
	}
}

static void mode_a(s16 y)						// ligne y composee (mode A)
{
	mode_l[y] = LIGNE_A;
}

// La liste ne sait pas changer a la ligne 1 ni a deux lignes consecutives (src/liste.s : declenchement une ligne plus
// tot) : une ligne libre qui creerait un tel changement repasse en mode A (lignes 0-174 ; la suite est toujours en B).
static inline bool evenement(s16 y)				// la ligne y a une entree
{
	return mode_l[y] != mode_l[y - 1] || (mode_l[y] == LIGNE_B && bande_debut[y]) || pal_z[y] >= 0;
}

// seules les lignes ou le mode change peuvent etre en conflit (les autres entrees sont fixes)
static void espacer_entrees()
{
	for (s16 tour = 0; tour < 4; tour++)
	{
		bool change = false;
		const u8 *m = mode_l;
		for (s16 y = 1; y < AP_H; y++)
		{
			if (m[y] == m[y - 1] || (y > 1 && !evenement(y - 1) && !evenement(y + 1)))
				continue;
			// conflit : changement de mode a la ligne 1 ou a cote d'une autre entree
			mode_a(m[y] == LIGNE_B ? y : y - 1);
			change = true;
		}
		if (!change)
			break;
	}
}

// modes des lignes (une ligne sans pixel d'arbre dans la fenetre : mode B), puis retouches des plans des lignes A
// mur cache en foret (essai, MUR_FORET = 0 ou touche M) : foret = au moins MUR_SEUIL lignes 0-174 avec un arbre dans
// la fenetre ; sans mur, les lignes 179-199 montrent l'herbe directement (mode B, comme 175-178)
static bool mur_foret = MUR_FORET, mur_visible = true, mur_bascule;
static const s16 MUR_SEUIL = 120;

static void preparer_plans(s16 w0)
{
	const u16 *carte0 = carte_r + (s32)(w0 >> 1) * RANGEES;
	u8 *ml = mode_l;
	for (s16 rg = 0; rg < RANGEES; rg++)
	{
		u32 arbre = 0;							// lignes de la rangee avec un pixel d'arbre dans la fenetre
		const u16 *ct = carte0 + rg;
		for (s16 w = w0; w < w0 + NG; ct += RANGEES)
		{
			u16 t = *ct;
			s16 n = (w & 1) ? 1 : (w + 1 < w0 + NG ? 2 : 1);	// groupes de cette tuile dans la fenetre
			if (t)
			{
				if (n == 2)
					arbre |= lignes_arbre[t][0] | lignes_arbre[t][1];
				else
					arbre |= lignes_arbre[t][w & 1];
			}
			w += n;
		}
		for (s16 ly = 0; ly < 25; ly++, arbre >>= 1)
			*ml++ = (MODE_B && !(arbre & 1)) ? LIGNE_B : LIGNE_A;
	}
	s16 na = 0;
	for (s16 y = 0; y < AP_H; y++)
		na += mode_l[y] == LIGNE_A;
	mur_visible = mur_foret || na < MUR_SEUIL;
	for (s16 y = AP_H; y < H; y++)
		mode_l[y] = y < PL_MUR_Y || !mur_visible ? LIGNE_B : LIGNE_M;	// herbe, puis mur sur l'herbe
	espacer_entrees();
	static u8 mode_prec[H];						// structure de la liste d'affichage changee ?
	if (memcmp(mode_prec, mode_l, H))
	{
		memcpy(mode_prec, mode_l, H);
		structure_ver++;
	}
}

// plan du mur : une seule "rangee" (lignes 179-199), colonne c du monde -> tuile PL_MUR0 + c mod 10 (motif de 320 px)
static u8 plan_mur[256];
static u32 plans_mur_lignes[PL_MUR_H];

static void preparer_plan_mur(s16 w0)
{
	u32 *e = (u32 *)plan_mur;
	u16 c10;
	divu16((u32)(w0 >> 1), 10, &c10);			// colonne mod 10
	for (s16 w = w0; w < w0 + NG; )
	{
		s16 n = (w & 1) ? 1 : (w + 1 < w0 + NG ? 2 : 1);
		s16 var = n == 2 ? 0 : (w & 1) ? 2 : 1;
		*e++ = (u32)&ctab[((s32)var * PL_NTUILES + PL_MUR0 + c10) * 25];
		w += n;
		if (++c10 == 10)
			c10 = 0;
	}
	*e = (u32)tab_fin;
	for (s16 y = 0; y < PL_MUR_H; y++)
		plans_mur_lignes[y] = (u32)plan_mur;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Liste d'affichage d'un tampon (src/liste.s) : une entree = un morceau de code genere (ecritures immediates), declenche
//	par le Timer B a la fin de la ligne qui precede l'entree

static const int LISTE_MOTS = 4096;
static u16 listes[NB_TAMPONS][LISTE_MOTS];

// generateur de code 68000 (ecritures en adresse courte absolue $ffff8xxx / $fffffaxx)
struct code_t
{
	u16 *p;
	u16 *suivant;								// immediat a completer : adresse de l'entree suivante
	inline void mot(u16 m) { *p++ = m; }
	inline void octet(u8 v, u16 adr) { mot(0x11FC); mot(v); mot(adr); }			// move.b #v,adr.w
	inline void long_(u32 v, u16 adr) { mot(0x21FC); mot(v >> 16); mot((u16)v); mot(adr); }	// move.l #v,adr.w
	inline void mot_(u16 v, u16 adr) { mot(0x31FC); mot(v); mot(adr); }			// move.w #v,adr.w
};

struct affichage_t { u32 adr; u8 hs, lw; };

// registres video d'une ligne : ruban (mode A) ou fond0 avec le decalage de sa bande (mode B) ; decalages des lignes
// en tables (gcc appelle une routine lente pour une multiplication 32 bits)
static u16 off_ruban[H], off_fond0[H];			// 168 y, 320 y (< 65536)

static void preparer_offsets()
{
	for (s16 y = 0; y < H; y++)
	{
		off_ruban[y] = (u16)(RUBAN_LIGNE * (u16)y);
		off_fond0[y] = (u16)(FOND0_LIGNE * (u16)y);
	}
}

static inline void registres(affichage_t &a, s16 y, s16 b, s16 w0, s32 camera, const s16 *p0)
{
	if (mode_l[y] == LIGNE_M)
	{
		a.adr = (u32)mur_ruban[b] + (u16)(off_ruban[y] - off_ruban[PL_MUR_Y]) + 8 * (u32)(u16)mur_w0;
		a.hs = mur_hs;
		a.lw = a.hs ? 0 : 4;
	}
	else if (mode_l[y] == LIGNE_B)
	{
		s16 p = p0[bande_de[y]];
		a.adr = (u32)fond0b[b] + off_fond0[y] + 8 * (u32)(u16)(p >> 4);
		a.hs = p & 15;
		a.lw = a.hs ? (FOND0_LIGNE - 168) / 2 : (FOND0_LIGNE - 160) / 2;
	}
	else
	{
		a.adr = (u32)ruban[b] + off_ruban[y] + 8 * (u32)(u16)w0;
		a.hs = (camera + 3) & 15;
		a.lw = a.hs ? 0 : 4;
	}
}

// Comptage du Timer B jamais arrete : le MFP recharge le compteur depuis son registre de donnees a chaque interruption.
// L'entree k ecrit donc l'ecart entre les entrees k + 1 et k + 2 ; le VBL arme la premiere (ligne - 1) puis ecrit
// l'ecart vers la deuxieme. Le retard d'une interruption ne decale pas la suite. (Arreter, ecrire puis relancer le
// compteur ne le rechargeait pas toujours sous Hatari : entrees en avance.)
struct etat_liste
{
	s16 n, y_prec;
	u16 *tbdr1, *tbdr2;							// immediats "move.b #ecart,tbdr" des deux dernieres entrees
};

extern "C" void liste_rien();					// fin de chaine (src/liste.s)

#if LISTE_DUMP
static s16 dump_y[64], dump_n;
static u16 dump_cible[64];
static volatile u16 dump_reste[64];				// d1 apres l'attente (29 environ : une ligne d'attente ; -1 = abandon)
static volatile u16 dump_lu[64];				// derniere valeur lue du compteur
#endif

// debut d'une entree (ligne y >= 2, declenchee a la fin de la ligne y - 2) : ecarts, chainage, puis attente du debut
// de la ligne y : le compteur d'adresse video (mots $ff8207/$ff8209) atteint `cible` (fin de la ligne y - 1)
static void entree(code_t &c, u16 *liste, etat_liste &e, s16 y, u16 cible)
{
#if LISTE_DUMP
	if (dump_n < 64)
	{
		dump_y[dump_n] = y;
		dump_cible[dump_n++] = cible;
	}
#endif
	if (e.n == 0)
	{
		liste[0] = y - 1;						// declenchement une ligne plus tot
		liste[1] = 0;
		*(u32 *)&liste[2] = (u32)c.p;
	}
	else
	{
		if (e.n == 1)
			liste[1] = y - e.y_prec;			// ecart vers la deuxieme entree (ecrit par le VBL)
		else
			*e.tbdr2 = y - e.y_prec;			// ecrit par l'entree n - 2
		c.suivant[0] = (u16)((u32)c.p >> 16);	// vecteur ecrit par l'entree precedente
		c.suivant[1] = (u16)(u32)c.p;
	}
	e.y_prec = y;
	e.n++;
	c.mot(0x48E7); c.mot(0xC080);				// movem.l d0-d1/a0,-(sp)
	c.mot(0x41F8); c.mot(0x8207);				// lea $ffff8207.w,a0
	c.mot(0x7228);								// moveq #40,d1 (au plus ~3 lignes d'attente)
	c.mot(0x0108); c.mot(0x0000);				// .w: movep.w 0(a0),d0
	c.mot(0x0C40); c.mot(cible);				// cmp.w #cible,d0
	c.mot(0x57C9); c.mot(0xFFF6);				// dbeq d1,.w
#if LISTE_DUMP
	if (dump_n <= 64)
	{
		u32 a = (u32)&dump_reste[dump_n - 1];
		c.mot(0x33C1); c.mot(a >> 16); c.mot((u16)a);	// move.w d1,a.l
		a = (u32)&dump_lu[dump_n - 1];
		c.mot(0x33C0); c.mot(a >> 16); c.mot((u16)a);	// move.w d0,a.l
	}
#endif
}

// fin d'une entree : ecart (complete plus tard ; 0 = 256 lignes : plus rien avant le VBL), vecteur (complete par
// l'entree suivante ; sinon fin de chaine), fin d'interruption
static void fin_entree(code_t &c, etat_liste &e)
{
	c.mot(0x11FC); e.tbdr2 = e.tbdr1; e.tbdr1 = c.p; c.mot(0); c.mot(0xFA21);	// move.b #ecart,tbdr
	u32 rien = (u32)liste_rien;
	c.mot(0x21FC); c.suivant = c.p; c.mot(rien >> 16); c.mot((u16)rien); c.mot(0x0120);	// move.l #suivante,$120.w
	c.mot(0x08B8); c.mot(0); c.mot(0xFA0F);		// bclr #0,isra (fin d'interruption)
	c.mot(0x4CDF); c.mot(0x0103);				// movem.l (sp)+,d0-d1/a0
	c.mot(0x4E73);								// rte
}

static void couleurs(code_t &c, const u16 *p, s16 a, s16 z)
{
	for (s16 i = a; i <= z; )
	{
		if (i < z)
		{
			c.long_(((u32)p[i] << 16) | p[i + 1], (u16)(0x8240 + 2 * i));
			i += 2;
		}
		else
		{
			c.mot_(p[i], (u16)(0x8240 + 2 * i));
			i++;
		}
	}
}

#if PROFIL
static u32 prof_entrees;
#endif
#if LISTE_TEST
// essai du Timer B : la couleur de la place LISTE_TEST (un gris du ciel) change a des lignes connues
static const s16 essai_lignes[] = { 10, 20, 30, 40, 46, 52, 57, 62, 66, 70, 73, 76, 79, 81, 83, 0 };	// ecarts >= 2
static void preparer_liste(s16 b, s16 w0, s32, const s16 *)
{
	u16 *l = listes[b];
	while (liste_armee == (u8 *)l) { }
	code_t c = { l + 8, 0 };
	etat_liste e = { 0, 0, 0, 0 };
	l[0] = 0;
	for (s16 i = 0; essai_lignes[i]; i++)
	{
		// (lignes 0-96 en mode A dans cet essai : MODE_B = 0)
		entree(c, l, e, essai_lignes[i], (u16)(u32)(ruban[b] + (s32)RUBAN_LIGNE * essai_lignes[i] + 8 * w0));
		c.mot_((i & 1) ? 0x00f : 0xf00, (u16)(0x8240 + 2 * LISTE_TEST));
		fin_entree(c, e);
	}
}
#else
// Les couleurs sont fixes ; la structure de la liste (lignes des entrees, ecritures) ne depend que de mode_l : elle
// n'est regeneree que si mode_l change (structure_ver). Sinon seules les valeurs variables sont reecrites : cible de
// l'attente (fin de la ligne y - 1) et registres video.
struct retouche_t
{
	s16 y;
	u16 *cible;									// immediat du cmp.w de l'attente
	u16 *video;									// 0, ou immediat du premier move.b (les suivants : + 3 mots)
};
static const int RETOUCHES = 100;
static retouche_t retouches[NB_TAMPONS][RETOUCHES];
static s16 nb_retouches[NB_TAMPONS];
static u16 liste_ver[NB_TAMPONS];

static inline u16 cible_de(s16 y, s16 b, s16 w0, s32 camera, const s16 *p0)
{
	affichage_t prec;							// ligne y - 1 : son debut + sa longueur = debut naturel de la ligne y
	registres(prec, y - 1, b, w0, camera, p0);
	return (u16)(prec.adr + (mode_l[y - 1] == LIGNE_B ? FOND0_LIGNE : RUBAN_LIGNE));
}

static inline void ecrire_video(u16 *v, const affichage_t &r)
{
	v[0] = (u8)(r.adr >> 16);
	v[3] = (u8)(r.adr >> 8);
	v[6] = (u8)r.adr;
	v[9] = r.hs;
	v[12] = r.lw;
}

static void preparer_liste(s16 b, s16 w0, s32 camera, const s16 *p0)
{
	u16 *l = listes[b];
	while (liste_armee == (u8 *)l) { }			// encore affichee (mesures sans attente) : attendre la VBL
	retouche_t *rt = retouches[b];
	if (liste_ver[b] == structure_ver)
	{
		for (s16 n = nb_retouches[b]; n > 0; n--, rt++)
		{
			*rt->cible = cible_de(rt->y, b, w0, camera, p0);
			if (rt->video)
			{
				affichage_t r;
				registres(r, rt->y, b, w0, camera, p0);
				ecrire_video(rt->video, r);
			}
#if PROFIL
			prof_entrees++;
#endif
		}
		return;
	}
	liste_ver[b] = structure_ver;
#if LISTE_DUMP
	dump_n = b * 32;
#endif
	code_t c = { l + 8, 0 };
	etat_liste e = { 0, 0, 0, 0 };
	l[0] = 0;
	s16 n = 0;
	for (s16 y = 2; y < H; y++)					// (rien a la ligne 1 : espacer_entrees)
	{
		bool video = mode_l[y] != mode_l[y - 1] || (mode_l[y] == LIGNE_B && bande_debut[y]);
		s16 z = pal_z[y];
		if (!video && z < 0)
			continue;
		const u16 *p = &pal[y * 16];
		s16 a = pal_a[y];
		if (c.p > l + LISTE_MOTS - 80 || n == RETOUCHES)
			break;
		entree(c, l, e, y, cible_de(y, b, w0, camera, p0));
		rt->y = y;
		rt->cible = c.p - 3;					// cmp.w #cible,d0 ; dbeq d1,.w (2 mots)
		rt->video = 0;
#if LISTE_DUMP
		if (dump_n <= 64)
			rt->cible -= 6;						// (ecritures de mesure apres l'attente)
#endif
#if PROFIL
		prof_entrees++;
#endif
		if (video)
		{
			rt->video = c.p + 1;
			affichage_t r;
			registres(r, y, b, w0, camera, p0);
			c.octet((u8)(r.adr >> 16), 0x8205);
			c.octet((u8)(r.adr >> 8), 0x8207);
			c.octet((u8)r.adr, 0x8209);
			c.octet(r.hs, 0x8265);
			c.octet(r.lw, 0x820F);
		}
		if (z >= 0)
			couleurs(c, p, a, z);
		fin_entree(c, e);
		rt++;
		n++;
	}
	nb_retouches[b] = n;
}
#endif

// ---------------------------------------------------------------------------------------------------------------------
//	Heros (32 x 52, x ecran 140, y 122), devant les arbres et le fond, derriere le mur : dessine en dernier dans le ruban
//	(lignes en mode A) ou dans la copie du fond du tampon (mode B) ; efface a la prochaine image de ce tampon.

static s16 heros_image;							// 0 debout, 1-6 course ; + PL_HEROS_IMAGES : vers la gauche
static const int HEROS_OCTETS = 3 * 10;
static const int HEROS_RANG0 = PL_HEROS_Y / 25;	// premiere rangee de tuiles sous le heros			// une ligne d'une image decalee : 3 groupes (masque + 4 plans)

struct heros_trace_t							// ce que le heros a recouvert dans un tampon
{
	s16 valide;
	s16 nb;										// lignes en mode B : leurs adresses dans fond0b
	u8 *b_dst[PL_HEROS_H];
	s16 na;										// lignes en mode A : leurs adresses dans le ruban, et ce qu'il y avait
	u8 *a_dst[PL_HEROS_H];
	u8 a_sauve[PL_HEROS_H * 24];
};
static heros_trace_t heros_trace[NB_TAMPONS];

// remettre ce qu'il y avait sous l'ancien heros : lignes en mode B depuis fond0 (3 groupes par ligne), lignes en mode A
// depuis la copie faite avant son dessin (le ruban redevient celui de l'image precedente de ce tampon, sans heros)
static void heros_effacer_b(s16 b)
{
	heros_trace_t &t = heros_trace[b];
	if (t.valide)
	{
		effacer_heros(t.b_dst, t.nb, (long)(fond0 - fond0b[b]));
		restaurer_heros(t.a_dst, t.na, t.a_sauve);
	}
}

// pointeurs avances de ligne en ligne (pas de multiplication 32 bits : gcc appelle une routine lente)
static void heros_dessiner(s16 b, s16 w0, s32 camera, const s16 *p0)
{
	static u32 lignes[2 * PL_HEROS_H];
	heros_trace_t &t = heros_trace[b];
	s32 fa = camera + 3 + PL_HEROS_X;			// ruban : pixel du monde sous x = 140
	s16 w_a = (s16)(fa >> 4);
	t.nb = 0;
	t.na = 0;
	const s32 IMAGE = 16L * PL_HEROS_H * HEROS_OCTETS, DECALAGE = (s32)PL_HEROS_H * HEROS_OCTETS;
	const u8 *im = heros_dat + heros_image * IMAGE;
	u8 *dst_a = ruban[b] + (s32)RUBAN_LIGNE * PL_HEROS_Y + 8 * (s32)w_a;
	const u8 *src_a = im + (fa & 15) * DECALAGE;
	u8 *ligne_b = fond0b[b] + (s32)FOND0_LIGNE * PL_HEROS_Y;
	s16 bande = -1;
	u8 *dst_b = 0;
	const u8 *src_b = 0;
	u32 *l = lignes;
	for (s16 y = PL_HEROS_Y; y < PL_HEROS_Y + PL_HEROS_H; y++)
	{
		if (mode_l[y] == LIGNE_B)
		{
			if (bande_de[y] != bande)			// fond0 : le pixel affiche en x est p + x (p : bande)
			{
				bande = bande_de[y];
				s16 x = p0[bande] + PL_HEROS_X;
				dst_b = ligne_b + 8 * (x >> 4);
				src_b = im + (x & 15) * DECALAGE + (y - PL_HEROS_Y) * HEROS_OCTETS;
			}
			*l++ = (u32)dst_b;
			*l++ = (u32)src_b;
			t.b_dst[t.nb++] = dst_b;
		}
		else
		{
			*l++ = (u32)dst_a;
			*l++ = (u32)src_a;
			t.a_dst[t.na++] = dst_a;
		}
		dst_a += RUBAN_LIGNE;
		src_a += HEROS_OCTETS;
		ligne_b += FOND0_LIGNE;
		dst_b += FOND0_LIGNE;
		src_b += HEROS_OCTETS;
	}
	sauver_heros(t.a_dst, t.na, t.a_sauve);
	dessiner_heros(lignes, PL_HEROS_H);
	t.valide = 1;
}

// ---------------------------------------------------------------------------------------------------------------------
//	Profil (-DPROFIL=1) : Timer A du MFP en compteur libre (prediviseur 200 : un tic = 651 cycles), une interruption
//	par tour compte les tours (src/liste.s, prof_temps). Temps reel (interruptions comprises), par poste.

#if PROFIL
static const int NPROF = 11;
static u32 prof_appels;
static const char *const prof_nom[NPROF] = { "effacer heros", "bandes (C)", "arbres", "bord", "mur (sauf compo)",
	"heros", "liste", "image (total)", "plans (C)", "mur (compo)", "retouches" };
static u32 prof[NPROF], prof_images;
static u32 prof_t;
extern "C" { void prof_demarrer(); u32 prof_temps(); }

static u32 prof_essai;
static void prof_init()
{
	prof_demarrer();
	for (s16 y = 0; y < AP_H; y++)
		mode_l[y] = LIGNE_A;
	u32 t0 = prof_temps();
	for (s16 i = 0; i < 10; i++)
		retoucher_lignes(40 + i, modes_a, lg, plans_essai, code_saut, plan_vide2, AP_H);
	prof_essai = prof_temps() - t0;
	prof_t = prof_temps();
}

static inline u32 prof_lire()					// tics depuis le point precedent
{
	u32 t = prof_temps();
	u32 d = t - prof_t;
	prof_t = t;
	return d;
}
#define PROF(k) (prof[k] += prof_lire())
#else
#define PROF(k)
#endif

// ---------------------------------------------------------------------------------------------------------------------
//	Une image dans le tampon b

static void composer(s16 b, s32 camera)
{
	u16 base = (u16)(camera >> 1);
	s16 w0 = (s16)((camera + 3) >> 4);
	s16 pw0 = fenetre_prec[b];
	u8 *r = ruban[b];

#if PROFIL
	prof_lire();
#endif
	heros_effacer_b(b);
	PROF(0);

	// les plans ne dependent que de la fenetre (w0) : refaits seulement quand elle avance d'un groupe
	static s16 plans_w0 = -1000;
	if (w0 != plans_w0 || mur_bascule)
	{
		mur_bascule = false;
		preparer_plans(w0);
		PROF(8);
		retoucher_lignes(w0, mode_l, lg, plans_lignes, code_saut, plan_vide2, AP_H);
		PROF(10);
		plans_w0 = w0;
#if PROFIL
		prof_appels++;
#endif
	}
	PROF(8);

	static compo_t cfg;
	cfg.dst = r + 8 * (s32)w0;
	cfg.lignes = plans_lignes;
	cfg.tuiles = tuile_recs;
	cfg.nb = 0;
	u16 c, w0m;
	divu16((u32)(camera + 19), 320, &c);		// (camera + 19) mod 320
	divu16((u32)w0, 20, &w0m);					// w0 mod 20
	s16 p0[16];									// mode B : premier pixel du fond affiche, par bande
	s16 dec_bande[16];							// decalage de chaque bande (une fois par image)
	for (s16 k = 0; k < nb_bandes; k++)
	{
		s16 y0 = bandes_y0[k], y1 = bandes_y0[k + 1];
		s16 o = (s16)decalage16(k, base);
		dec_bande[k] = o;
		p0[k] = o >= 16 ? o - 16 : o + 304;		// (o - 16) mod 320
		if (y0 >= AP_H)
			continue;
		s16 u = o - (s16)c;						// (o - camera - 19) mod 320
		if (u < 0)
			u += 320;
		s16 j0 = w0m + (u >> 4);
		if (j0 >= 20)
			j0 -= 20;
		cfg.b[cfg.nb].n = y1 - y0;
		cfg.b[cfg.nb].src = fond_bandes[k] + ((u & 15) * NG_SRC + j0) * 8;
		cfg.nb++;
	}
	PROF(1);
#if BENCH_PARTIE != 9
	composer_lignes(&cfg);
	PROF(2);
#if BENCH_PARTIE == 1
	composer_lignes(&cfg);
#endif
	// groupes pleins et figes des colonnes qui n'etaient pas dans la fenetre de ce ruban
	for (s16 w = w0; w < w0 + NG; w++)
		if (w < pw0 || w >= pw0 + NG)
		{
			composer_bord(r + 8 * (s32)w, carte_r + (s32)(w >> 1) * RANGEES, tuile_recs, w & 1, &cfg, 8 * (w - w0), RANGEES, 0);
#if BENCH_PARTIE == 5
			composer_bord(r + 8 * (s32)w, carte_r + (s32)(w >> 1) * RANGEES, tuile_recs, w & 1, &cfg, 8 * (w - w0), RANGEES, 0);
#endif
		}
	PROF(3);
#endif
	fenetre_prec[b] = w0;

	// mur (lignes 179-199) : ruban qui defile avec le mur, entierement recompose a chaque image (herbe dans ses trous,
	// groupes pleins ecrits par le code de ses tuiles : pas de passe du bord)
	if (mur_visible)
	{
		u32 mu = (u32)base * PL_MUR_NUM + PL_MUR_P + 304;	// monde du mur au pixel 0 de l'ecran (+ 320 : positif)
		mur_w0 = (s16)(mu >> 4);
		mur_hs = (s16)(mu & 15);
		u16 om, mw0m;
		divu16(mu + 16, 320, &om);				// decalage du mur o = (base * 7 + 45) mod 320
		divu16((u32)mur_w0, 20, &mw0m);
		static s16 plan_mur_w0 = -1000;
		if (mur_w0 != plan_mur_w0)
		{
			preparer_plan_mur(mur_w0);
			plan_mur_w0 = mur_w0;
		}
		static compo_t cm;
		u8 *rm = mur_ruban[b];
		cm.dst = rm + 8 * (s32)mur_w0;
		cm.lignes = plans_mur_lignes;
		cm.tuiles = tuile_recs;
		cm.nb = 0;
		for (s16 k = 0; k < nb_bandes; k++)
		{
			s16 y0 = bandes_y0[k], y1 = bandes_y0[k + 1];
			if (y1 <= PL_MUR_Y)
				continue;
			s16 o = dec_bande[k];
			s16 u = o - (s16)om;					// herbe vue du mur : (o_herbe - o_mur) mod 320
			if (u < 0)
				u += 320;
			s16 j0 = mw0m + (u >> 4);
			if (j0 >= 20)
				j0 -= 20;
			s16 saut = y0 < PL_MUR_Y ? PL_MUR_Y - y0 : 0;
			cm.b[cm.nb].n = y1 - y0 - saut;
			cm.b[cm.nb].src = fond_bandes[k] + ((u & 15) * NG_SRC + j0) * 8 + (s32)saut * 16 * NG_SRC * 8;
			cm.nb++;
		}
#if BENCH_PARTIE != 9
		PROF(4);
		composer_code(&cm);
		PROF(9);
#endif
	}
	PROF(4);

	heros_dessiner(b, w0, camera, p0);
	PROF(5);
#if BENCH_PARTIE == 7
	for (s16 k = 0; k < 20; k++)				// mesure : cout du heros (effacement + dessin) x 20
	{
		heros_effacer_b(b);
		heros_dessiner(b, w0, camera, p0);
	}
#endif

	// affichage : la liste, avec les registres de la ligne 0 en tete (ecrits par liste_vbl)
	preparer_liste(b, w0, camera, p0);
	affichage_t r0;
	registres(r0, 0, b, w0, camera, p0);
	u16 *l = listes[b];
	*(u32 *)&l[4] = r0.adr;
	l[6] = (u16)((r0.hs << 8) | r0.lw);
	PROF(6);
}

// image du tampon b terminee : liste_vbl la montrera (2 VBL au moins apres la precedente). En mesure sans attente
// (BENCH) : elle remplace celle en attente.
static void montrer(s16 b)
{
#if !BENCH
	while (liste_attente) { }
#endif
	liste_attente = (u8 *)listes[b];
}

// tampon libre : ni affiche (arme), ni en attente
static s16 tampon_libre(s16 b)
{
	for (;;)
	{
		b = b + 1 == NB_TAMPONS ? 0 : b + 1;
		u8 *l = (u8 *)listes[b];
		if (l != liste_armee && l != liste_attente)
			return b;
	}
}

static void palette_ligne0()
{
	// apres shift.init() (comme les exemples d'AGT)
	for (s16 b = 0; b < 2; b++)
		for (s16 c = 0; c < 16; c++)
			shift.setcolour(b, 0, c, pal[c]);
}

// ---------------------------------------------------------------------------------------------------------------------
//	Logique du heros, un tick (50 Hz), comme beast-falcon : debout = image 0 ; marche = 1 px de base par tick (camera
//	2), images de course 1-6, une tous les 5 ticks, l'image 1 tout de suite au premier tick de marche.
//	(Simplifie : pas encore le demi-tour de l'original, 5 ticks sur place, images 24-25.)

static s16 heros_dir = 1, heros_marche, heros_cpt, heros_course;

static void heros_tick(s16 d, s32 &camera)
{
	if (d)
	{
		heros_dir = d;
		camera += 2 * d;
		if (!heros_marche)
		{
			heros_marche = 1;
			heros_course = 1;
			heros_cpt = 5;
		}
		else if (--heros_cpt == 0)
		{
			heros_course = heros_course == 6 ? 1 : heros_course + 1;
			heros_cpt = 5;
		}
	}
	else
	{
		heros_marche = 0;
		heros_course = 0;
	}
	heros_image = heros_course + (heros_dir < 0 ? PL_HEROS_IMAGES : 0);
}

// ---------------------------------------------------------------------------------------------------------------------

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
		printf("%s : lecture impossible\r\n", FICHIER);
		Crawcin();
		return -1;
	}
#if SON
	if (!charger_son())
	{
		printf("SONPLAIN.BIN / .COR : lecture impossible\r\n");
		Crawcin();
		return -1;
	}
#endif
	preparer_tables_code();
	if (!preparer() || !preparer_lignes())
	{
		printf("memoire insuffisante\r\n");
		Crawcin();
		return -1;
	}
	for (s16 b = 0; b < NB_TAMPONS; b++)
	{
		ruban[b] = (u8 *)Malloc(RUBAN_TAILLE);
		if (!ruban[b])
		{
			printf("memoire insuffisante\r\n");
			Crawcin();
			return -1;
		}
		ruban[b] = (u8 *)(((u32)ruban[b] + 255) & ~255);
		mur_ruban[b] = (u8 *)Malloc(MUR_TAILLE);
		if (!mur_ruban[b])
		{
			printf("memoire insuffisante\r\n");
			Crawcin();
			return -1;
		}
		mur_ruban[b] = (u8 *)(((u32)mur_ruban[b] + 255) & ~255);
		fond0b[b] = (u8 *)Malloc((s32)H * FOND0_LIGNE);
		if (!fond0b[b])
		{
			printf("memoire insuffisante\r\n");
			Crawcin();
			return -1;
		}
		u32 *d = (u32 *)fond0b[b];
		const u32 *sr = (const u32 *)fond0;
		for (s32 k = 0; k < (s32)H * FOND0_LIGNE / 4; k++)
			d[k] = sr[k];
	}

	s32 camera = CAMERA;
	s16 dir = AUTOTEST == 2 ? -1 : 1;
	long bench_vbl = 0;
	static u32 etalon_vbl;
#if BENCH_TOUR
	static long tour_hist[8], tour_vbl;
#endif

	{
		machinestate.save();
		shift.configure();
		shift.save();
		machinestate.claim();
		AGT_InstallInputService();

		shift.set_fieldmode(false);
		shift.init(STLow200);
		palette_ligne0();
		liste_pal0 = pal;
		*(volatile u32 *)0xa0 = (u32)liste_vbl;		// VBServiceVec : appele par le VBL d'AGT
#if SON
		son_init(son_image, son_corr, son_t_corr / 6, son_tampons, SON_FREQ);
		son_musique(2);								// musique du depart de la plaine
		vbl_suite = (void *)son_vbl;				// apres liste_vbl, a chaque VBL
#endif
		preparer_palette();
		preparer_offsets();

#if BENCH
		liste_rythme = 1;
#endif
#if PROFIL
		prof_init();
#endif
		// premiere image
		composer(0, camera);
		liste_active = (u8 *)listes[0];

		s16 b = 0;
		s16 vbl_prec = g_vbl;
		s16 image = 0;
#if BENCH
		s16 vbl_debut = g_vbl;
#endif
		for (;;)
		{
			if (key_states[1])			// Echap
				break;
#if BENCH_TOUR
			// parcours de toute la plaine : duree de chaque image (en VBL, au plus 7)
			{
				static s16 v_prec = g_vbl;
				if (image > 0)
				{
					s16 d = (s16)(v_prec - g_vbl);
					tour_hist[d > 7 ? 7 : d]++;
					tour_vbl += d;
				}
				v_prec = g_vbl;
				if (camera >= 24000)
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
			{
#if ETALON_PLAINE
				// mesure : part du processeur prise par les interruptions (VBL, liste, son), image figee
				volatile u32 *vbc = (volatile u32 *)0x462;
				u32 v = *vbc;
				while (*vbc == v) { }
				v = *vbc;
				boucle_etalon(1000000);			// 12 M cycles = 74.9 VBL sans interruption
				etalon_vbl = *vbc - v;
				break;
#endif
				continue;
			}
#endif
			for (s16 t = 0; t < ticks; t++)
			{
				s16 d = 0;					// direction demandee ce tick
#if (AUTOTEST || BENCH) && !LISTE_DUMP
				d = dir;
				if (camera > 24000)		// demi-tour aux extremites de la carte
					dir = -1;
				if (camera < 32)
					dir = 1;
#else
				if (key_states[0x4d])			// droite
					d = 1;
				else if (key_states[0x4b] && camera > 2)	// gauche
					d = -1;
				static bool m_prec;
				if (key_states[0x32] && !m_prec)	// M : mur en foret visible / cache
				{
					mur_foret = !mur_foret;
					mur_bascule = true;
				}
				m_prec = key_states[0x32];
#endif
				heros_tick(d, camera);
			}
			// tampon ni affiche ni en attente (triple tampon : une image en retard n'empeche pas de commencer la
			// suivante ; jamais de dessin dans le tampon affiche : pas de dechirement)
			b = tampon_libre(b);
			composer(b, camera);
			montrer(b);
			image++;
#if PROFIL
			{
				static u32 t0;
				u32 t = prof_temps();
				if (image > 1)
				{
					prof[7] += t - t0;
					prof_images++;
				}
				t0 = t;
			}
#endif
		}

		*(volatile u32 *)0xa0 = 0;
		vbl_suite = 0;
#if SON
		son_fin();
#endif
		liste_arret();
		shift.restore();
		AGT_RemoveInputService();
		machinestate.restore();
	}

#if LISTE_DUMP
	printf("BENCH entrees (ligne:cible) ruban0 %04x ruban1 %04x fond0 %04x :", (u16)(u32)ruban[0], (u16)(u32)ruban[1],
		(u16)(u32)fond0);
	for (s16 i = 0; i < dump_n && i < 30; i++)
		printf(" %d:%04x:%d:%04x", dump_y[i], dump_cible[i], (s16)dump_reste[i], dump_lu[i]);
	printf("\r\n");
#endif
#if PROFIL
	printf("BENCH profil (%ld images, VBL par image, interruptions comprises) ; entrees de liste par image : %ld.%ld ; plans : %ld ; essai %ld tics\r\n",
		(long)prof_images, (long)(prof_entrees * 10 / prof_images / 10), (long)(prof_entrees * 10 / prof_images % 10), (long)prof_appels, (long)prof_essai);
	for (s16 k = 0; k < NPROF; k++)
	{
		long c = (long)(prof[k] * 651 / prof_images * 100 / 160256);	// centiemes de VBL
		printf("BENCH   %-15s %ld.%02ld\r\n", prof_nom[k], c / 100, c % 100);
	}
#endif
#if ETALON_PLAINE
	printf("BENCH etalon %ld VBL (74.9 sans interruption) : interruptions %ld %%\r\n", (long)etalon_vbl,
		(long)((etalon_vbl * 1000 - 74900) / etalon_vbl / 10));
#endif
#if BENCH_TOUR
	{
		long n = 0;
		for (s16 k = 0; k < 8; k++)
			n += tour_hist[k];
		printf("BENCH tour (%ld images) : moyenne %ld.%02ld VBL ; images de 0-7 VBL :", n, tour_vbl / n,
			tour_vbl * 100 / n % 100);
		for (s16 k = 0; k < 8; k++)
			printf(" %ld", tour_hist[k]);
		printf("\r\n");
		printf("BENCH affichage : images par duree a l'ecran (0-7 VBL) :");
		for (s16 k = 0; k < 8; k++)
			printf(" %ld", (long)liste_hist[k]);
		printf("\r\n");
	}
#elif BENCH
	long c100 = bench_vbl * 100 / BENCH;
	printf("BENCH camera %ld : %ld.%02ld VBL par image (%d images)\r\n", (long)CAMERA, c100 / 100, c100 % 100, BENCH);
#endif
	return 0;
}

entitydef_t entity_dictionary[] =
{
};

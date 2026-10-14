//======================================================================================================================
//	Le chateau (zones 5-7), porte de beast-falcon (src/chateau.i ; analyse : docs/analyse-chargement.md de beast-falcon,
//	"Le chateau") : il tourne dans le moteur des souterrains (a_chateau), comme dans l'original. Donnees : CHATEAU.BIN
//	(make_souter.py --chateau : sa carte et ses tuiles dans le jeu 0 du rendu, ses jeux de couleurs dans APAL).
//	Arrivee, zones 5-7 (passages), murs, haut sans effet, porte de sortie, couleurs : points de passage (avec la torche)
//	ou obscurite (sans : docs/chateau-ste.md), musique (banque SONCHAT, morceaux 1-3). Pas encore : creatures,
//	systemes A et B, arme, objet de la zone 6, hydre, le jetpack (zone 8).
//	Inclus par arbre.inl (avant arbre_tick).
//======================================================================================================================

static const s16 CH_PORTE0 = 0x1ff9, CH_PORTE1 = 0x2007;	// porte (rangee $30, haut : $2df7e)
static const s16 CH_HAUT_R = 0x3e, CH_HAUT_BASE = 0x1e9d;	// rangee $3e : haut sans effet avant la base $1e9d ($2de22)
// jeux de couleurs (APAL de CHATEAU.BIN : CHATEAU_PALETTES de beast-falcon) ; CH_K : bande inchangee
enum { CH_DEF, CH_N1, CH_C4 = 6, CH_D2, CH_E0, CH_EE, CH_FC, CH_0A, CH_18, CH_26, CH_34, CH_42, CH_BLANC, CH_K = -1 };
static const s16 CH_OBSCUR_NOIR = 3;			// obscurite : a partir de ce palier, le fond en noir (docs/chateau-ste.md)

// 3 bandes puis limite des bandes 0 et 1 (lignes depuis le haut du decor ; 0 : inchangee)
static void chateau_couleurs(const s8 *c)
{
	for (s16 k = 0; k < 3; k++)
		if (c[k] >= 0)
			a_bandes[k] = c[k];
	if (c[3])
		BANDES_Y[0] = Y_DECOR + (u8)c[3];
}

// zone (5-7) : la carte et les tuiles ne changent pas (seuls les ennemis, plus tard)
static void chateau_zone(s16 z)
{
	a_zone = z;
	a_coldec = 0;
	a_basedec = CHATEAU_BASE0 - ARBRE_BASE0;
}

// arrivee (beast-falcon chateau_entree) : couleurs $5b206 partout (sub_36b92), zone 5, base $2000, rangee $30
static void chateau_entree()
{
	static const s8 defaut[4] = { CH_DEF, CH_DEF, CH_DEF, 75 };
	chateau_couleurs(defaut);
	chateau_zone(5);
	zone_tuiles(0);
	a_x = CHATEAU_X0;
	s_rang = 0x30 - CH_R;
#ifdef CHATEAU_X								// (test : -DCHATEAU_X=n -DCHATEAU_RANG=r, r comme $382e2 ; le fond comme
	a_x = CHATEAU_X;							//  apres la marche, a mi-vitesse)
	s_fond_p = (s16)(((CHATEAU_X - CHATEAU_X0) / 2 + 320 * 20) % 320);
#endif
#ifdef CHATEAU_RANG
	s_rang = CHATEAU_RANG - CH_R;
#endif
#ifdef CHATEAU_ZONE								// (test : -DCHATEAU_ZONE=6 ou 7)
	chateau_zone(CHATEAU_ZONE);
#endif
	direction = 1;
#ifdef CHATEAU_DIR								// (test : -DCHATEAU_DIR=-1 : regard a gauche)
	direction = CHATEAU_DIR;
#endif
}

// passages entre les zones (boucle principale, $31bbe-$31d36), a la base et la rangee exactes : zone de depart, base,
// rangee ($382e2), zone d'arrivee ; vers la zone 6 en rangee $30, ou vers la zone 5 hors des rangees $31 et $39 : heros
// debout (image 0)
static void chateau_passages()
{
	static const s16 table[][4] = { { 5, 0x1f30, 0x19, 6 }, { 5, 0x1f64, 0x30, 6 }, { 5, 0x2070, 0x33, 6 },
		{ 5, 0x2150, 0x3c, 7 }, { 6, 0x1f4b, 0x21, 5 }, { 6, 0x1f95, 0x30, 5 }, { 6, 0x2070, 0x31, 5 },
		{ 7, 0x2150, 0x39, 5 } };
	s16 b = arbre_base(), r = s_rang + CH_R;
	for (s16 k = 0; k < (s16)(sizeof(table) / sizeof(table[0])); k++)
		if (table[k][0] == a_zone && table[k][1] == b && table[k][2] == r)
		{
			s16 z = table[k][3];
			if ((z == 6 && r == 0x30) || (z == 5 && r != 0x31 && r != 0x39))
				heros_img = H_DEBOUT;
			chateau_zone(z);
			return;
		}
}

// marche a droite (avant le pas, $2f67e) : un mur arrete le heros ? Rangee $3e : a la base $226e tant que l'hydre vit
// ($382f6), a la base $20f4 tant que l'objet de la zone 6 n'a pas servi ($382f3)
static bool chateau_mur()
{
	if (s_rang != 0x3e - CH_R)
		return false;
	s16 b = arbre_base();
	return (b == 0x226e && !hydre_morte) || (b == 0x20f4 && !ch_objet_servi);
}

static bool chateau_haut_bloque()				// haut sans effet (rangee $3e avant la base $1e9d, $2de22)
{
	return s_rang == CH_HAUT_R - CH_R && arbre_base() < CH_HAUT_BASE;
}

// haut devant la porte (rangee $30, bases $1ff9-$2006, $2df7e) : le heros se tourne (image 24, 5 ticks : $2df42,
// sub_30136, sans bruit), puis la sortie (loc_28d60)
static const s16 CH_PORTE_TICKS = 5;
static bool chateau_porte_test()
{
	s16 b = arbre_base();
	if (s_rang != 0x30 - CH_R || b < CH_PORTE0 || b >= CH_PORTE1)
		return false;
	a_porte = CH_PORTE_TICKS;
	heros_img = H_TROIS_QUARTS;
	return true;
}

static void chateau_porte()						// un tick de la porte prise : image 25 a la fin, et la sortie
{
	if (--a_porte)
		return;
	heros_img = H_FACE;
	a_sortie = true;
}

// couleurs, a chaque tick ($31ab6, $36a7a). Sans la torche : zone 5, rangee $30, bases $1fe7-$2019 : jeu de l'entree k
// (0 a la porte, $2000 ; k = 1-5 tous les 5 pas) sur les 3 bandes (le fond : en noir a partir de CH_OBSCUR_NOIR). Avec :
// points de couleurs de la zone (bases, rangee de la carte, couleurs en regardant a gauche puis a droite)
struct ch_point_t { s16 base, rang; s8 g[4], d[4]; };
#define CHD { CH_DEF, CH_DEF, CH_DEF, 75 }
static const ch_point_t ch_table5[] = {
	{ 0x2000, 0x28 - CH_R, CHD, { CH_K, CH_C4, CH_K, 30 } },
	{ 0x2240, 0x28 - CH_R, { CH_K, CH_C4, CH_K, 30 }, CHD },
	{ 0x2258, 0x21 - CH_R, { CH_E0, CH_E0, CH_K, 0 }, CHD },
	{ 0x2188, 0x21 - CH_R, CHD, { CH_E0, CH_E0, CH_K, 0 } },
	{ 0x2298, 0x36 - CH_R, { CH_K, CH_D2, CH_K, 50 }, CHD },
	{ 0x2189, 0x36 - CH_R, CHD, { CH_K, CH_D2, CH_K, 50 } },
	{ -1, 0, { 0 }, { 0 } } };
static const ch_point_t ch_table6[] = {
	{ 0x1f24, 0x18 - CH_R, { CH_EE, CH_FC, CH_K, 125 }, CHD },
	{ 0x1e10, 0x18 - CH_R, CHD, { CH_EE, CH_FC, CH_K, 125 } },
	{ 0x1f48, 0x30 - CH_R, { CH_0A, CH_0A, CH_K, 0 }, CHD },
	{ 0x1e11, 0x30 - CH_R, CHD, { CH_0A, CH_0A, CH_K, 0 } },
	{ 0x1e19, 0x38 - CH_R, CHD, { CH_18, CH_18, CH_K, 0 } },
	{ 0x1ff8, 0x38 - CH_R, { CH_18, CH_18, CH_K, 0 }, CHD },
	{ 0x20c4, 0x18 - CH_R, CHD, { CH_K, CH_26, CH_K, 25 } },
	{ 0x2298, 0x18 - CH_R, { CH_K, CH_26, CH_K, 25 }, CHD },
	{ 0x2001, 0x3e - CH_R, { CH_K, CH_34, CH_K, 50 }, { CH_K, CH_34, CH_K, 50 } },
	{ 0x2098, 0x3e - CH_R, { CH_K, CH_34, CH_K, 50 }, CHD },
	{ 0x1ec3, 0x3e - CH_R, CHD, CHD },
	{ -1, 0, { 0 }, { 0 } } };
static const ch_point_t ch_table7[] = {
	{ 0x21a0, 0x3e - CH_R, CHD, { CH_42, CH_42, CH_K, 0 } },
	{ 0x228d, 0x3e - CH_R, CHD, CHD },
	{ -1, 0, { 0 }, { 0 } } };
#undef CHD

static void chateau_points()
{
	s16 b = arbre_base();
	if (!lumiere)
	{
		if (a_zone != 5 || s_rang != 0x30 - CH_R)
			return;
		static const s16 obscur[][2] = { { 0x2000, 0 }, { 0x1ffb, 1 }, { 0x2005, 1 }, { 0x1ff6, 2 }, { 0x200a, 2 },
			{ 0x1ff1, 3 }, { 0x200f, 3 }, { 0x1fec, 4 }, { 0x2014, 4 }, { 0x1fe7, 5 }, { 0x2019, 5 } };
		for (s16 k = 0; k < (s16)(sizeof(obscur) / sizeof(obscur[0])); k++)
			if (obscur[k][0] == b)
			{
				s8 c[4] = { (s8)obscur[k][1], (s8)obscur[k][1], (s8)obscur[k][1], 0 };
				chateau_couleurs(c);
				ch_noir = obscur[k][1] >= CH_OBSCUR_NOIR;
				return;
			}
		return;
	}
	for (const ch_point_t *p = a_zone == 6 ? ch_table6 : a_zone == 7 ? ch_table7 : ch_table5; p->base >= 0; p++)
		if (p->base == b && p->rang == s_rang)
		{
			chateau_couleurs(direction < 0 ? p->g : p->d);
			return;
		}
	if (a_zone == 7 && s_rang == 0x3e - CH_R)	// zone 7, rangee $3e : morceau 3 a la base $21dc, 2 a $2174 ($36d0c)
	{
		if (a_musique != 3 && b == 0x21dc)
			musique(3);
		else if (a_musique == 3 && b == 0x2174)
			musique(2);
	}
}

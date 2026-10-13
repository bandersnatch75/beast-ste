//======================================================================================================================
//	Logique de l'arbre-maison (zone 1), portee de beast-falcon (src/arbre.i, src/souterrain.i ; voir aussi
//	docs/analyse-chargement.md de beast-falcon, "L'arbre-maison") : marche contre les murs, demi-tour, saut, echelles
//	(approche, montee, descente, fin de montee automatique, sortie), chute, points de passage (couleurs des bandes).
//	Coups du heros, accroupi, coup recu, mort, coeur du compteur : ceux de la plaine (src/jeu.inl), dans l'ordre de
//	l'arbre de beast-falcon ; les coups ne touchent encore rien (pas encore de creatures ni d'ennemis).
//	Pas encore : creatures, ennemis, objets, passages de zone, teleporteur, musique, priorite du heros (derriere le
//	premier plan), sortie a gauche et fin de partie (ici : retour au depart).
//	Un tick de 50 Hz par appel (arbre_tick), valeurs de l'original telles quelles.
//	Inclus par souter.cpp (carte, tables) ; commandes : J_* (bits du joystick).
//======================================================================================================================

enum { J_HAUT = 1, J_BAS = 2, J_GAUCHE = 4, J_DROITE = 8, J_FEU = 128 };

// images du heros (rangs dans IMG : make_souter.py HEROS_IMAGES, ceux de la plaine) ; retournees : + SO_HEROS_RET
enum { H_DEBOUT = 0, H_COURSE = 6, H_SAUT = 7, H_TROIS_QUARTS = 8, H_FACE = 9, H_MORT = 10, H_POING_A = 14, H_POING_B = 15,
	H_POING = 16, H_BAS_A = 17, H_BAS = 18, H_PBAS_A = 19, H_PBAS_B = 20, H_PBAS = 21, H_PIED_A = 22, H_PIED = 23,
	H_ECHELLE = 24 };

static const s16 ARBRE_X0 = 0x1f4 - 468;		// a_x au depart (etat maison3) : x carte du pixel 0 de l'original
static const s16 ARBRE_BASE0 = 0x60e - ARBRE_X0 / 2;
static const s16 ANIM_TICKS = 5, ECHELLE_TICKS = 4;
static const s16 ENERGIE_MAX = 20, ENERGIE_MORT = 8, MORT_TICKS = 5, INVULN_TICKS = 80, FLASH_TICKS = 5;
static const s16 FLASH_COUL = 14;				// silhouette du heros touche : place 14, blanche pendant le flash
// tuiles relatives au pointeur de carte (colonne (a_x + 15) / 32, rangee s_rang)
static const s16 T_DROITE = 5 * SO_RANGEES + 5, T_GAUCHE = 4 * SO_RANGEES + 5, T_HAUT = 4 * SO_RANGEES + 5,
	T_BAS = 4 * SO_RANGEES + 6, T_BAS2 = 4 * SO_RANGEES + 7;

static const u16 *apal;							// [jeu 6][7] couleurs 1-7 des bandes (SOUTER.BIN, APAL)
static const s8 *saut_table;					// (SAUT)

static s32 a_ticks;								// ticks depuis l'entree (scripts de test)
static s16 a_x, s_rang, s_sous, direction, heros_y, anim_cpt, energie = ENERGIE_MAX;
static s16 demi_tour, saut, montee, saut_avant, pied, pied_pas;
static s16 poing, poing_bas, poing_pas, poing_tests, accroupi, acc_pas;
static s16 invuln, flash, mort, cri_mort, heros_ligne0, heros_haut = SO_HEROS_H, coeur_cpt = 1, coeur_img;
static bool fin_partie;
static const u8 *mort_table;
// creatures (voir plus bas)
static s16 m_actif, m_retard, m_idx, m_cpt, m_x, m_y, m_y0, m_img, m_h, m_mort, m_chute, m_arret;
static u8 m_cpts[8];
static const u8 *m_fiche, *m_table;
static s16 cle, potion;							// objets pris ($382d8, $382dc)
static s16 eb0_etape;							// (systeme B : pas encore ; evt_63a)
static s16 coup_k, coup_zone;
static s16 m_rang;								// rang de la fiche de la creature active (ses couleurs : places 8 et 14)
static s16 a_ycam;								// ligne du haut de la fenetre au tick precedent (les creatures suivent)
						// (SOUTER.BIN, MORT : image, premiere ligne, hauteur, dy)
static s16 a_echelle, a_approche, a_pas, a_monte, a_descend, a_quitte, p_cpt, p_img, p_sens;
static s16 a_chute, a_chute_pas, a_chute_lignes, a_cible, a_trou, a_atterri;
static s16 s_fond_p;							// colonne du fond au pixel 0 de la fenetre de l'original
static s16 a_bandes[3];							// jeu de couleurs de chaque bande
static bool a_sortie;

static const s16 demi_tour_images[] = { H_TROIS_QUARTS, H_FACE, H_FACE, H_TROIS_QUARTS, 0 };
enum { POING_SORTIE = 1, POING_TENDU = 2, POING_RETOUR = 3, POING_NB_TESTS = 3, POING_RETOUR_TICKS = 3 };
enum { ACC_DESCEND = 1, ACC_BAS = 2, ACC_RELEVE = 3 };
static const s16 poing_sortie[] = { 0, H_POING_A, H_POING };							// $2d834
static const s16 poing_retour[] = { H_POING_B, H_POING_A };								// $2d870
static const s16 poing_sortie_bas[] = { H_BAS, H_PBAS_A, H_PBAS };						// $2d844
static const s16 poing_retour_bas[] = { H_PBAS_B, H_PBAS_A };							// $2d87c
static const s16 acc_descente[] = { 0, H_BAS_A, H_BAS };									// $2e320
static const s16 acc_releve[] = { H_BAS_A, 0 };											// $2e330
enum { PIED_TEST = -1, PIED_FIN = -2 };
static const s16 pied_etapes[] = { H_PIED_A, PIED_TEST, H_PIED, H_PIED_A, H_SAUT, PIED_FIN };	// $2d854
static const s8 fosse_marche[] = { 1,0,1,0,1,0,1,1,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,	// $2c7fa
								   5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5 };	// $2c813 (apres un saut)

// Points de passage (table $366f2) : base, rangee, couleurs des bandes 0-2 en regardant a gauche, puis a droite
// (-1 : inchangee ; le 4e octet de l'original, priorite du heros, n'est pas encore pris)
enum { A_V, A_S, A_C, A_R, A_D, A_E, A_K = -1 };
struct point_t { s16 base, rang; s8 g[3], d[3]; };
static const point_t arbre_table[] = {
	{ 0x649, 0, { A_V, A_V, A_V }, { A_S, A_S, A_S } },
	{ 0x650, 0xd, { A_S, A_S, A_S }, { A_K, A_C, A_K } },
	{ 0x744, 0xd, { A_K, A_C, A_K }, { A_S, A_S, A_S } },
	{ 0x6a7, 0x1e, { A_S, A_K, A_K }, { A_R, A_K, A_K } },
	{ 0x805, 0x1e, { A_R, A_D, A_K }, { A_S, A_S, A_S } },
	{ 0x648, 0x1e, { A_S, A_S, A_S }, { A_K, A_D, A_K } },
	{ 0x69e, 0x1e, { A_K, A_D, A_K }, { A_K, A_D, A_K } },
	{ 0x7d6, 0x26, { A_K, A_D, A_K }, { A_S, A_S, A_S } },
	{ 0x706, 0x26, { A_E, A_E, A_K }, { A_S, A_D, A_K } },
	{ 0x814, 0x2e, { A_K, A_D, A_K }, { A_S, A_S, A_S } },
	{ 0x65a, 0x2e, { A_S, A_S, A_S }, { A_K, A_D, A_K } },
	{ -1, 0, { 0 }, { 0 } } };

static inline s16 arbre_base() { return (a_x >> 1) + ARBRE_BASE0; }

static u8 arbre_tuile(s16 off)					// tuile relative au pointeur de carte
{
	s16 c = (a_x + 15) >> 5;
	s16 i = c * SO_RANGEES + s_rang + off;		// (bornee a la carte et a ses bordures : hors de la carte, l'original
	if (i < -SO_COLS_G * SO_RANGEES)			//  lit d'autres donnees)
		i = -SO_COLS_G * SO_RANGEES;
	if (i >= (SO_COLS + SO_COLS_D) * SO_RANGEES)
		i = (SO_COLS + SO_COLS_D) * SO_RANGEES - 1;
	return carte[i];
}

static inline bool echelle_tuile(u8 t) { return t >= 0xa9 && t <= 0xaf; }
static inline bool sol_tuile(u8 t) { return t >= 0xa4 && t <= 0xaa; }	// (zone 1 : jusqu'a $aa)
static inline bool tuile_vide(u8 t) { return t == 0 || (t >= 0x32 && t <= 0x35); }	// (zone 1 : trous $32-$35)

static void eb_vider();							// (systeme B : plus loin)
static bool chenille_bloque();					// (chenilles : plus loin)
static void chenilles_vider();

static void arbre_depart()
{
#ifdef ARBRE_X										// (test : -DARBRE_X=n -DARBRE_RANG=r : depart ailleurs, comme beast-falcon)
	a_x = ARBRE_X;
#else
	a_x = ARBRE_X0;
#endif
	s_sous = 0;
#ifdef ARBRE_RANG
	s_rang = ARBRE_RANG;
#else
	s_rang = 0;
#endif
	direction = 1;
	heros_y = SO_HEROS_Y;
	heros_img = H_DEBOUT;
	anim_cpt = 1;
	demi_tour = saut = montee = saut_avant = 0;
	a_echelle = a_approche = a_pas = a_monte = a_descend = a_quitte = 0;
	a_chute = a_trou = a_atterri = 0;
	s_fond_p = 0;
	a_bandes[0] = a_bandes[1] = a_bandes[2] = A_V;	// couleurs de l'entree ($4238a partout)
	a_sortie = false;
	a_ticks = 0;
	pied = poing = poing_tests = accroupi = 0;
	invuln = flash = mort = cri_mort = heros_ligne0 = 0;
	heros_haut = SO_HEROS_H;
	energie = ENERGIE_MAX;
	fin_partie = false;
	m_actif = cle = potion = eb0_etape = 0;
	eb_vider();
	chenilles_vider();
	a_ycam = 25 * s_rang + s_sous;
}

// --- coups et coup recu : comme la plaine (src/jeu.inl) ; les coups ne touchent encore rien ------------------------
static void bruit(u16) { }						// (pas encore de son dans le prototype)

static void frapper_heros()						// coup recu (sub_2ca1e)
{
	if (invuln)
		return;
	bruit(0x383);
	invuln = INVULN_TICKS;
	flash = FLASH_TICKS;
	energie--;
}

// --- creatures (sub_29c68, loc_35412) : comme la plaine (src/jeu.inl), avec les branches des souterrains de
// beast-falcon (src/beast.s) : apparition seulement au bord d'une rangee (s_sous = 0), sous-zone = rangee, cle et
// potions prises : plus d'apparition ; y qui suit le defilement vertical (arbre_tick, fin)
static const u8 *ob_crea;						// (SOUTER.BIN, CREA : make_souter.py creatures_bloc)
static const int CF_TAILLE = 20, CR_ETAPE = 20;
static const s16 M_VSTART = 44;					// y de l'original (VSTART) de la ligne 0 de la fenetre
static const s8 m_chute8[] = { -5,-4,-3,-3,-2,-2,-2,-1,-1,-1,0,0,1,1,1,2,2,2,3,3,4,5,6 };	// $29c24

static inline s16 aw(const u8 *p) { return *(const s16 *)p; }
static inline u32 al(const u8 *p) { return *(const u32 *)p; }
static inline const u8 *cr_fiches() { return ob_crea + SO_CR_ENTETE; }
static inline const u8 *cr_tables() { return ob_crea + al(ob_crea); }
static inline s16 cr_image(s16 i) { return (s16)al(ob_crea + al(ob_crea + 4) + 4 * i); }	// rang dans IMG
static inline const u16 *cr_coul(s16 f) { return (const u16 *)(ob_crea + SO_CR_COUL) + 2 * f; }	// places 8 et 14

static void monstre_apparait(const u8 *f)		// sub_29e22 ; une creature encore visible n'est pas remplacee ($29efa)
{
	if (s_sous)									// (sous terre : seulement au bord d'une rangee)
		return;
	if (m_actif && !m_retard)
	{
		s16 d = arbre_base() - m_x;
		if (d <= 0x5a && d > -0x52 && m_y <= 0xf4 && m_y + m_h > 0x2c)
			return;
	}
	m_fiche = f;
	m_rang = (s16)((f - cr_fiches()) / CF_TAILLE);
	m_table = cr_tables() + aw(f + 6);
	m_actif = 1;
	m_arret = 0;
	m_idx = 0;
	m_mort = 0;
	for (s16 k = 0; k < 8; k++)
		m_cpts[k] = 0;
	m_x = aw(f + 2);
	m_y = m_y0 = f[10];
	m_retard = f[11];
	m_img = aw(m_table);
	m_h = aw(m_table + 8);
	m_cpt = aw(m_table + 10);
}

// objet pris (attache 1 : $35714, puis loc_3165e selon le x de depart de la fiche) : cle, potions
static void monstre_pris()
{
	m_actif = 0;
	s16 x = aw(m_fiche + 2);
	if (x == 0x61a)								// cle ($3166e) : son $300, "FIND THE DOOR IT OPENS", icone
	{
		cle = 1;
		bruit(0x300);
		monstre_apparait(cr_fiches() + CF_TAILLE * SO_CR_CLE_MSG);
	}
	else if (x == 0x6a5)						// potion ($31704) : "FULL STRENGTH", son $30e, energie au maximum
	{
		potion = 1;
		bruit(0x30e);
		energie = ENERGIE_MAX;
		monstre_apparait(cr_fiches() + CF_TAILLE * SO_CR_POTION_MSG);
	}
}

static void monstre_logique()					// loc_35412
{
	if (!m_actif)
		return;
	if (m_retard)
	{
		m_retard--;
		return;
	}
	const u8 *a1;
	if (!m_cpt)									// etape suivante
	{
		a1 = m_table + CR_ETAPE * m_idx;
		s16 ret = aw(a1 + 14);
		bool saute = false;
		if (ret)
		{
			u8 &c = m_cpts[aw(a1 + 18)];
			if (!c)
				c = a1[17];
			if (--c)
			{
				m_idx -= ret;
				saute = true;
			}
		}
		if (!saute)
			m_idx = aw(a1 + 12) ? 0 : m_idx + 1;
		a1 = m_table + CR_ETAPE * m_idx;
		m_cpt = aw(a1 + 10);
		if (!m_mort)
			m_y = (m_y + aw(a1 + 2)) & 0xff;
	}
	m_cpt--;
	a1 = m_table + CR_ETAPE * m_idx;
	if (m_mort)									// projete : +/- 2, chute
	{
		m_x += m_mort == 2 ? 2 : -2;
		s16 c = m_chute++;
		m_y = (m_y + m_chute8[c < 23 ? c : 22]) & 0xff;
		if (m_y >= 0xdc)
		{
			m_actif = 0;
			return;
		}
	}
	else
	{
		m_img = aw(a1);
		m_h = aw(a1 + 8);
		m_x += aw(a1 + 4);
		s16 dx = m_x - aw(m_fiche + 4);
		if ((dx >= -1 && dx <= 2) || m_fiche[14] == m_y)	// x limite ($3556a), y de fin ($35584)
		{
			if (m_fiche[13] || m_arret)			// fin du cycle : disparait, ou recommence
				m_actif = 0;
			else
			{
				m_x = aw(m_fiche + 2);
				m_y = m_y0;						// (que le defilement vertical a suivi)
				m_idx = 0;
				for (s16 k = 0; k < 8; k++)
					m_cpts[k] = 0;
				m_img = aw(m_table);
				m_h = aw(m_table + 8);
				m_cpt = aw(m_table + 10);
			}
			return;
		}
		m_y = (m_y + aw(a1 + 6)) & 0xff;
	}
	u8 att = m_fiche[12];						// contact ($35610)
	if (att == 0xff)
		return;
	s16 d1 = m_x - arbre_base();
	if (d1 < (att == 1 ? -2 : -8) || d1 > 10)
		return;
	s16 d2 = heros_y + M_VSTART + 2;
	s16 b = m_y + m_h;
	if (accroupi == ACC_BAS)
		b -= 14;
	if (b < d2 || d2 + 0x2d < m_y)
		return;
	if (aw(m_fiche + 18) & 1)					// derriere le premier plan : ni coup ni prise ($3568a)
		return;
	if (att == 1)
		monstre_pris();
	else
		frapper_heros();
}

static void creatures_logique()					// sub_29c68 ; sous-zone = rangee $382e2
{
	s16 base = arbre_base();
	const u8 *f = cr_fiches();
	for (s16 i = 0; i < aw(ob_crea + 16); i++, f += CF_TAILLE)
		if (aw(f) == base && aw(f + 8) == s_rang && aw(f + 16) == 1)
		{
			if ((i == 5 && cle) || ((i == 6 || i == 7) && potion))	// objets pris : plus d'apparition
				continue;
			monstre_apparait(f);
			monstre_logique();
			return;
		}
	const u8 *a = ob_crea + al(ob_crea + 12);	// bases d'arret (base, sous-zone, zone)
	for (s16 i = 0; i < aw(ob_crea + 18); i++, a += 6)
		if (aw(a) == base && aw(a + 2) == s_rang && aw(a + 4) == 1 && m_actif && !s_sous)
		{
			if (m_fiche[13] || m_fiche[12])
				m_actif = 0;
			else
				m_arret = 1;
		}
	monstre_logique();
}

// le monstre est-il touche ? (loc_2ce88...) : d7 = ecart en hauteur, d2 = hauteur de la zone
static bool monstre_touche(s16 d7, s16 d2)
{
	if (!m_actif || !m_fiche[15])
		return false;
	s16 d1 = m_x - arbre_base();
	s16 d3 = 2;
	if (direction < 0)
	{
		d1 = -d1;
		d3 = 1;
		if (d1 < -2)
			return false;
	}
	else if (d1 < -1)
		return false;
	if (d1 > 0x16)
		return false;
	s16 y0 = heros_y + M_VSTART + d7;
	if (m_y + m_h < y0 || y0 + d2 < m_y)
		return false;
	m_mort = d3;
	bruit(0x385);
	m_chute = 0;
	return true;
}

static void evt_63a()							// evenement de la base $63a, rangee 0 (sub_35ff6)
{
	if (eb0_etape || !m_actif || m_idx || arbre_base() != 0x63a || s_rang)
		return;
	bruit(0x304);
	m_idx = 1;
	m_cpt = 10;
	eb0_etape = 1;
}

// --- systeme B (sub_29544) : objets pilotes par script ; comme la plaine (src/jeu.inl), branches des souterrains de
// beast-falcon : groupes reperes par zone, base et rangee, camera du souterrain (a_x + 468), sol en ligne 150,
// rangee 0 jusqu'a la base $620 sans contact ; chaque objet est dessine a sa derniere position visible s'il l'etait a
// ce tick ou au precedent (eb_visible : un objet qui clignote un tick sur deux reste visible a 25 img/s)
struct eb_t
{
	s16 actif, x, y, pas, cpt;
	u8 rep[4];
	s16 bmin, bmax, ylim, xlim;
	const u8 *script;							// etape 0 (16 octets par etape ; nombre d'etapes en -2)
	s16 rang;
	u8 frappe, proj;
	s16 mort, chute;
	s16 vt, vy, vimg;							// dernier tick ou il etait visible, son y et son image
};
static const int EB_NB = 12, EB_ETAPE = 16, EB_OBJ = 18, EB_CHUTE_NB = 20, EB_SOL = 150;
static eb_t enb[EB_NB];
static const u8 *ob_enb;						// (SOUTER.BIN, ENB : make_souter.py enb_bloc)
static const s8 eb_chute_tombe[] = { 1,2,3,4,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5 };				// $2951c
static const s8 eb_chute_proj[] = { -6,-5,-4,-3,-2,-2,-1,-1,-1,0,0,1,1,1,2,2,3,4,5,6 };		// $294e4
static const s16 POING_D = 0x1a8, POING_G = 0x170, POING_MARGE_B = 0xc;

static inline s16 arbre_camera() { return a_x + 468; }	// $382d4
static inline const u8 *enb_scripts() { return ob_enb + al(ob_enb); }
static inline const u8 *enb_entete(s16 img) { return ob_enb + al(ob_enb + 4) + 12 * img; }	// l, h, 0, rang IMG

static void eb_vider()
{
	for (s16 i = 0; i < EB_NB; i++)
		enb[i].actif = 0;
}

static void eb_visible(eb_t &e)
{
	s16 img = aw(e.script + EB_ETAPE * e.pas);
	if (e.y + aw(enb_entete(img) + 2) <= 0 || e.y >= EB_SOL)	// au-dessus de l'ecran, sous le sol
		return;
	e.vy = e.y;
	e.vimg = img;
	e.vt = (s16)a_ticks;
}

static void ennemis_logique()
{
	s16 base = arbre_base();
	bool vivant = false;
	for (s16 i = 0; i < EB_NB; i++)
		vivant |= enb[i].actif != 0;
	if (!vivant)								// aucun objet : un groupe a faire apparaitre ?
	{
		const u8 *g = ob_enb + 20;
		for (s16 n = aw(ob_enb + 12); n > 0; n--)
		{
			s16 zz = aw(g), b = aw(g + 2), r = aw(g + 4), nb = aw(g + 6);
			g += 8;
			if (zz == 1 && b == base && r == s_rang)
			{
				s16 camera = arbre_camera();
				for (s16 k = 0; k < nb; k++, g += EB_OBJ)
				{
					eb_t &e = enb[k];
					e.actif = 1;
					e.vt = (s16)a_ticks - 100;	// (pas encore visible)
					e.x = aw(g) + camera;
					e.y = aw(g + 2);
					e.bmin = aw(g + 4);
					e.bmax = aw(g + 6);
					e.ylim = aw(g + 8);
					e.xlim = aw(g + 10);
					s16 debut = aw(g + 12), rang = aw(g + 14);
					e.rang = rang;
					e.frappe = g[16];
					e.proj = g[17];
					e.mort = 0;
					const u8 *sc = enb_scripts();
					while (rang--)
						sc += 2 + EB_ETAPE * aw(sc);
					e.script = sc + 2;
					e.pas = debut;
					if (k == 0)
						eb0_etape = debut;
					e.cpt = aw(e.script + EB_ETAPE * debut + 6);
					e.rep[0] = e.rep[1] = e.rep[2] = e.rep[3] = 0;
				}
				break;
			}
			g += EB_OBJ * nb;
		}
	}
	for (s16 i = 0; i < EB_NB; i++)
	{
		eb_t &e = enb[i];
		if (!e.actif)
			continue;
		const u8 *et;
		if (e.mort)								// touche : plus de script
		{
			const s8 *t = eb_chute_proj;
			if (e.mort == 1)
				t = eb_chute_tombe;
			else
				e.x += e.mort == 2 ? 6 : -6;
			s16 c = e.chute++;
			e.y += t[c < EB_CHUTE_NB ? c : EB_CHUTE_NB - 1];
			if (e.y >= EB_SOL)
			{
				e.actif = 0;
				continue;
			}
			et = e.script + EB_ETAPE * e.pas;
		}
		else
		{
			if (!e.cpt)							// etape finie : suivante
			{
				const u8 *a3 = e.script + EB_ETAPE * e.pas;
				s16 retour = aw(a3 + 10);
				bool saute = false;
				if (retour)
				{
					u8 &r = e.rep[a3[13]];
					if (!r)
						r = a3[12];
					if (--r)
					{
						e.pas -= retour;
						saute = true;
					}
				}
				if (!saute)
				{
					if (aw(a3 + 8))
						e.pas = 0;
					else if (++e.pas >= aw(e.script - 2))
					{
						e.actif = 0;			// au-dela de la derniere etape exportee
						continue;
					}
				}
				e.cpt = aw(e.script + EB_ETAPE * e.pas + 6);
			}
			e.cpt--;
			et = e.script + EB_ETAPE * e.pas;
			e.x += aw(et + 2);
			e.y += aw(et + 4);
		}
		eb_visible(e);
		if (base == e.bmin || base == e.bmax || e.x == e.xlim || e.y == e.ylim)	// disparition ($298a0)
		{
			e.actif = 0;
			continue;
		}
		if (e.mort || (!s_rang && base <= 0x620))	// touche, ou rangee 0 jusqu'a la base $620 : pas de contact
			continue;
		s16 d1 = e.x - arbre_camera();			// contact avec le heros ($298cc, $2996a)
		if (d1 >= 0x220)
			continue;
		const u8 *en = enb_entete(aw(et));
		s16 d2 = d1 + 16 * aw(en);
		if (d2 <= 0xff || d2 < 0x18c || d1 >= 0x192)
			continue;
		s16 d4 = heros_y + 2;
		s16 d3 = e.y + aw(en + 2);
		if (accroupi == ACC_BAS)
			d3 -= 14;
		if (d3 <= d4 || d4 + 44 < e.y)
			continue;
		frapper_heros();
	}
}

// --- chenilles (sub_2ae5a, emplacements $37d44 / $37d72, rangee $d ; beast-falcon arbre_chenilles) ----------------
// image 80x45 collee dans le premier plan (ici : dessinee par-dessus, dans ses couleurs), lignes 105-149, x ecran
// 145 + d (d = x - camera) ; avancent a gauche de 1 par tick jusqu'a x $31c, $54 d'ecart avec l'autre ; a d <= $e :
// coup ($32 ticks entre deux) ; bloquent la marche a droite a d <= 8 ; le coup de poing accroupi vers la droite les
// enfonce (table $2ae40). Apparition : base $655 (la premiere, x $37c), ou bases $6a0-$6ff (a camera + $b0, si l'autre
// est a moins de $3c).
struct chen_t { s16 actif, x, img, anim, att, viv, cool, touche, tidx, h, d; };
static const s16 CHEN_H = 45, CHEN_Y = 105, CHEN_X = 145;
static chen_t chen_a, chen_b;
static const u8 chen_enfonce[] = { 1,1,2,2,3,3,4,4,5,5,6,6,0 };	// ($2ae40)

static void chenille_init(chen_t &c)
{
	c.actif = 1;
	c.img = 0;
	c.anim = 5;
	c.att = 0;
	c.viv = 1;
	c.cool = 4;
	c.touche = 0;
	c.h = CHEN_H;
}

static void arbre_chenille(chen_t *c, chen_t &autre)
{
	if (c->actif != 1)
	{
		s16 b = arbre_base();					// apparition ($2aef8)
		if (s_rang != 0xd)
			return;
		if (b >= 0x6a0)
		{
			if (b >= 0x700)
				return;
			s16 cam = arbre_camera();			// si l'autre est deja a moins de $3c ($2afc8)
			if (autre.x - cam > 0x3c)
				return;
			c->x = cam + 0xb0;
			chenille_init(*c);
		}
		else
		{
			if (b != 0x655 || chen_a.actif == 1)	// la premiere ($2af72)
				return;
			chen_a.x = 0x37c;
			chenille_init(chen_a);
			return;								// (rien d'autre a ce tick : le rts de .init)
		}
	}
	if (c->touche)								// touchee : elle s'enfonce ($2b08a)
	{
		u8 d = chen_enfonce[c->tidx++];
		if (!d)
		{
			c->actif = 0;
			c->x = 0;
			return;
		}
		c->h -= d;
	}
	else
	{
		bool fait = false;
		if (c->att)								// fin de l'image d'attaque
		{
			if (--c->anim)
				fait = true;
			else
			{
				c->anim = 4;
				c->att = 0;
				c->img = 5;
			}
		}
		if (!fait)
		{
			s16 d = c->x - arbre_camera();
			if (d <= 0xe)
			{
				if (!invuln)					// coup ($2af26)
				{
					if (c->cool)
						c->cool--;
					else if (c->viv == 1)
					{
						c->cool = 0x32;
						c->anim = 0xa;
						c->att = 1;
						c->img = 6;
						frapper_heros();
					}
				}
			}
			else if (c->x < 0x31c)
			{
				if (!c->img)					// arretee ($2b072)
					c->img = 1;
			}
			else
			{
				s16 e = c->x - autre.x;			// derriere l'autre : on attend ($2b0b0)
				if (!(autre.actif == 1 && e <= 0x54 && e >= 0))
				{
					c->x--;
					if (!--c->anim)
					{
						c->anim = 5;
						if (++c->img == 6)
							c->img = 0;
					}
				}
			}
		}
	}
	s16 d = c->x - arbre_camera();				// ($2b126)
	if (d < 0xb0)
		c->d = d;
}

static void chenilles_vider()
{
	chen_a.actif = chen_b.actif = 0;
	chen_a.x = chen_b.x = 0;
	chen_a.d = chen_b.d = -1;
}

static bool chenille_bloque()
{
	s16 cam = arbre_camera();
	return (chen_a.actif == 1 && chen_a.x - cam <= 8) || (chen_b.actif == 1 && chen_b.x - cam <= 8);
}

static void arbre_chenilles()
{
	chen_a.d = chen_b.d = -1;
	if (a_echelle || a_chute)
		return;
	arbre_chenille(&chen_a, chen_b);
	arbre_chenille(&chen_b, chen_a);
}

// coup de poing accroupi vers la droite ($2d548) : la chenille A (d <= $12), la B (active : d <= $12, sinon rien) ;
// ensuite les guerriers (pas encore)
static void arbre_poing_chenille()
{
	if (direction < 0)
		return;
	s16 cam = arbre_camera();
	chen_t *c = 0;
	if (chen_a.actif == 1 && chen_a.x - cam <= 0x12)
		c = &chen_a;
	else if (chen_b.actif)
	{
		if (chen_b.x - cam > 0x12)
			return;
		c = &chen_b;
	}
	else
		return;									// (les guerriers : pas encore)
	if (c->touche)
		return;
	c->touche = 1;
	c->tidx = 0;
	bruit(0x385);
}

// coup (poing ou pied) : d'abord la creature (si touchee : rien d'autre), puis le systeme B ; hauteur : touche si
// y + hauteur >= d4 et y <= d5 ; largeur en x - camera : POING_D a droite, POING_G a gauche (marge de $c)
static void poing_touche(s16 d4, s16 d5)
{
	if (monstre_touche(coup_k, coup_zone))
	{
		poing_tests = 0;
		return;
	}
	s16 camera = arbre_camera();
	s16 d3 = direction > 0 ? POING_D : POING_G;
	for (s16 i = 0; i < EB_NB; i++)
	{
		eb_t &e = enb[i];
		if (!e.actif || !e.frappe)
			continue;
		const u8 *en = enb_entete(aw(e.script + EB_ETAPE * e.pas));
		s16 d1 = e.x - camera, d2 = d1 + 16 * aw(en);
		if (direction > 0)
			d2 += POING_MARGE_B;
		else
			d1 -= POING_MARGE_B;
		if (d1 > d3 || d2 < d3 || e.y > d5 || e.y + aw(en + 2) < d4)
			continue;
		poing_tests = 0;
		bruit(0x385);
		e.frappe = 0;
		e.chute = 0;
		e.mort = !e.proj ? 1 : direction > 0 ? 2 : 3;
		break;
	}
}

static void poing_test_touche()
{
	coup_k = 0xf;								// (sous terre : $15 lignes plus haut que la plaine)
	coup_zone = 6;
	if (poing_bas)
	{
		coup_k = 0x1b;
		poing_touche(0x95 - 0x15, 0x9b - 0x15);
		arbre_poing_chenille();					// (arbre : le coup accroupi touche les chenilles)
	}
	else
		poing_touche(0x87 - 0x15, 0x8d - 0x15);
}

// coup de poing (sub_2cb52...) : vrai si un coup est en cours (ni saut ni marche ce tick)
static bool poing_logique(u8 j)
{
	s16 d1 = poing;
	if (!d1)
	{
		if (!(j & J_FEU))
			return false;
		if (accroupi && accroupi != ACC_BAS)
			return false;
		poing_bas = accroupi;
		poing = POING_SORTIE;
		bruit(0x380);
		poing_pas = 0;
		d1 = POING_SORTIE;
	}
	if (d1 == POING_SORTIE)
	{
		if (--anim_cpt > 0)
			return true;
		anim_cpt = 1;
		s16 p = poing_pas++;
		if (p == 3)
		{
			poing = POING_TENDU;
			poing_tests = POING_NB_TESTS;
			poing_test_touche();
		}
		else
			heros_img = (poing_bas ? poing_sortie_bas : poing_sortie)[p];
		return true;
	}
	if (d1 == POING_TENDU)
	{
		if (j & J_FEU)
		{
			if (poing_tests)
			{
				poing_tests--;
				poing_test_touche();
			}
		}
		else
		{
			poing_tests = 0;
			poing = POING_RETOUR;
			poing_pas = 0;
		}
		return true;
	}
	if (--anim_cpt > 0)							// retour
		return true;
	anim_cpt = POING_RETOUR_TICKS;
	s16 p = poing_pas++;
	if (p != 2)
	{
		heros_img = (poing_bas ? poing_retour_bas : poing_retour)[p];
		return true;
	}
	poing = 0;
	anim_cpt = 1;
	if (poing_bas)
	{
		heros_img = H_BAS;						// accroupi : on continue avec l'accroupissement
		return false;
	}
	heros_img = 0;
	return true;
}

static void accroupi_logique(u8 j)				// sub_2e266
{
	s16 d1 = accroupi;
	if (!d1)
	{
		if (!(j & J_BAS))
			return;
		accroupi = ACC_DESCEND;
		acc_pas = 0;
		d1 = ACC_DESCEND;
	}
	if (d1 == ACC_DESCEND)
	{
		if (--anim_cpt > 0)
			return;
		anim_cpt = 2;
		s16 p = acc_pas++;
		if (p == 3)
			accroupi = ACC_BAS;
		else
			heros_img = acc_descente[p];
		return;
	}
	if (d1 == ACC_BAS)
	{
		if (!(j & J_BAS))
		{
			accroupi = ACC_RELEVE;
			acc_pas = 0;
		}
		return;
	}
	if (--anim_cpt > 0)
		return;
	anim_cpt = 3;
	s16 p = acc_pas++;
	if (p == 2)
		accroupi = 0;
	else
		heros_img = acc_releve[p];
}

static void pied_logique(u8 j)					// coup de pied saute (loc_2da48)
{
	if (!pied)
	{
		if (!montee || !(j & J_FEU))
			return;
		pied = 1;
		bruit(0x380);
		pied_pas = 0;
		anim_cpt = 1;
	}
	if (--anim_cpt > 0)
		return;
	anim_cpt = 3;
	s16 e = pied_etapes[pied_pas++];
	if (e == PIED_FIN)
		pied = 0;
	else if (e == PIED_TEST)
	{
		heros_img = H_PIED;
		coup_k = 0x15;
		coup_zone = 8;
		poing_touche(heros_y + 42, heros_y + 50);
	}
	else
		heros_img = e;
}

static void mourir()							// loc_318e6
{
	if (!mort)
	{
		mort = 1;
		if (!cri_mort)
		{
			bruit(0x386);
			cri_mort = 1;
		}
		invuln = poing = accroupi = pied = 0;
		if (demi_tour)
		{
			if (demi_tour < 3)
				direction = -direction;
			demi_tour = 0;
		}
	}
	if (--anim_cpt > 0)
		return;
	anim_cpt = MORT_TICKS;
	if (mort == SO_MORT_ETAPES + 1)
	{
		fin_partie = true;
		return;
	}
	const s16 *e = (const s16 *)(mort_table + 8 * (mort - 1));
	mort++;
	heros_img = e[0];
	heros_ligne0 = e[1];
	heros_haut = e[2];
	heros_y += e[3];
}

// Un pas dans le sens d (marche ou saut en avant), sauf contre un mur ; a gauche en colonne 0 rangee 0 : sortie
static void arbre_marche(s16 d)
{
	if (d > 0)
	{
		u8 t = arbre_tuile(T_DROITE);
		if (t == 0xb0 || t == 0xb1)
			return;
		if (chenille_bloque())					// contre une chenille ($2f762)
			return;
		a_x += 2;
		if (++s_fond_p == 320)					// le fond suit a mi-vitesse
			s_fond_p = 0;
		return;
	}
	u8 t = arbre_tuile(T_GAUCHE);
	if (t == 0xb2 || t == 0xb3)
		return;
	if (!s_rang && a_x < 17)
	{
		a_sortie = true;
		return;
	}
	a_x -= 2;
	if (--s_fond_p < 0)
		s_fond_p = 319;
}

// Sol sous les pieds (sub_2fd32), d rangees de plus : vrai si le heros tombe
static bool arbre_vide(s16 d)
{
	if (s_rang + d > SO_RANGEES - 7)
		return false;
	u8 t5 = arbre_tuile(T_BAS + SO_RANGEES + d), t4 = arbre_tuile(T_BAS + d);
	bool v5 = tuile_vide(t5), v4 = tuile_vide(t4);
	if (v5 && t5 >= 0x32)
		a_trou = 1;
	s16 dx = a_x - ((a_x + 15) & -32);
	if (dx <= 0)
		return v4;
	if (dx >= 8)
		return v5;
	return v4 && v5;
}

// Debut de la chute (sub_2fdf4, sub_2fe2e) : hauteur en rangees jusqu'au sol ; au-dela de 5 rangees, energie - 3
// par rangee (le double sur un trou), energie 6 (mort) pres de l'entree (base <= $625)
static void arbre_tombe()
{
	a_echelle = a_approche = a_pas = a_quitte = a_monte = a_descend = demi_tour = 0;
	heros_img = 1;
	s16 k = 1;
	while (arbre_vide(k))
		k++;
	a_chute_lignes = 25 * k;
	a_cible = 0;
	s16 deg = k - 5;
	if (deg > 0)
	{
		deg *= 3;
		if (arbre_base() <= 0x625)
		{
			a_cible = 6;
			deg = 0;
		}
		else
			a_cible = energie - deg;
	}
	else
		deg = 0;
	if (a_trou)
	{
		a_cible -= deg;
		a_trou = 0;
	}
	a_chute_pas = a_atterri ? 25 : 0;
	a_chute = 1;
}

static void arbre_chute()						// un tick de chute (sub_2feda)
{
	s16 p = a_chute_pas++;
	s16 dy = p < 50 ? fosse_marche[p] : 5;
	if (!dy)
		return;
	if (dy > a_chute_lignes)
		dy = a_chute_lignes;
	a_chute_lignes -= dy;
	s_sous += dy;
	while (s_sous >= 25)
	{
		s_sous -= 25;
		s_rang++;
	}
	if (a_chute_lignes)
		return;
	a_chute = 0;
	heros_img = H_DEBOUT;
	anim_cpt = 1;
	if (a_cible)
		energie = a_cible < 7 ? 7 : a_cible;
}

// Approche de l'echelle : a moins de 4 pas a gauche ou 3 a droite de sa place (a_x = 32 x colonne) ; un pas par tick
static bool arbre_echelle_test()
{
	s16 d = ((a_x + 15) & -32) - a_x;
	if (d < -8 || d > 6)
		return false;
	a_pas = d >> 1;
	a_approche = 1;
	p_cpt = 3;
	heros_img = H_TROIS_QUARTS;
	return true;
}

static void echelle_image() { heros_img = H_ECHELLE + p_img - 26; }

static void echelle_bas()						// images 26-30 en aller-retour (sub_2e52e)
{
	if (--p_cpt)
		return echelle_image();
	p_cpt = ECHELLE_TICKS;
	if (p_sens)
	{
		if (++p_img == 31)
		{
			p_sens = 0;
			p_img = 30;
		}
	}
	else if (--p_img == 25)
	{
		p_sens = 1;
		p_img = 26;
	}
	echelle_image();
}

static void echelle_haut()						// ($2e0ce)
{
	if (--p_cpt)
		return echelle_image();
	p_cpt = ECHELLE_TICKS;
	if (!p_sens)
	{
		if (++p_img == 31)
		{
			p_sens = 1;
			p_img = 30;
		}
	}
	else if (--p_img == 25)
	{
		p_sens = 0;
		p_img = 26;
	}
	echelle_image();
}

static void arbre_points()						// points de passage (sub_3664a) : couleurs des bandes
{
	s16 b = arbre_base();
	for (const point_t *p = arbre_table; p->base >= 0; p++)
		if (p->base == b && p->rang == s_rang)
		{
			const s8 *c = direction < 0 ? p->g : p->d;
			for (s16 k = 0; k < 3; k++)
				if (c[k] >= 0)
					a_bandes[k] = c[k];
			return;
		}
}

static void echelle_tick(u8 j)					// sur l'echelle ($37c4a)
{
	bool monte = a_monte != 0;
	if (!monte && (j & J_HAUT))
		monte = s_sous || echelle_tuile(arbre_tuile(T_HAUT));	// au bord d'une rangee : echelle au-dessus ?
	if (monte)
	{
		echelle_haut();
		if (--s_sous < 0)
		{
			s_sous = 24;
			s_rang--;
		}
		if (a_monte)
			a_monte--;
		return;
	}
	if (j & J_HAUT)								// haut sans echelle au-dessus : rien
		return;
	bool desc = a_descend != 0;
	if (!desc && (j & J_BAS))
		desc = s_sous || echelle_tuile(arbre_tuile(T_BAS));
	if (desc)
	{
		echelle_bas();
		if (++s_sous == 25)
		{
			s_sous = 0;
			s_rang++;
		}
		if (a_descend)
			a_descend--;
		return;
	}
	if (j & J_BAS)
		return;
	s16 d = (j & J_DROITE) ? 1 : (j & J_GAUCHE) ? -1 : 0;	// gauche ou droite : quitter l'echelle (loc_2ec1a)
	if (!d)
		return;
	if (s_sous < 13)
	{
		if (!sol_tuile(arbre_tuile(T_BAS)))		// sol sous les pieds (tuiles $a4-$aa) ?
			return;
		a_monte = s_sous;						// pas encore au bord : on finit de monter
		if (a_monte)
			return;
		direction = d;							// descente de l'echelle (loc_2ec98)
		a_echelle = 0;
		a_quitte = 1;
		p_cpt = 1;
		heros_img = H_FACE;
		return;
	}
	if (sol_tuile(arbre_tuile(T_BAS2)))		// plus pres de la rangee suivante : on finit de descendre
		a_descend = 25 - s_sous;
}

// Scripts de test (comme ARBRE_SCRIPT de beast-falcon, src/beast.s) : (fin exclue, joystick), sur a_ticks
#if AUTOTEST == 7
#ifndef ARBRE_SCRIPT
#define ARBRE_SCRIPT 1
#endif
#if ARBRE_SCRIPT == 1
// a droite jusqu'a l'echelle de la colonne 14, descente, un pas a droite (le tronc arrete ensuite le heros), retour,
// remontee, a gauche jusqu'a la sortie (saut en route)
static const u16 arbre_script[] = { 30, 0, 174, J_DROITE, 190, 0, 400, J_BAS, 410, 0, 412, J_DROITE, 425, 0, 433, J_DROITE,
	440, 0, 453, J_GAUCHE, 460, 0, 680, J_HAUT, 690, 0, 692, J_GAUCHE, 700, 0, 800, J_GAUCHE, 803, J_GAUCHE | J_HAUT,
	1000, J_GAUCHE, 0 };
#endif
#if ARBRE_SCRIPT == 3
// (depart -DARBRE_X=128 -DARBRE_RANG=30) : a gauche jusqu'a la chute dans la fosse aux piques, puis gauche, droite, saut
static const u16 arbre_script[] = { 30, 0, 120, J_GAUCHE, 300, 0, 340, J_GAUCHE, 400, J_DROITE, 403, J_HAUT, 500, 0, 0 };
#endif
#if ARBRE_SCRIPT == 4
// (depart -DARBRE_X=128 -DARBRE_RANG=30) : chute dans la fosse, tout a gauche, tout a droite, sauts dans les deux sens
static const u16 arbre_script[] = { 30, 0, 120, J_GAUCHE, 300, 0, 600, J_GAUCHE, 1000, J_DROITE, 1005, J_DROITE | J_HAUT,
	1100, J_DROITE, 1200, J_GAUCHE, 1205, J_GAUCHE | J_HAUT, 1500, J_GAUCHE, 0 };
#endif
#if ARBRE_SCRIPT == 5
// coups : poing debout, poing accroupi, saut et coup de pied, saut en avant et coup de pied (ARBRE_SCRIPT=30 ajoute a
// une copie de beast-falcon pour la comparaison)
static const u16 arbre_script[] = { 30, 0, 60, J_FEU, 80, 0, 120, J_BAS, 140, J_BAS | J_FEU, 160, J_BAS, 180, 0,
	200, J_HAUT, 205, J_HAUT | J_FEU, 230, 0, 260, J_DROITE | J_HAUT, 265, J_DROITE | J_HAUT | J_FEU, 300, 0, 0 };
#endif
#if ARBRE_SCRIPT == 6
// (depart -DARBRE_X=128 -DARBRE_RANG=30) : chute dans la fosse aux piques, mort (ARBRE_SCRIPT=31 de la copie)
static const u16 arbre_script[] = { 30, 0, 120, J_GAUCHE, 400, 0, 0 };
#endif
#if ARBRE_SCRIPT == 7
// cle de l'arbre (depart -DARBRE_X=240 -DARBRE_RANG=46) : saut du trou, prise (script 5 de beast-falcon)
static const u16 arbre_script[] = { 30, 0, 75, J_GAUCHE, 78, J_GAUCHE | J_HAUT, 200, J_GAUCHE, 0 };
#endif
#if ARBRE_SCRIPT == 8
// idem, puis a droite : chute dans le trou, potion (script 6 de beast-falcon)
static const u16 arbre_script[] = { 30, 0, 75, J_GAUCHE, 78, J_GAUCHE | J_HAUT, 150, J_GAUCHE, 160, 0, 430, J_DROITE, 0 };
#endif
#if ARBRE_SCRIPT == 9
// a droite (creature verte de la rangee $33 : SOUTERCB)
static const u16 arbre_script[] = { 10, 0, 60, J_DROITE, 0 };
#endif
#if ARBRE_SCRIPT == 10
// chenille (depart -DARBRE_X=100 -DARBRE_RANG=13) : a droite jusqu'a elle, coup de poing accroupi, puis a droite
// (script 8 de beast-falcon)
static const u16 arbre_script[] = { 30, 0, 170, J_DROITE, 175, 0, 179, J_BAS, 200, J_BAS | J_FEU, 260, J_BAS, 280, 0,
	400, J_DROITE, 0 };
#endif
#if ARBRE_SCRIPT == 2
// echelle de la colonne 14, puis a gauche jusqu'a celle de la colonne 6, qui finit en l'air (chute de 3 rangees)
static const u16 arbre_script[] = { 30, 0, 174, J_DROITE, 190, 0, 400, J_BAS, 410, 0, 412, J_GAUCHE, 417, 0, 545, J_GAUCHE,
	560, 0, 800, J_BAS, 900, 0, 960, J_DROITE, 0 };
#endif
static u8 script_joystick()
{
	for (const u16 *p = arbre_script; *p; p += 2)
		if (a_ticks < (s32)p[0])
			return (u8)p[1];
	return 0;
}
#endif

#if AUTOTEST == 8
// (test : joystick au hasard, une nouvelle commande tous les 8 a 71 ticks ; ALEA = graine)
#ifndef ALEA
#define ALEA 1
#endif
static u8 hasard_joystick()
{
	static u32 x = ALEA;
	static s16 reste;
	static u8 j;
	if (--reste <= 0)
	{
		x = x * 1103515245 + 12345;
		static const u8 cmd[16] = { 0, J_DROITE, J_GAUCHE, J_HAUT, J_BAS, J_DROITE | J_HAUT, J_GAUCHE | J_HAUT, J_DROITE,
			J_FEU, J_FEU, J_BAS | J_FEU, J_HAUT | J_FEU, J_DROITE | J_HAUT | J_FEU, J_GAUCHE, J_DROITE, J_FEU };
		j = cmd[(x >> 16) & 15];
		reste = 8 + ((x >> 20) & 63);
	}
	return j;
}
#endif

static void arbre_tick(u8 j)
{
	a_ticks++;
	if (!--coeur_cpt)							// coeur : une image tous les energie / 4 ticks ($3473e)
	{
		coeur_cpt = energie >> 2;
		if (!coeur_cpt)
			coeur_cpt = 1;
		if (++coeur_img == SO_COEUR_NB)
			coeur_img = 0;
	}
	if (invuln)
		invuln--;
	if (flash)
		flash--;
#if AUTOTEST == 7
	j = script_joystick();
#elif AUTOTEST == 8
	j = hasard_joystick();
#if TOUR_SAUTS									// (test : replace toutes les 1000 ticks sur une position de souter_tour.h)
	if (a_ticks % 1000 == 0)
	{
		s16 k = (s16)((a_ticks / 1000) % TOUR_N);
		a_x = 16 * tour_pos[k][0] + 64;		// (le heros 4 colonnes plus loin que le bord de la fenetre)
		s_rang = tour_pos[k][1];
		s_sous = 0;
		a_echelle = a_approche = a_pas = a_monte = a_descend = a_quitte = a_chute = saut = demi_tour = 0;
		heros_y = SO_HEROS_Y;
	}
#endif
#endif
#ifdef DEBUG_MEM
	{										// (test : position en $200 pour le debogueur de Hatari)
		volatile s16 *m = (volatile s16 *)0x200;	// (pas $380-$3ff : le TOS y range son rapport de plantage)
		m[0] = (s16)a_ticks;
		m[1] = a_x;
		m[2] = s_rang;
		m[3] = s_sous;
		m[4] = heros_img;
		m[5] = direction;
	}
#endif
	if (energie < ENERGIE_MORT)					// mort ($31a9c) : plus de commandes
	{
		mourir();
		goto fin;
	}
	if (a_chute)
	{
		arbre_chute();
		goto fin;
	}
	if (!saut && arbre_vide(0))
	{
		arbre_tombe();
		a_atterri = 0;
		goto fin;
	}
	a_atterri = 0;
	if (a_echelle)
	{
		echelle_tick(j);
		goto fin;
	}
	if (a_pas)									// approche de l'echelle : un pas par tick (sub_30028)
	{
		if (a_pas < 0)
		{
			a_pas++;
			a_x -= 2;
		}
		else
		{
			a_pas--;
			a_x += 2;
		}
	}
	if (a_approche)								// images 24 (3 ticks), 25 (4 ticks), puis sur l'echelle
	{
		if (--p_cpt)
			goto fin;
		p_cpt = ECHELLE_TICKS;
		if (a_approche == 1)
		{
			a_approche = 2;
			heros_img = H_FACE;
			goto fin;
		}
		a_approche = 0;
		a_echelle = 1;
		p_img = 26;
		echelle_image();
		goto fin;
	}
	if (a_quitte)								// descente de l'echelle : 25 (1 tick), 24 (4 ticks), debout
	{
		if (--p_cpt)
			goto fin;
		if (a_quitte != 2)
		{
			a_quitte = 2;
			p_cpt = ECHELLE_TICKS;
			heros_img = H_TROIS_QUARTS;
			goto fin;
		}
		a_quitte = 0;
		heros_img = H_DEBOUT;
		anim_cpt = 1;
		goto fin;
	}
	if (demi_tour)								// (comme dans la plaine)
	{
		heros_img = demi_tour_images[demi_tour - 1];
		if (demi_tour == 3)
			direction = -direction;
		if (++demi_tour == 6)
			demi_tour = 0;
		goto fin;
	}
	if (saut)
		pied_logique(j);						// saut en cours : coup de pied possible
	else
	{
		if (poing_logique(j))					// coup de poing (sub_2cb52), avant le reste
			goto fin;
		if (accroupi)
		{
			accroupi_logique(j);
			goto fin;
		}
		if (j & J_HAUT)							// haut : echelle ou saut
		{
			u8 t = arbre_tuile(T_HAUT);
			if ((t == 0xaf || t == 0xae) && arbre_echelle_test())
				goto fin;
			bruit(0x382);
			heros_img = H_SAUT;
			saut = montee = 1;
			pied = saut_avant = 0;
			s16 d = (j & J_DROITE) ? 1 : (j & J_GAUCHE) ? -1 : 0;
			if (d && d == direction)
				saut_avant = d;
		}
		else if (j & J_BAS)						// bas : echelle, sinon accroupi
		{
			u8 t = arbre_tuile(T_BAS);
			if (!((t == 0xa9 || t == 0xaa) && arbre_echelle_test()))
				accroupi_logique(j);
			goto fin;
		}
		else
		{
			s16 d = (j & J_DROITE) ? 1 : (j & J_GAUCHE) ? -1 : 0;
			if (!d)
			{
				heros_img = H_DEBOUT;
				anim_cpt = 1;
				goto fin;
			}
			if (d != direction)
			{
				demi_tour = 1;
				goto fin;
			}
			if (--anim_cpt <= 0)				// (l'original anime avant le test du mur)
			{
				anim_cpt = ANIM_TICKS;
				if (++heros_img > H_COURSE)
					heros_img = 1;
			}
			arbre_marche(d);
			goto fin;
		}
	}
	{											// saut (table $2dc8a)
		s8 v = saut_table[saut - 1];
		saut++;
		if (v == 0x32)
		{
			heros_y += 5;
			heros_img = H_DEBOUT;
			saut = montee = pied = 0;
			a_atterri = 1;
		}
		else
		{
			if (v == -1)
				montee = 0;
			heros_y -= v;
		}
		if (saut_avant)
			arbre_marche(saut_avant);
		if (!saut)
			saut_avant = 0;
	}
fin:
	arbre_points();
	arbre_chenilles();
	ennemis_logique();							// systeme B (sub_29544)
	creatures_logique();
	evt_63a();
	{											// defilement vertical : les creatures suivent ($37c2b, sub_2e58c)
		s16 yc = 25 * s_rang + s_sous;
		s16 d = a_ycam - yc;
		a_ycam = yc;
		if (d)
		{
			m_y = (m_y + d) & 0xff;
			m_y0 = (m_y0 + d) & 0xff;
		}
	}
	if (a_sortie || fin_partie)					// (sortie vers la plaine, fin de partie : ici, retour au depart)
		arbre_depart();
}



//======================================================================================================================
//	Logique de l'arbre-maison (zone 1), portee de beast-falcon (src/arbre.i, src/souterrain.i ; voir aussi
//	docs/analyse-chargement.md de beast-falcon, "L'arbre-maison") : marche contre les murs, demi-tour, saut, echelles
//	(approche, montee, descente, fin de montee automatique, sortie), chute, points de passage (couleurs des bandes).
//	Coups du heros, accroupi, coup recu, mort, coeur du compteur : ceux de la plaine (src/jeu.inl), dans l'ordre de
//	l'arbre de beast-falcon. Creatures (cle, potion), systeme B, chenilles, guerriers, gouttes, boule du griffon (objet 1,
//	projectiles), tuiles animees, teleporteur.
//	Pas encore : passages de zone, musique, priorite du heros (derriere le premier plan), sortie a gauche et fin de
//	partie (ici : retour au depart).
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
static const s16 ENERGIE_BONUS = DIFFICULTE == 2 ? 30 : DIFFICULTE == 1 ? 10 : 0;	// (difficulte : souter.cpp)
static s16 a_x, s_rang, s_sous, direction, heros_y, anim_cpt, energie = ENERGIE_MAX + ENERGIE_BONUS;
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
// jeux de couleurs (APAL, rangs des constantes A_* de beast-falcon) : zone 1 V S C R D E ; zone 2 Z ($5af9e), Z2E
// (entree $3beba), Z2R, Z2B, puis ceux des points de passage ; zone 3 ; eclair (blanc), apres la mort du gardien
enum { A_V, A_S, A_C, A_R, A_D, A_E, A_Z, A_Z2E, A_Z2R, A_Z2B, A_Z2_00, A_Z2_C8, A_Z2_D6, A_Z2_46, A_Z2_1C, A_Z2_F2,
	A_Z2_54, A_Z2_2A, A_Z2_38, A_Z3_BA, A_Z3_C8, A_Z3_D6, A_Z3_E4, A_Z3_90, A_Z3_F2, A_PUITS, A_BLANC, A_GARDE,
	A_K = -1 };
// 4e octet : priorite du heros (A_DEVANT, A_DERRIERE : pas encore rendue) ou limite des bandes 0 et 1 (lignes 75, 30)
enum { A_DEVANT = 1, A_DERRIERE, A_LIM75, A_LIM30 };
struct point_t { s16 base, rang; s8 g[4], d[4]; };
static const point_t arbre_table[] = {			// zone 1 (table $366f2)
	{ 0x649, 0, { A_V, A_V, A_V, 0 }, { A_S, A_S, A_S, A_DEVANT } },
	{ 0x650, 0xd, { A_S, A_S, A_S, A_DEVANT }, { A_K, A_C, A_K, 0 } },
	{ 0x744, 0xd, { A_K, A_C, A_K, 0 }, { A_S, A_S, A_S, A_DEVANT } },
	{ 0x6a7, 0x1e, { A_S, A_K, A_K, 0 }, { A_R, A_K, A_K, 0 } },
	{ 0x805, 0x1e, { A_R, A_D, A_K, 0 }, { A_S, A_S, A_S, A_DEVANT } },
	{ 0x648, 0x1e, { A_S, A_S, A_S, A_DEVANT }, { A_K, A_D, A_K, A_DERRIERE } },
	{ 0x69e, 0x1e, { A_K, A_D, A_K, A_DERRIERE }, { A_K, A_D, A_K, A_DERRIERE } },
	{ 0x7d6, 0x26, { A_K, A_D, A_K, A_DERRIERE }, { A_S, A_S, A_S, A_DEVANT } },
	{ 0x706, 0x26, { A_E, A_E, A_K, A_DERRIERE }, { A_S, A_D, A_K, A_DERRIERE } },
	{ 0x814, 0x2e, { A_K, A_D, A_K, A_DERRIERE }, { A_S, A_S, A_S, A_DEVANT } },
	{ 0x65a, 0x2e, { A_S, A_S, A_S, A_DEVANT }, { A_K, A_D, A_K, 0 } },
	{ -1, 0, { 0 }, { 0 } } };
static const point_t arbre_table2[] = {			// zone 2 (table $36776, routines $3733e-$374a6)
	{ 0x1ece, 0, { A_Z2_00, A_Z2_00, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1c5f, 0xc, { A_K, A_K, A_Z2_D6, 0 }, { A_K, A_K, A_Z2_C8, 0 } },
	{ 0x1cfe, 0xc, { A_K, A_K, A_Z2_C8, 0 }, { A_K, A_K, A_Z2R, 0 } },
	{ 0x1f26, 0xc, { A_K, A_Z2B, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1e0e, 6, { A_K, A_Z2_46, A_K, 0 }, { A_K, A_Z2B, A_K, 0 } },
	{ 0x1ee6, 6, { A_K, A_Z2B, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1fe6, 0x14, { A_Z2_F2, A_Z2_1C, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1d80, 0x14, { A_Z2_54, A_Z2_54, A_K, 0 }, { A_Z2_F2, A_Z2_1C, A_K, 0 } },
	{ 0x1c4d, 0x14, { A_Z, A_Z, A_Z, 0 }, { A_Z2_54, A_Z2_54, A_K, 0 } },
	{ 0x1cc4, 0, { A_Z2_2A, A_Z2_2A, A_K, 0 }, { A_Z2_00, A_Z2_00, A_K, 0 } },
	{ 0x1c9e, 0x1c, { A_Z, A_Z, A_Z, 0 }, { A_Z2_38, A_Z2_38, A_K, 0 } },
	{ 0x1f9d, 0x1c, { A_Z2_38, A_Z2_38, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ -1, 0, { 0 }, { 0 } } };
static const point_t arbre_table3[] = {			// zone 3 (loc_367be, routines $374bc-$375d4)
	{ 0x1f4e, 0x24, { A_Z3_BA, A_Z3_BA, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1def, 0x24, { A_Z, A_Z, A_Z, 0 }, { A_Z3_BA, A_Z3_BA, A_K, 0 } },
	{ 0x1c46, 0x33, { A_Z, A_Z, A_Z, 0 }, { A_Z3_C8, A_Z3_D6, A_K, 0 } },
	{ 0x1d96, 0x33, { A_Z3_C8, A_Z3_D6, A_K, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1e4f, 0x33, { A_Z, A_Z, A_Z, 0 }, { A_Z3_E4, A_Z3_E4, A_K, 0 } },
	{ 0x1fd1, 0x33, { A_Z3_E4, A_Z3_E4, A_K, 0 }, { A_Z3_90, A_Z3_90, A_K, 0 } },
	{ 0x2097, 0x33, { A_Z, A_Z, A_Z, 0 }, { A_Z, A_Z, A_Z, 0 } },
	{ 0x1c4f, 0x24, { A_Z, A_Z, A_Z, A_LIM75 }, { A_Z3_C8, A_Z3_F2, A_K, A_LIM30 } },
	{ -1, 0, { 0 }, { 0 } } };

// Zones (beast-falcon arbre_zone1-3) : 1 l'arbre ; 2 et 3 le souterrain du puits (sa carte et ses tuiles : jeu 1 du
// rendu, colonnes de l'arbre - 38, base + $1388, camera + 10000 ; la zone 3 garde la carte et la camera de la zone 2)
static s16 a_zone = 1, a_coldec, a_basedec, a_totem, heros_derriere;
static const s16 ARBRE_Z2_COLS = 38, ARBRE_Z2_BASE = 0x1388, ARBRE_Z2_CAM = 10000;

static inline s16 arbre_base() { return (a_x >> 1) + ARBRE_BASE0 + a_basedec; }

static u8 arbre_tuile(s16 off)					// tuile relative au pointeur de carte
{
	s16 c = ((a_x + 15) >> 5) - a_coldec;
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

static u16 alea;								// (graine de beast-falcon : 0 au depart)
// Tuiles animees (dessin des colonnes $2acd2, sub_3604a, sub_360a0 ; beast-falcon arbre_tuiles_anim), a chaque tick :
// la tuile $58 (flammes) montre les tuiles $58, $59, $5a, 8 ticks chacune ; en zone 1, la tuile $4f, au hasard, $4d,
// $4e, $4f ou $4e (table $36104) toutes les 6 ticks. L'original anime chaque tuile entree a l'ecran (5 emplacements
// $37ba8, chacun avec son compteur ; $4f : l'emplacement 0 seulement) ; ici, comme beast-falcon, toutes en meme temps.
// Le rendu (souter.cpp, tuiles_animees) change la carte et redessine les exemplaires visibles.
static s16 t4f_cpt = 1, t58_cpt = 1, t58_img;
static u8 t4f_img = 0x4f;
static u16 hasard()								// octet pseudo-aleatoire (beast-falcon hasard)
{
	alea = (u16)(alea * 25173u + 13849u);
	return alea >> 8;
}

static void tuiles_anim()
{
	if (!--t58_cpt)
	{
		t58_cpt = 8;
		if (++t58_img == 3)
			t58_img = 0;
	}
	if (a_zone == 1 && !--t4f_cpt)				// (zone 1)
	{
		t4f_cpt = 6;
		static const u8 t4f[] = { 0x4d, 0x4e, 0x4f, 0x4e };
		t4f_img = t4f[hasard() & 3];
	}
}

static u8 tuile_animee(u8 t)					// tuile montree a la place de t (s_remap de beast-falcon)
{
	return t == 0x58 ? (u8)(0x58 + t58_img) : t == 0x4f ? t4f_img : t;
}

static void eb_vider();							// (systeme B : plus loin)
static bool chenille_bloque();					// (chenilles : plus loin)
static void chenilles_vider();
static bool guerrier_bloque(s16 sens);
static void guerriers_vider();
static void gouttes_vider();
static void statue_poser(bool poser);			// (zones : plus loin)
static void arbre_zone1();
static void arbre_zone2();
static void arbre_zone3();
static s16 b_etat, p_actif, arme, boule_brisee, arme_img, arme_cpt;
static s16 t_phase, t_cpt, t_bord;				// teleporteur : phase (0, 1 fermeture, 2 ouverture) ; lignes cachees
static s16 p_droite, p_x, p_y, pj_cpt, pj_img;	// projectile de l'objet 1 (plus loin)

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
	BANDES_Y[0] = Y_DECOR + 75;
	heros_derriere = 0;
	if (a_totem)								// (partie precedente : la statue retiree de la carte du puits)
	{
		zone_tuiles(1);
		statue_poser(false);
	}
	a_totem = 0;
	arbre_zone1();
#ifdef ARBRE_ZONE								// (test : -DARBRE_ZONE=2 ou 3, ARBRE_X en coordonnees de l'arbre)
	if (ARBRE_ZONE == 2)
		arbre_zone2();
	else
		arbre_zone3();
	a_totem = 1;
	a_bandes[0] = a_bandes[1] = a_bandes[2] = A_Z;	// couleurs $5af9e partout (sub_37178)
#endif
	a_sortie = false;
	a_ticks = 0;
	pied = poing = poing_tests = accroupi = 0;
	invuln = flash = mort = cri_mort = heros_ligne0 = 0;
	heros_haut = SO_HEROS_H;
	energie = ENERGIE_MAX + ENERGIE_BONUS;
	fin_partie = false;
	m_actif = cle = potion = eb0_etape = 0;
	eb_vider();
	chenilles_vider();
	guerriers_vider();
	gouttes_vider();
	b_etat = p_actif = t_phase = t_bord = 0;
#ifdef ARBRE_ARME1								// (test : objet 1 en main, celui de la boule du griffon)
	arme = boule_brisee = 1;
#else
	arme = boule_brisee = 0;
#endif
	arme_img = 0;
	arme_cpt = 1;
	alea = 0;
	t4f_cpt = t58_cpt = 1;
	t58_img = 0;
	t4f_img = 0x4f;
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
		energie = ENERGIE_MAX + ENERGIE_BONUS;	// (plafond de la difficulte : energie_plafond de beast-falcon)
		monstre_apparait(cr_fiches() + CF_TAILLE * SO_CR_POTION_MSG);
	}
}

static s16 gouttes;								// gouttes en cours ($37c08) : la creature n'avance ni ne s'affiche
static void monstre_logique()					// loc_35412
{
	if (!m_actif || gouttes)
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

static inline s16 arbre_camera() { return a_x + 468 + (a_zone >= 2 ? ARBRE_Z2_CAM : 0); }	// $382d4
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

struct guer_t { s16 actif, x, img, anim, att, cool, dur, seq, pousse, touche, tidx, h, d; };
static const s16 GUER_H = 57, GUER_Y = 93;
static guer_t ens_a, ens_b, ensg_a, ensg_b;

static void proj_guerrier(guer_t &g)			// (sub_35b16)
{
	if (!g.actif || g.touche)
		return;
	s16 d = arbre_camera() - 2 * (0x86 - p_x) - g.x;
	if (d > 0xa || d < 0)
		return;
	g.touche = 1;
	g.tidx = 0;
	bruit(0x306);
}

static bool guerrier_bloque(s16 sens)
{
	s16 cam = arbre_camera();
	if (sens > 0)
		return (ens_a.actif && ens_a.x - cam <= 0x16) || (ens_b.actif && ens_b.x - cam <= 0x16);
	return (ensg_a.actif && cam - ensg_a.x <= 0x1c) || (ensg_b.actif && cam - ensg_b.x <= 0x1c);
}

static void guerriers_vider()
{
	ens_a.actif = ens_b.actif = ensg_a.actif = ensg_b.actif = 0;
	ens_a.x = ens_b.x = ensg_a.x = ensg_b.x = 0;
	ens_a.d = ens_b.d = ensg_a.d = ensg_b.d = -1;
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
	{
		guer_t *g;								// ($2d548) ensuite les guerriers : A a d <= $1c, B (actif) a d <= $26
		if (ens_a.actif && ens_a.x - cam <= 0x1c)
			g = &ens_a;
		else if (ens_b.actif && ens_b.x - cam <= 0x26)
			g = &ens_b;
		else
			return;
		if (g->touche)
			return;
		g->touche = 1;
		g->tidx = 0;
		bruit(0x385);
		return;
	}
	if (c->touche)
		return;
	c->touche = 1;
	c->tidx = 0;
	bruit(0x385);
}

// retraits, a chaque tick (loc_31dfe-$31e6a, $31f0c ; beast-falcon arbre_retraits) : l'objet en main est perdu aux bases
// $87e rangee $32, $83c rangee $2e et $730 rangee $16 de l'arbre ($382ea = 0) ; (zone 3 : la creature des fiches 4-5 a
// la base $1ff6 rangee $1e, le message de la potion a la base $1ffc : avec les creatures de la zone 3)
static void arbre_retraits()
{
	static const s16 armes[][2] = { { 0x87e, 0x32 }, { 0x83c, 0x2e }, { 0x730, 0x16 } };
	s16 b = arbre_base();
	for (s16 k = 0; k < 3; k++)
		if (b == armes[k][0] && s_rang == armes[k][1])
		{
			arme = 0;
			break;
		}
}

// --- teleporteur (sub_31500) : a la base $856 rangee $26 (pas sur une echelle), son $30b ; l'ecran se referme de 4
// lignes par tick en haut et en bas (DIWSTRT $2c -> $84, 23 ticks) ; l'image commence au haut de la fenetre, elle
// descend donc avec lui (et le heros aussi : il reste a sa place dans le decor) ; le heros passe a la base $85e rangee
// $11 (camera $694), devant le premier plan ($37b46 = $24) ; l'ecran se rouvre (24 ticks). Le jeu est arrete pendant
// ce temps (boucles de sub_31500). Rendu : t_bord lignes noires en haut et en bas, image decalee (preparer_liste).
static const s16 TELE_BASE = 0x856, TELE_RANG = 0x26, TELE_DEST_X = 2 * (0x85e - ARBRE_BASE0), TELE_DEST_RANG = 0x11;
static const s16 TELE_FERME = 23, TELE_OUVRE = 24;

static void arbre_tele()
{
	if (t_phase == 1)
	{
		t_bord = 4 * t_cpt++;					// fermeture : 0, 4, ... 88 lignes
		if (t_cpt != TELE_FERME)
			return;
		a_x = TELE_DEST_X;						// arrivee ($31596)
		s_rang = TELE_DEST_RANG;
		s_sous = 0;
		a_ycam = 25 * s_rang;
		t_phase = 2;
		t_cpt = 0;
		return;
	}
	t_bord = 4 * (TELE_OUVRE - 1 - t_cpt++);	// ouverture : 92, 88, ... 0 lignes
	if (t_cpt == TELE_OUVRE)
		t_phase = t_bord = 0;
}

// --- boule du griffon (piege de sprites 6-7, $37d2a ; sub_2c4fc, VBL loc_358ca / loc_3598c ; beast-falcon arbre_boule) :
// a la base $707 rangee $26, tant qu'elle n'est pas brisee ($382e8) : regard a gauche, elle apparait (x HSTART $3e, y
// $92, dans la main $46 ticks) ; regard a droite, elle disparait. Elle monte et redescend dans la main (table $2c4ce :
// y - v par tick ; 20 : y + 7 ; 50 : de nouveau dans la main $46 ticks). Coup de poing debout vers la gauche ($2d344,
// boule_coup) dans la main a moins de 22 px : choc (son $306, images 1-4, 3 ticks chacune) ; au 8e : bris (son $308,
// couleurs du feu, images 5-8, 8 ticks chacune), puis l'objet 1 est en main ($382ea = 1), $382e8, morceau 2.
static const s16 B_REPOS = 0x46;
static const s8 b_rebond[] = { 7,7,7,6,6,6,5,5,5,4,4,4,3,3,2,2,2,1,1,0,1,0,0,-1,0,-1,-1,-2,-2,-2,	// ($2c4ce)
	-3,-3,-4,-4,-4,-5,-5,-5,-6,-6,-6,-7,20,-7,50 };
static s16 b_repos, b_cpt, b_coups, b_choc, b_choc_cpt, b_img, b_wx, b_y;

static void arbre_boule()
{
	if (arbre_base() == 0x707 && s_rang == 0x26 && !boule_brisee)	// apparition (sub_2c4fc)
	{
		if (direction >= 0)
			b_etat = 0;							// regard a droite : plus de boule
		else if (!b_etat)
		{
			b_etat = 1;
			b_repos = 1;
			b_coups = 8;
			b_cpt = B_REPOS;
			b_img = 0;
			b_choc = 0;
			b_y = 0x92;
			b_wx = arbre_camera() + 2 * 0x1f;
		}
	}
	if (!b_etat)
		return;
	if (b_etat == 2)							// bris (loc_3598c)
	{
		if (--b_cpt)
			return;
		b_cpt = 8;
		if (++b_img != 9)
			return;
		b_etat = 0;								// objet 1 en main ($359b2)
		arme = 1;
		arme_img = 0;
		arme_cpt = 1;
		boule_brisee = 1;						// (musique 2 : pas encore)
		return;
	}
	if (!b_repos)								// rebond (loc_358ca)
	{
		s16 v = b_rebond[b_cpt++];
		if (v == 20)
			b_y += 7;
		else if (v == 50)
		{
			b_cpt = B_REPOS;
			b_repos = 1;
		}
		else
			b_y -= v;
	}
	else if (!--b_cpt)							// dans la main
		b_repos = 0;
	if (!b_choc)								// animation du choc ($35952)
		return;
	if (--b_choc_cpt)
		return;
	b_choc_cpt = 3;
	if (++b_img == 5)
	{
		b_img = 0;
		b_choc = 0;
	}
}

// coup de poing debout vers la gauche ($2d344) : si elle est la, rien d'autre n'est touche (retour vrai) ; dans la main,
// a moins de 22 px a gauche du heros : choc ou bris
static bool boule_coup()
{
	if (b_etat != 1)
		return false;
	u16 d0 = (u16)(b_wx - arbre_camera()) >> 1;	// ($382ce - $37b16, octets) <= $b
	u8 d2 = (u8)((SO_HEROS_X + 128) / 2 - d0);
	if (d2 > 0xb || !b_repos)
		return true;
	poing_tests = 0;
	if (!--b_coups)
	{
		b_etat = 2;								// bris
		bruit(0x308);
		b_cpt = 8;
		b_img = 5;
		b_choc = 0;
	}
	else
	{
		bruit(0x306);							// choc
		b_choc = 1;
		b_choc_cpt = 3;
		b_img = 1;
	}
	return true;
}

// objet 1 en main, a chaque tick ($33d3c) : bras tendu (images POING, PBAS), image suivante de l'animation du poing
// tous les 6 ticks (4 images, table $33f6c) ; sinon le compteur est a 1
static void arme_logique()
{
	if (arme != 1)
		return;
	if (heros_img != H_POING && heros_img != H_PBAS)
	{
		arme_cpt = 1;
		return;
	}
	if (--arme_cpt)
		return;
	arme_cpt = 6;
	if (++arme_img == 4)
		arme_img = 0;
}

// projectile de l'objet 1 ($37e6e) : au retour du bras d'un coup de poing (debout ou accroupi, $2d8ce / $2d99e ->
// $2d910), objet 1 en main, s'il n'y en a pas deja un : son $304 ; x HSTART/2 $80 vers la gauche, $8c vers la droite
// (coordonnees d'ecran), y $90 (accroupi $9c). A chaque tick (loc_35a5a) : image suivante tous les 5 ticks (2 images),
// x + / - 3 ; vers la droite : disparait a x >= $dc (le monstre de la zone 2 : pas encore) ; vers la gauche : les
// guerriers venant de la gauche a moins de $a s'enfoncent (son $306, sub_35b16), disparait a x <= $32.
static void proj_lance()
{
	if (arme != 1 || p_actif)
		return;
	poing_tests = 0;
	bruit(0x304);
	p_actif = 1;
	pj_cpt = 5;
	pj_img = 0;
	p_droite = direction >= 0;
	p_x = p_droite ? 0x8c : 0x80;
	p_y = poing_bas ? 0x9c : 0x90;
}

struct guer_t;
static void proj_guerrier(guer_t &g);

static void arbre_proj()
{
	if (!p_actif)
		return;
	if (!--pj_cpt)
	{
		pj_cpt = 5;
		pj_img ^= 1;
	}
	if (p_droite)
	{
		p_x += 3;								// vers la droite
		if (p_x >= 0xdc)
			p_actif = 0;
		return;
	}
	p_x -= 3;									// vers la gauche
	proj_guerrier(ensg_a);
	proj_guerrier(ensg_b);
	if (p_x <= 0x32)
		p_actif = 0;
}

// --- gouttes de l'arbre (sub_2a0c8, VBL $35338, sub_35372 ; beast-falcon arbre_gouttes) : rangee $2e, base de $730 a
// $815, hors de l'echelle. Deux gouttes ($37c0a, $37c0e : mot actif, octets x HSTART/2 et y VSTART) en sprites 6-7 :
// tant qu'elles sont la, la creature n'avance ni ne s'affiche. Apparition : x pseudo-aleatoire, y $3c ; heros derriere
// le premier plan (ici : pas encore). Avant d'apparaitre, une goutte attend : le compteur est le mot qui suit son
// emplacement dans l'original (pour la 1re : le mot actif de la 2e ; pour la 2e : celui de la creature, $37c12), mis a
// un octet pseudo-aleatoire par l'apparition precedente : effets croises gardes. Chute de 2 lignes par tick (meme une
// goutte inactive : jusqu'a y >= $f4, ou l'emplacement est efface) ; x suit le defilement ; contact : x de $82 a $8e et
// y de y heros - $1e a y heros + $32 (octets ; coup recu, la goutte continue).
struct goutte_t { u16 w; u8 x, y; };
static goutte_t gt1, gt2;
static u16 g_m;									// attente de la 2e (mot $37c12 hors creature)
static s16 g_base;								// base au tick precedent

static void gouttes_vider()
{
	gouttes = 0;
	gt1 = gt2 = goutte_t();
	g_m = 0;
}

static void goutte_tombe(goutte_t &g)			// (sub_35372)
{
	g.y += 2;
	if (g.y >= 0xf4)
	{
		g = goutte_t();
		return;
	}
	if (g.x < 0x82 || g.x > 0x8e)
		return;
	u8 h = (u8)((u8)heros_y - 0x1e);			// (octets, comme l'original : $382cf)
	if (g.y < h || g.y > (u8)(h + 0x50))
		return;
	frapper_heros();
}

static void arbre_gouttes()
{
	s16 base = arbre_base();
	u8 d = (u8)(base - g_base);
	g_base = base;
	if (gouttes)
	{
		gt1.x -= d;								// (sub_2f840 / loc_2f010 : x suit le heros)
		gt2.x -= d;
	}
	if (!a_echelle && s_rang == 0x2e && base >= 0x730 && base <= 0x815)	// apparition (sub_2a0c8)
	{
		goutte_t *g = 0;
		if (gt1.w == 1)
		{
			if (gt2.w != 1)
			{
				gouttes = 1;					// 2e goutte : attente = mot de la creature ($37c12)
				if (m_actif)
				{
					m_actif = 0;				// (1 -> 0 : la creature disparait)
					g_m = 0;
				}
				else if (g_m)
					g_m--;
				else
				{
					g_m = hasard();
					g = &gt2;
				}
			}
		}
		else
		{
			gouttes = 1;						// 1re goutte : attente = mot actif de la 2e
			if (gt2.w)
				gt2.w--;
			else
			{
				gt2.w = (gt2.w & 0xff00) | (u8)hasard();
				g = &gt1;
			}
		}
		if (g)
		{
			u16 x = hasard();					// x ($2a138)
			if (x >= 0xb4)
				x -= 0x38;
			else if (x <= 0x5a)
				x += 0x64;
			g->w = 1;
			g->x = (u8)x;
			g->y = 0x3c;
		}
	}
	if (!gouttes)								// chute (VBL $3535a)
		return;
	goutte_tombe(gt1);
	goutte_tombe(gt2);
	if (!gt1.w && !gt2.w)
		gouttes = 0;
}

// --- guerriers a tete de cochon (sub_2b2fc a droite, sub_2b7ec a gauche ; beast-falcon arbre_guerriers, ----------
// arbre_guerriersg) : tables (rangee, base min, base max, x limite, distance d'attaque, distance de coup) ; a la
// rangee, en passant base min - $50 ou base max + $50 : les deux disparaissent ; entre les deux : apparition (base min
// < base <= base max) a camera + $b0 + hasard (0-63) si l'autre est a moins de $80 (a droite), a camera - $b0 - (0-15)
// sauf si l'autre est a plus de $64 (a gauche) ; ils avancent de 1 par tick (image tous les 7 ticks) jusqu'a la limite,
// $30 d'ecart ; a portee : attaque (images 8, 4, 16 ticks, son $388, coup a la poussee si a la distance de coup),
// $32 ticks de repos. Touches par un coup : ils s'enfoncent (table $2b2b8). Images de 64 px collees dans le premier
// plan (ici : dessinees par-dessus), lignes 93-149 : x ecran 113 + d (a droite), 144 - d (a gauche).
static const u8 guer_enfonce[] = { 1,1,2,2,3,3,4,4,5,5,6,6,7,0 };			// ($2b2b8)
static const s16 guer_marche[] = { 0, 1, 2, 1 };							// ($2b2d4)
static const s16 guer_attaque[] = { 4, 8, 0, 3, 4, 0, 5, 16, 0 };			// ($2b2e4 : image, ticks)
static const s16 guerrier_table[3][6] = { { 0x1e, 0x6a3, 0x7c0, 0x326, 0x2c, 0x30 },	// ($32476)
	{ 0x2e, 0x6b0, 0x7c0, 0x330, 0x2c, 0x30 }, { 0xc, 0x1cca, 0x1ec9, 0x2f80, 0x2e, 0x30 } };
static const s16 guerg_table[4][6] = { { 0x26, 0x748, 0x7a0, 0x4e4, 0x34, 0x38 },		// ($32542)
	{ 0x2e, 0x69a, 0x7e0, 0x552, 0x34, 0x38 }, { 0xc, 0x1cca, 0x1ea0, 0x32e0, 0x36, 0x38 },
	{ 6, 0x1e50, 0x1e97, 0x32e0, 0x38, 0x38 } };

static void guerrier_init(guer_t &g)
{
	g.actif = 1;
	g.img = 0;
	g.anim = 7;
	g.dur = 4;
	g.cool = 1;
	g.att = g.seq = g.pousse = g.touche = 0;
	g.h = GUER_H;
}

// commun aux deux sens : d = distance au heros (x - camera a droite, camera - x a gauche) ; sens = -1 (avance a gauche,
// venant de droite) ou 1 ; t = l'entree de la table
static void guerrier_tick(guer_t &g, guer_t &autre, const s16 *t, s16 sens)
{
	s16 cam = arbre_camera();
	if (g.touche)								// touche : il s'enfonce ($2b50c)
	{
		u8 v = guer_enfonce[g.tidx++];
		if (!v)
		{
			g.actif = 0;
			g.x = 0;
			return;
		}
		g.h -= v;
	}
	else if (!g.att && (sens < 0 ? g.x - cam : cam - g.x) <= t[4])	// a portee ($2b4f2)
	{
		if (g.cool)
			g.cool--;
		else
		{
			g.att = 1;							// debut de l'attaque ($2b3c4)
			g.dur = 8;
			g.seq = 0x10;
			g.img = 3;
			goto attaque;
		}
	}
	else if (!g.att)
	{
		if (sens < 0 ? t[3] >= g.x : t[3] <= g.x)	// a la limite : debout
			g.img = 0;
		else
		{
			s16 e = sens < 0 ? g.x - autre.x : autre.x - g.x;	// derriere l'autre : debout ($2b534)
			if (autre.actif == 1 && e <= 0x30 && e >= 0)
			{
				g.seq = 0;
				g.img = 0;
			}
			else
			{
				g.x += sens;					// ($2b598)
				if (!--g.anim)
				{
					g.anim = 7;
					g.seq += 4;
					if (g.seq == 0x10)
						g.seq = 0;
					g.img = guer_marche[g.seq >> 2];
				}
			}
		}
	}
	else
	{
attaque:										// ($2b3de)
		if (!--g.dur)
		{
			if (g.seq == 0x22)
			{
				g.img = 0;						// fin de l'attaque : repos ($32 ticks)
				g.anim = 1;
				g.pousse = 0;
				g.seq = 0;
				g.cool = 0x32;
				g.att = 0;
			}
			else
			{
				g.seq += 6;						// image suivante de l'attaque (table $2b2d4)
				const s16 *a = guer_attaque + (g.seq - 0x16) / 2;
				g.img = a[0];
				g.dur = a[1];
				if (g.seq == 0x22)
				{
					g.pousse = 1;				// poussee : coup si le heros est a portee ($2b436)
					if ((sens < 0 ? g.x - cam : cam - g.x) <= t[5])
						frapper_heros();
				}
				else if (g.img == 3 && g.dur == 4)
					bruit(0x388);
			}
		}
	}
	s16 d = sens < 0 ? g.x - cam : cam - g.x;	// ($2b5c8)
	if (d < 0xb0)
		g.d = d;
}

static void arbre_guerrier(guer_t &g, guer_t &autre, const s16 *t)	// venant de droite (sub_2b2fc)
{
	if (g.actif != 1)
	{
		s16 b = arbre_base();					// apparition : base min < base <= base max ($2b398)
		if (b <= t[1] || b > t[2])
			return;
		s16 cam = arbre_camera();				// si l'autre est a moins de $80 ($2b456)
		if (autre.x - cam > 0x80)
			return;
		g.x = cam + 0xb0 + (hasard() & 0x3f);
		guerrier_init(g);
	}
	guerrier_tick(g, autre, t, -1);
}

static void arbre_guerrierg(guer_t &g, guer_t &autre, const s16 *t)	// venant de gauche (sub_2b7ec)
{
	if (g.actif != 1)
	{
		s16 b = arbre_base();					// apparition ($2b888)
		if (b <= t[1] || b > t[2])
			return;
		if (autre.x && arbre_camera() - autre.x > 0x64)	// l'autre a plus de $64 : on attend ($2b946)
			return;
		s16 r = hasard() & 15;
		g.x = arbre_camera() - 0xb0 - r;
		guerrier_init(g);
	}
	guerrier_tick(g, autre, t, 1);
}

static void guerriers_logique(guer_t &a, guer_t &b, const s16 (*table)[6], s16 n, bool gauche)
{
	a.d = b.d = -1;
	if (a_echelle || a_chute)
		return;
	s16 base = arbre_base();
	for (s16 k = 0; k < n; k++)
	{
		const s16 *t = table[k];
		if (t[0] != s_rang)
			continue;
		if (base < t[1] - 0x50 || base > t[2] + 0x50)
			continue;
		if (base == t[1] - 0x50 || base == t[2] + 0x50)	// ($32468)
		{
			a.actif = b.actif = 0;
			a.x = b.x = 0;
			return;
		}
		if (gauche)
		{
			arbre_guerrierg(a, b, t);
			arbre_guerrierg(b, a, t);
		}
		else
		{
			arbre_guerrier(a, b, t);
			arbre_guerrier(b, a, t);
		}
		return;
	}
}

// coups sur les guerriers (Z = touche : le coup s'arrete) : debout vers la droite ($2cdda) : A a d <= $1c, sinon B
// a d <= $1c (B actif hors de portee ou deja touche : le coup s'arrete) ; vers la gauche, debout ou accroupi ($2d2d6,
// $2d70a) : A a d <= $24, sinon B
static bool guerrier_touche(guer_t &g)
{
	if (g.touche)
		return true;
	g.touche = 1;
	g.tidx = 0;
	poing_tests = 0;
	bruit(0x385);
	return true;
}

static bool arbre_poing_guerrier()
{
	s16 cam = arbre_camera();
	if (ens_a.actif == 1 && ens_a.x - cam <= 0x1c)
		return guerrier_touche(ens_a);
	if (ens_b.actif != 1)
		return false;
	if (ens_b.x - cam > 0x1c)
		return true;
	return guerrier_touche(ens_b);
}

static bool arbre_poing_guerrierg()
{
	s16 cam = arbre_camera();
	if (ensg_a.actif && cam - ensg_a.x <= 0x24)
		return guerrier_touche(ensg_a);
	if (!ensg_b.actif)
		return false;
	if (cam - ensg_b.x > 0x24)
		return true;
	return guerrier_touche(ensg_b);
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
	s16 d4 = 0x87 - 0x15, d5 = 0x8d - 0x15;
	if (poing_bas)
	{
		coup_k = 0x1b;
		d4 = 0x95 - 0x15;
		d5 = 0x9b - 0x15;
	}
	if (direction < 0)							// vers la gauche, debout ou accroupi : guerriers venant de la gauche
	{
		if (arbre_poing_guerrierg())
			return;
		if (!poing_bas && boule_coup())			// debout : la boule du griffon ($2d344)
			return;
		// (zone 2 : levier, monstre : pas encore)
	}
	else if (!poing_bas && arbre_poing_guerrier())	// debout vers la droite : guerriers
		return;
	poing_touche(d4, d5);
	if (poing_bas)
		arbre_poing_chenille();					// (arbre : le coup accroupi touche les chenilles, puis les guerriers)
}

// coup de poing (sub_2cb52...) : vrai si un coup est en cours (ni saut ni marche ce tick)
static bool poing_logique(u8 j)
{
	s16 d1 = poing;
	if (!d1)
	{
		if (!(j & J_FEU))
			return false;
		if (p_actif)							// projectile en vol : pas de coup ($2cb8c)
			return false;
		if (accroupi && accroupi != ACC_BAS)
			return false;
		poing_bas = accroupi;
		poing = POING_SORTIE;
		if (arme != 1)							// (objet 1 : pas de son a l'elan, $2cd7e)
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
		proj_lance();							// objet 1 : projectile au retour du bras ($2d910)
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
		if (guerrier_bloque(1) || chenille_bloque())	// contre un guerrier ($2f620), une chenille ($2f762)
			return;
		a_x += 2;
		if (++s_fond_p == 320)					// le fond suit a mi-vitesse
			s_fond_p = 0;
		return;
	}
	if (guerrier_bloque(-1))					// contre un guerrier venant de la gauche, a d <= $1c ($2ee20)
		return;
	if (arbre_base() == 0x6a4 && s_rang == 0x26)	// le griffon ($2ee64 : sous terre, base $6a4, rangee $26 ; absent de
		return;									//  beast-falcon)
	if (arbre_base() == 0x1c2f && !s_rang)		// (sous terre, base $1c2f rangee 0 : arret, $2ee78 ; absent de
		return;									//  beast-falcon)
	u8 t = arbre_tuile(T_GAUCHE);
	if (t == 0xb2 || t == 0xb3)
		return;
	if (a_zone == 2 && t == 0x89)				// zone 2 : la statue arrete aussi ($2eeba)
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

// 4 octets : jeu de couleurs des bandes 0-2 (-1 : inchange) ; priorite du heros, ou limite des bandes 0 et 1
static void arbre_couleurs(const s8 *c)
{
	for (s16 k = 0; k < 3; k++)
		if (c[k] >= 0)
			a_bandes[k] = c[k];
	if (c[3] == A_LIM75 || c[3] == A_LIM30)
		BANDES_Y[0] = Y_DECOR + (c[3] == A_LIM75 ? 75 : 30);
	else if (c[3])
		heros_derriere = c[3] == A_DERRIERE;
}

// carte et tuiles de la zone ($382e0) ; 2 et 3 : celles du puits
static void arbre_zone1()
{
	a_zone = 1;
	a_coldec = a_basedec = 0;
	zone_tuiles(0);
}

static void arbre_zone2()
{
	a_zone = 2;
	a_coldec = ARBRE_Z2_COLS;
	a_basedec = ARBRE_Z2_BASE;
	zone_tuiles(1);
}

static void arbre_zone3()						// ($30fea)
{
	arbre_zone2();								// (mon_coups = 0 : le monstre, pas encore)
	a_zone = 3;
}

// statue de la zone 2 (tuiles $80-$89), colonnes 5-6, rangees 13-17 ($382ec) ; posee a la premiere entree
static u8 statue_orig[10];
static void statue_poser(bool poser)
{
	for (s16 k = 0; k < 5; k++)
		for (s16 c = 0; c < 2; c++)
		{
			s16 i = (5 + c) * SO_RANGEES + 13 + k;
			if (poser)
				statue_orig[5 * c + k] = carte[i];
			carte_ecrire(i, poser ? (u8)(0x80 + 5 * c + k) : statue_orig[5 * c + k]);
		}
}

// vers la zone 2 (loc_31086) : premiere fois, statue, monstre (pas encore), morceau 3, couleurs $3beba (bandes 0-1) ;
// sinon couleurs $3bee4 / $3bf0e ; heros devant le premier plan
static void arbre_vers_zone2()
{
	arbre_zone2();
	heros_img = 0;
	heros_derriere = 0;
	static const s8 c1[4] = { A_Z2E, A_Z2E, A_K, 0 }, c2[4] = { A_Z2R, A_Z2B, A_K, 0 };
	if (a_totem)
		return arbre_couleurs(c2);
	a_totem = 1;
	statue_poser(true);
	arbre_couleurs(c1);
}

static void arbre_vers_zone1()					// (loc_30f2c) : couleurs $42398 partout, heros devant
{
	arbre_zone1();
	heros_img = 0;
	static const s8 c[4] = { A_S, A_S, A_S, A_DEVANT };
	arbre_couleurs(c);
}

static const s16 ARBRE_ZONE2_BASE = 0x8ce, ARBRE_ZONE2_RETOUR = 0x1be6, ARBRE_ZONE2_RANG = 0xc;
static const s16 ARBRE_ZONE3_RANG = 0x1c, ARBRE_ZONE3_BASE = 0x1fd6, ARBRE_ZONE3_RETOUR = 0x1fb6;

static void arbre_passages()					// passages entre les zones (loc_31d8e, loc_31dc6 ; loc_30fb0, loc_3105e)
{
	s16 b = arbre_base();
	if (s_rang == ARBRE_ZONE2_RANG)
	{
		if (b == ARBRE_ZONE2_BASE && a_zone != 2)
			arbre_vers_zone2();
		else if (b == ARBRE_ZONE2_RETOUR && a_zone != 1)
			arbre_vers_zone1();
	}
	else if (s_rang == ARBRE_ZONE3_RANG)
	{
		if (b == ARBRE_ZONE3_BASE && a_zone != 3)
		{
			arbre_zone3();
			heros_img = 0;
		}
		else if (b == ARBRE_ZONE3_RETOUR && a_zone != 2)
		{
			arbre_zone2();
			heros_img = 0;
		}
	}
}

static void arbre_points()						// points de passage (sub_3664a) : couleurs des bandes
{
	s16 b = arbre_base();
	for (const point_t *p = a_zone == 2 ? arbre_table2 : a_zone == 3 ? arbre_table3 : arbre_table; p->base >= 0; p++)
		if (p->base == b && p->rang == s_rang)
		{
			arbre_couleurs(direction < 0 ? p->g : p->d);
			return;
		}
	// (musique : pas encore)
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
#if ARBRE_SCRIPT == 11 || ARBRE_SCRIPT == 13
// guerriers venant de droite (depart -DARBRE_X=320 -DARBRE_RANG=30, couloir des guerriers) : a droite, puis coups de
// poing et pas a droite en alternance ; 13 : le meme depuis -DARBRE_X=164 -DARBRE_RANG=46 (gouttes)
static const u16 arbre_script[] = { 30, 0, 60, J_DROITE, 150, 0, 160, J_FEU, 170, 0, 180, J_DROITE, 200, J_FEU, 210, 0, 220, J_DROITE, 240, J_FEU, 250, 0, 260, J_DROITE, 280, J_FEU, 290, 0, 300, J_DROITE, 320, J_FEU, 330, 0, 340, J_DROITE, 360, J_FEU, 370, 0, 380, J_DROITE, 400, J_FEU, 410, 0, 420, J_DROITE, 440, J_FEU, 450, 0, 460, J_DROITE, 480, J_FEU, 490, 0, 500, J_DROITE, 520, J_FEU, 530, 0, 540, J_DROITE, 560, J_FEU, 570, 0, 580, J_DROITE, 600, J_FEU, 610, 0, 620, J_DROITE, 640, J_FEU, 650, 0, 660, J_DROITE, 680, J_FEU, 690, 0, 700, J_DROITE, 720, J_FEU, 730, 0, 740, J_DROITE, 760, J_FEU, 770, 0, 780, J_DROITE, 800, J_FEU, 810, 0, 820, J_DROITE, 840, J_FEU, 850, 0, 860, J_DROITE, 880, J_FEU, 890, 0, 900, J_DROITE, 920, J_FEU, 930, 0, 940, J_DROITE, 960, J_FEU, 970, 0, 980, J_DROITE, 1100, 0, 0 };
#endif
#if ARBRE_SCRIPT == 12
// guerriers venant de gauche (depart -DARBRE_X=800 -DARBRE_RANG=38, entre le teleporteur et la boule du griffon) :
// pas a gauche et coups de poing en alternance, puis coups de poing
static const u16 arbre_script[] = { 30, 0, 100, J_GAUCHE, 110, J_FEU, 120, 0, 130, J_GAUCHE, 140, J_FEU, 150, 0, 160, J_GAUCHE, 170, J_FEU, 180, 0, 190, J_GAUCHE, 200, J_FEU, 210, 0, 220, J_GAUCHE, 230, J_FEU, 240, 0, 250, J_GAUCHE, 260, J_FEU, 270, 0, 280, J_GAUCHE, 290, J_FEU, 300, 0, 310, J_GAUCHE, 320, J_FEU, 330, 0, 340, J_GAUCHE, 350, J_FEU, 360, 0, 370, J_GAUCHE, 380, J_FEU, 390, 0, 400, J_GAUCHE, 410, J_FEU, 420, 0, 430, J_GAUCHE, 440, J_FEU, 450, 0, 460, J_GAUCHE, 470, J_FEU, 480, 0, 490, J_GAUCHE, 500, J_FEU, 510, 0, 520, 0, 530, J_FEU, 540, 0, 550, 0, 560, J_FEU, 570, 0, 580, 0, 590, J_FEU, 600, 0, 610, 0, 620, J_FEU, 630, 0, 640, 0, 650, J_FEU, 660, 0, 670, 0, 680, J_FEU, 690, 0, 700, 0, 710, J_FEU, 720, 0, 730, 0, 740, J_FEU, 750, 0, 760, 0, 770, J_FEU, 780, 0, 790, 0, 800, J_FEU, 810, 0, 820, 0, 830, J_FEU, 840, 0, 850, 0, 860, J_FEU, 870, 0, 880, 0, 890, J_FEU, 900, 0, 910, 0, 920, J_FEU, 930, 0, 940, 0, 950, J_FEU, 960, 0, 970, 0, 980, J_FEU, 990, 0, 0 };
#endif
#if ARBRE_SCRIPT == 14
// boule du griffon (depart -DARBRE_X=552 -DARBRE_RANG=38) : a gauche jusqu'a elle, puis coups de poing (8 ticks sur
// 24) jusqu'au bris, puis projectiles (script 15 de beast-falcon)
static const u16 arbre_script[] = { 30, 0, 140, J_GAUCHE, 160, 0, 168, J_FEU, 184, 0, 192, J_FEU, 208, 0, 216, J_FEU, 232, 0, 240, J_FEU, 256, 0, 264, J_FEU, 280, 0, 288, J_FEU, 304, 0, 312, J_FEU, 328, 0, 336, J_FEU, 352, 0, 360, J_FEU, 376, 0, 384, J_FEU, 400, 0, 408, J_FEU, 424, 0, 432, J_FEU, 448, 0, 456, J_FEU, 472, 0, 480, J_FEU, 496, 0, 504, J_FEU, 520, 0, 528, J_FEU, 544, 0, 552, J_FEU, 568, 0, 576, J_FEU, 592, 0, 600, J_FEU, 616, 0, 624, J_FEU, 640, 0, 648, J_FEU, 664, 0, 672, J_FEU, 688, 0, 696, J_FEU, 712, 0, 720, J_FEU, 736, 0, 744, J_FEU, 760, 0, 768, J_FEU, 784, 0, 792, J_FEU, 808, 0, 816, J_FEU, 832, 0, 840, J_FEU, 856, 0, 864, J_FEU, 880, 0, 888, J_FEU, 904, 0, 912, J_FEU, 928, 0, 936, J_FEU, 952, 0, 960, J_FEU, 976, 0, 984, J_FEU, 1000, 0, 1008, J_FEU, 1024, 0, 1032, J_FEU, 1048, 0, 1056, J_FEU, 1072, 0, 1080, J_FEU, 1096, 0, 1104, J_FEU, 1120, 0, 0 };
#endif
#if ARBRE_SCRIPT == 15
// teleporteur (depart -DARBRE_X=1188 -DARBRE_RANG=38, BEASTJ de beast-falcon) : a droite, puis a droite a l'arrivee
static const u16 arbre_script[] = { 30, 0, 60, J_DROITE, 200, 0, 300, J_DROITE, 0 };
#endif
#if ARBRE_SCRIPT == 16
// a gauche depuis la droite du griffon (depart -DARBRE_X=552 -DARBRE_RANG=38), jusqu'au mur de lave
static const u16 arbre_script[] = { 30, 0, 400, J_GAUCHE, 0 };
#endif
#if ARBRE_SCRIPT == 17
// passage en zone 2 et fuite (depart -DARBRE_X=1400 -DARBRE_RANG=12 ; script 7 de beast-falcon)
static const u16 arbre_script[] = { 30, 0, 55, J_DROITE, 70, 0, 400, J_GAUCHE, 0 };
#endif
#if ARBRE_SCRIPT == 18
// zone 2 : a droite en permanence (depart -DARBRE_X=1400 -DARBRE_RANG=12)
static const u16 arbre_script[] = { 30, 0, 1500, J_DROITE, 0 };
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
	arme_logique();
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
	if (t_phase)								// teleporteur en cours : le jeu est arrete
	{
		arbre_tele();
		return;
	}
	if (energie < ENERGIE_MORT)					// mort ($31a9c) : plus de commandes
	{
		mourir();
		goto fin;
	}
	if (arbre_base() == TELE_BASE && s_rang == TELE_RANG && !a_echelle)	// teleporteur (sub_31500)
	{
		bruit(0x30b);
		t_phase = 1;
		t_cpt = 0;
		heros_img = 0;							// ($37b2a = 0)
		anim_cpt = 1;
		return;
	}
	arbre_passages();							// (porte du bas : pas encore)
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
	guerriers_logique(ens_a, ens_b, guerrier_table, 3, false);
	guerriers_logique(ensg_a, ensg_b, guerg_table, 4, true);
	ennemis_logique();							// systeme B (sub_29544)
	tuiles_anim();
	arbre_retraits();
	arbre_boule();
	arbre_proj();
	arbre_gouttes();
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



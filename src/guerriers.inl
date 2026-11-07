// Guerriers a tete de cochon (src/arbre.inl : souterrains ; src/finale.inl : squelettes de la plaine finale, memes
// routines de l'original, beast-falcon arbre.i) ; l'inclusion definit guer_camera() (camera), guer_base() (base) et
// GUER_SON (son de l'attaque).
struct guer_t { s16 actif, x, img, anim, att, cool, dur, seq, pousse, touche, tidx, h, d; };
static const s16 GUER_H = 57, GUER_Y = 93;
static guer_t ens_a, ens_b, ensg_a, ensg_b;


static bool guerrier_bloque(s16 sens)
{
	s16 cam = guer_camera();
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

static const u8 guer_enfonce[] = { 1,1,2,2,3,3,4,4,5,5,6,6,7,0 };			// ($2b2b8)
static const s16 guer_marche[] = { 0, 1, 2, 1 };							// (rangs de nos images, $2b2d4)
static const s16 guer_attaque[] = { 4, 8, 0, 3, 4, 0, 5, 16, 0 };			// ($2b2e4 : image, ticks)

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
	s16 cam = guer_camera();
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
				else if (g.img == 3 && g.dur == 4 && GUER_SON)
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
		s16 b = guer_base();					// apparition : base min < base <= base max ($2b398)
		if (b <= t[1] || b > t[2])
			return;
		s16 cam = guer_camera();				// si l'autre est a moins de $80 ($2b456)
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
		s16 b = guer_base();					// apparition ($2b888)
		if (b <= t[1] || b > t[2])
			return;
		if (autre.x && guer_camera() - autre.x > 0x64)	// l'autre a plus de $64 : on attend ($2b946)
			return;
		s16 r = hasard() & 15;
		g.x = guer_camera() - 0xb0 - r;
		guerrier_init(g);
	}
	guerrier_tick(g, autre, t, 1);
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
	s16 cam = guer_camera();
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
	s16 cam = guer_camera();
	if (ensg_a.actif && cam - ensg_a.x <= 0x24)
		return guerrier_touche(ensg_a);
	if (!ensg_b.actif)
		return false;
	if (cam - ensg_b.x > 0x24)
		return true;
	return guerrier_touche(ensg_b);
}

//======================================================================================================================
//	Commandes de chaque VBL (plaine.cpp, souter.cpp) : la logique tourne a 50 Hz, plusieurs ticks par image quand
//	l'image prend plusieurs VBL (rattrapage). Lues a chaque tick, les commandes etaient celles du moment de l'image : un
//	appui bref (enfonce puis relache entre deux images) etait perdu, d'autant plus que le rendu ralentissait (coups de
//	poing, projectiles de l'objet 1 contre le monstre de la zone 2). Ici, l'interruption VBL releve les commandes a
//	chaque VBL (vbl_cmd, src/liste.s) dans un anneau ; chaque tick d'une image prend celles de sa VBL.
//	Inclus apres la definition de commandes().
//======================================================================================================================
#pragma once

static volatile u8 cmd_hist[8];					// commandes des 8 dernieres VBL
static volatile u16 cmd_n;						// VBL relevees
static u16 cmd_lu, cmd_fin;						// prochaine a lire, fin de l'image en cours

static void cmd_vbl()							// (interruption VBL)
{
	cmd_hist[cmd_n & 7] = commandes();
	cmd_n++;
}

static void cmd_image(s16 ticks)				// debut des ticks d'une image : au plus les ticks dernieres VBL
{
	cmd_fin = cmd_n;
	if ((u16)(cmd_fin - cmd_lu) > (u16)ticks)
		cmd_lu = (u16)(cmd_fin - ticks);
}

static u8 cmd_tick()							// commandes du tick (celles de la VBL suivante non lue, sinon du moment)
{
	return cmd_lu != cmd_fin ? cmd_hist[cmd_lu++ & 7] : commandes();
}

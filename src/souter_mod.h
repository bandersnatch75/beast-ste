//======================================================================================================================
//	Moteur des souterrains dans le jeu complet : src/souter.cpp compile avec -DSOUTER_MODULE (src/souter_mod.cpp), lie
//	a BEAST.PRG. Le jeu libere la plaine (tas a marque : mem_alloc), appelle souterrain(), puis recharge la plaine.
//======================================================================================================================
#pragma once

struct souter_param_t
{
	short entree;								// SO_ENTREE_ARBRE (porte de l'arbre), SO_ENTREE_PUITS (en haut du puits)
	short energie;								// a l'entree, puis au retour
	short bonus;								// difficulte : energie de plus (0, 10, 30)
	short sortie;								// au retour : SO_SORTIE_*
};
enum { SO_ENTREE_ARBRE, SO_ENTREE_PUITS };
enum { SO_SORTIE_ARBRE, SO_SORTIE_PUITS, SO_SORTIE_MORT, SO_SORTIE_ECHAP };

bool souterrain(souter_param_t &p);			// false : donnees illisibles ou memoire insuffisante
void souterrain_nouvelle_partie(short bonus);	// etat des souterrains d'une nouvelle partie (objets pris, levier...)
bool souterrain_cle2();							// 2e cle prise (ecran de sortie du puits)
void *mem_alloc(long n);						// (fourni par le jeu : tas a marque)

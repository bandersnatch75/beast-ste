//======================================================================================================================
//	Shadow of the Beast -> Atari STE (AGT)
//	Squelette : verifie la chaine (gcc 4.6.4 + RMAC + aglib_ste) et le lancement sous Hatari.
//======================================================================================================================

#include <mint/sysbind.h>
#include <stdio.h>

#include "agtsys/common_cpp.h"
#include "agtsys/ealloc.h"
#include "agtsys/system.h"
#include "agtsys/spritesheet.h"
#include "agtsys/slabsheet.h"
#include "agtsys/entity.h"

// etat de la machine (sauvegarde / restauration par AGT)
machine machinestate;

S_SUPER_SSP(AGT_CONFIG_STACK);

AGT_MAIN;

int AGT_EntryPoint()
{
	g_tracked_allocation_ += (int)(&end);

	printf("Shadow of the Beast - STE (AGT)\n");
	printf("squelette : chaine de compilation OK\n");
	printf("une touche pour quitter...\n");

	// le TOS gere encore le clavier (services d'entree AGT pas installes)
	Crawcin();
	return 0;
}

// dictionnaire des entites (obligatoire, vide pour l'instant)
entitydef_t entity_dictionary[] =
{
};

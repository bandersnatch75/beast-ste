*=======================================================*
*	SYS_MapModInit d'AGT (appele par machine::configure) : prepare les tables de modification
*	des playfields d'AGT (pflib), dont le jeu ne se sert pas (moteurs a lui). Le definir ici,
*	vide, evite que l'edition de liens tire pflib.o (et par lui spritelib.o, arena.o) de la
*	bibliotheque : ~29 Ko de code et ~33 Ko de BSS de moins dans chaque programme.
*=======================================================*

	.text

	.globl	_SYS_MapModInit

_SYS_MapModInit:
	rts

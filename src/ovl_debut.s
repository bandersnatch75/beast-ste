*=======================================================*
*	Debut d'un module charge a la demande (version 1 Mo : SOUTER.OVL, src/souter_ovl.h) : point d'entree _start
*	(en tete du texte, le saut du format PRG y mene) ; appel par le jeu : jsr texte, la table ovl_t en parametre (pile).
*	Constructeurs statiques (comme zeroboot.s d'AGT), puis ovl_entree(table) : d0 = les fonctions du module.
*=======================================================*

	.text
	.globl	_start
	.globl	___CTOR_LIST__
	.globl	_ovl_entree

_start:
	movem.l	d2-d7/a2-a6,-(sp)
	lea	___CTOR_LIST__,a0
	move.l	(a0)+,d0			; nombre, puis les adresses
	beq.s	.fin
.c:	move.l	(a0)+,d1
	beq.s	.fin
	move.l	d1,a1
	movem.l	d0/a0,-(sp)
	jsr	(a1)
	movem.l	(sp)+,d0/a0
	subq.l	#1,d0
	bne.s	.c
.fin:	move.l	48(sp),-(sp)			; la table (adresse de retour et 11 registres sauves avant)
	jsr	_ovl_entree
	addq.l	#4,sp
	movem.l	(sp)+,d2-d7/a2-a6
	rts

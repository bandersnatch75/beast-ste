*=======================================================*
*	Banc de mesure des primitives de composition (plaine)
*	Chaque routine traite `lignes` lignes de 21 groupes de 16 px (4 plans, 8 octets par groupe),
*	toutes du meme type, pour mesurer le cout d'un groupe sous Hatari (STE, au cycle pres).
*	Appel C : void b_xxx(void *dst, void *src, long lignes)
*-------------------------------------------------------*

	.globl	_b_vide
	.globl	_b_vide_movem
	.globl	_b_vide_d16
	.globl	_b_melange_reg
	.globl	_b_melange_imm
	.globl	_b_sprite_melange
	.globl	_b_sprite_plein
	.globl	_b_vide_blit

NG	=	21			; groupes par ligne

; arguments sur la pile (apres sauvegarde de d2-d7/a2-a6 : 11 registres = 44 octets)
ARGS	=	4+44

	.macro	entree
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1		; dst
	move.l	ARGS+4(sp),a0		; src
	move.l	ARGS+8(sp),d7		; lignes
	subq.w	#1,d7
	.endm

	.macro	sortie
	movem.l	(sp)+,d2-d7/a2-a6
	rts
	.endm

; groupe vide (mode A) : copie du fond, 2 x move.l (a0)+,(a1)+
_b_vide:
	entree
.lp:
	.rept	NG
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	.endr
	dbra	d7,.lp
	sortie

; groupes vides consecutifs : movem.l par 6 groupes (48 octets = 12 registres), 21 = 3x6 + 3
_b_vide_movem:
	entree
.lp:
	.rept	3
	movem.l	(a0)+,d0-d6/a2-a6
	movem.l	d0-d6/a2-a6,(a1)
	lea	48(a1),a1
	.endr
	movem.l	(a0)+,d0-d5
	movem.l	d0-d5,(a1)
	lea	24(a1),a1
	dbra	d7,.lp
	sortie

; groupe vide, adressage d16 (code compile : les groupes pleins sont sautes par les deplacements)
_b_vide_d16:
	entree
.lp:
o	set	0
	.rept	NG
	move.l	o(a0),o(a1)
	move.l	o+4(a0),o+4(a1)
o	set	o+8
	.endr
	lea	NG*8(a0),a0
	lea	NG*8(a1),a1
	dbra	d7,.lp
	sortie

; groupe melange (mode A), masque et premier plan lus en memoire (donnees, pas de code compile)
_b_melange_reg:
	entree
	move.l	a0,a2			; premier plan
	move.l	a0,a3			; masques
.lp:
	.rept	NG
	move.l	(a3)+,d2
	move.l	(a0)+,d0
	and.l	d2,d0
	or.l	(a2)+,d0
	move.l	d0,(a1)+
	move.l	(a0)+,d0
	and.l	d2,d0
	or.l	(a2)+,d0
	move.l	d0,(a1)+
	.endr
	dbra	d7,.lp
	sortie

; groupe melange (mode A), code compile : masque et premier plan en immediats
_b_melange_imm:
	entree
.lp:
	.rept	NG
	move.l	(a0)+,d0
	and.l	#$f00ff00f,d0
	or.l	#$01200340,d0
	move.l	d0,(a1)+
	move.l	(a0)+,d0
	and.l	#$f00ff00f,d0
	or.l	#$05600780,d0
	move.l	d0,(a1)+
	.endr
	dbra	d7,.lp
	sortie

; groupe melange (mode B) : arbre dessine sur le tampon du fond (lecture-modification-ecriture)
_b_sprite_melange:
	entree
.lp:
	.rept	NG
	move.l	(a1),d0
	and.l	#$f00ff00f,d0
	or.l	#$01200340,d0
	move.l	d0,(a1)+
	move.l	(a1),d0
	and.l	#$f00ff00f,d0
	or.l	#$05600780,d0
	move.l	d0,(a1)+
	.endr
	dbra	d7,.lp
	sortie

; groupe plein (mode B) : arbre opaque ecrit en immediats
_b_sprite_plein:
	entree
.lp:
	.rept	NG
	move.l	#$12345678,(a1)+
	move.l	#$9abcdef0,(a1)+
	.endr
	dbra	d7,.lp
	sortie

; groupe vide (mode A) copie par le Blitter, ligne par ligne (mode HOG : le CPU attend)
_b_vide_blit:
	entree
	lea	$ffff8a00.w,a2
	move.w	#2,$20(a2)		; src x inc
	move.w	#2,$22(a2)		; src y inc (ligne suivante contigue)
	move.w	#2,$2e(a2)		; dst x inc
	move.w	#2,$30(a2)		; dst y inc
	move.w	#-1,$28(a2)		; endmasks
	move.w	#-1,$2a(a2)
	move.w	#-1,$2c(a2)
	move.w	#$0203,$3a(a2)		; HOP source, OP source
	clr.b	$3d(a2)			; skew 0
	move.l	a0,$24(a2)		; src
	move.l	a1,$32(a2)		; dst
	move.w	#NG*4,$36(a2)		; mots par ligne
	addq.w	#1,d7
	move.w	d7,$38(a2)		; lignes
	move.b	#$c0,$3c(a2)		; BUSY + HOG
.att:	tst.b	$3c(a2)
	bmi.s	.att
	sortie

*=======================================================*
*	Composition de la plaine (voir src/plaine.cpp et docs/plaine-ste.md)
*
*	Ruban : lignes de 21 groupes de 16 px (168 octets) qui se suivent ; un groupe du monde w de la
*	ligne y est a ruban + 168 y + 8 w. Fond : lignes de 40 groupes par version decalee (5120 octets
*	entre deux lignes de fond de meme version : 16 versions x 40 groupes x 8 octets).
*	Enregistrement d'une ligne de tuile (32 octets, prepare par plaine.cpp) :
*	  +0 mot : (type0 * 3 + type1) * 4 (table des paires) ; +2 octet : type0 * 4 ; +3 : type1 * 4
*	  +4 groupe 0 : masque.l (1 = fond garde), plans 0-1.l, plans 2-3.l ; +16 groupe 1 ; +28 libre
*	  types : 0 vide (fond recopie), 1 melange (fond masque + arbre), 2 plein (rien : deja dans le
*	  ruban, voir _composer_bord).
*-------------------------------------------------------*

	.globl	_composer_avant
	.globl	_composer_bord
	.globl	_copier_lignes

RUBAN_LIGNE	=	168
FOND_LIGNE	=	16*40*8
REC		=	32
TUILE_H		=	25

; structure passee par plaine.cpp (compo_t)
CF_DST		=	0	; u8* : ruban + 8 w0 (ligne 0)
CF_CARTE	=	4	; u8* : carte de rendu + (w0 >> 1) * 7 (rangee 0)
CF_TUILES	=	8	; u32* : [tuile] -> enregistrements de la tuile (ligne 0)
CF_NBANDES	=	12	; w : nombre de bandes (lignes 0-174)
CF_BANDES	=	16	; [bande] : w nombre de lignes, w (libre), l source de la 1re ligne

ARGS	=	4+44

	.macro	vide
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	.endm

	.macro	melange	k
	move.l	\k(a5),d1
	move.l	(a0)+,d0
	and.l	d1,d0
	or.l	\k+4(a5),d0
	move.l	d0,(a1)+
	move.l	(a0)+,d0
	and.l	d1,d0
	or.l	\k+8(a5),d0
	move.l	d0,(a1)+
	.endm

	.macro	plein
	addq.l	#8,a0
	addq.l	#8,a1
	.endm

; a2 -> tuile de la carte (avance d'une colonne) ; a5 = enregistrement de la ligne (Z = tuile vide)
	.macro	enreg
	moveq	#0,d0
	move.b	(a2),d0
	addq.l	#7,a2
	.endm

; --------------------------------------------------------------
; void composer_avant(const compo_t *cfg) : lignes 0-174
; --------------------------------------------------------------
_composer_avant:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3			; a3 = destination de la ligne
	move.l	CF_CARTE(a6),d4			; d4 = carte de la rangee
	move.l	CF_TUILES(a6),a4
	moveq	#0,d6				; d6 = ligne dans la tuile * REC
	moveq	#TUILE_H-1,d3			; d3 = lignes restantes dans la rangee - 1
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	lea	CF_BANDES(a6),a6		; a6 -> bande
.bande:
	move.w	(a6),d7				; lignes de la bande
	subq.w	#1,d7
	move.l	4(a6),a0
	addq.l	#8,a6
.ligne:
	move.l	a0,-(sp)			; source de la ligne
	move.l	a3,a1
	move.l	d4,a2
	moveq	#10-1,d5			; 10 paires + 1 groupe isole
	; groupe isole en tete (fenetre impaire : groupe 1 de la premiere tuile)
	move.l	compo_impair,d0
	beq.s	.paire
	enreg
	beq.s	.g1v
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5
	add.l	d6,a5
	moveq	#0,d0
	move.b	3(a5),d0
	jmp	.t1(pc,d0.w)
.t1:	bra.w	.g1v
	bra.w	.g1m
	bra.w	.g1p
.g1v:	vide
	bra.s	.paire
.g1m:	melange	16
	bra.s	.paire
.g1p:	plein

.paire:
	enreg
	beq.s	.vv
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5
	add.l	d6,a5
	move.w	(a5),d0
	jmp	.tp(pc,d0.w)
.tp:	bra.w	.vv
	bra.w	.vm
	bra.w	.vp
	bra.w	.mv
	bra.w	.mm
	bra.w	.mp
	bra.w	.pv
	bra.w	.pm
	bra.w	.pp
.vv:	vide
	vide
	dbra	d5,.paire
	bra	.fin
.vm:	vide
	melange	16
	dbra	d5,.paire
	bra	.fin
.vp:	vide
	plein
	dbra	d5,.paire
	bra	.fin
.mv:	melange	4
	vide
	dbra	d5,.paire
	bra	.fin
.mm:	melange	4
	melange	16
	dbra	d5,.paire
	bra	.fin
.mp:	melange	4
	plein
	dbra	d5,.paire
	bra	.fin
.pv:	plein
	vide
	dbra	d5,.paire
	bra	.fin
.pm:	plein
	melange	16
	dbra	d5,.paire
	bra	.fin
.pp:	plein
	plein
	dbra	d5,.paire

.fin:	; groupe isole en queue (fenetre paire : groupe 0 de la 11e tuile)
	move.l	compo_impair,d0
	bne.s	.lsuiv
	enreg
	beq.s	.g0v
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5
	add.l	d6,a5
	moveq	#0,d0
	move.b	2(a5),d0
	jmp	.t0(pc,d0.w)
.t0:	bra.w	.g0v
	bra.w	.g0m
	bra.w	.lsuiv
.g0v:	vide
	bra.s	.lsuiv
.g0m:	melange	4

.lsuiv:	; ligne suivante
	move.l	(sp)+,a0
	lea	FOND_LIGNE(a0),a0
	lea	RUBAN_LIGNE(a3),a3
	add.w	#REC,d6
	dbra	d3,.meme_rangee
	moveq	#TUILE_H-1,d3
	moveq	#0,d6
	addq.l	#1,d4				; rangee suivante
.meme_rangee:
	dbra	d7,.ligne
	dbra	d2,.bande
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void composer_bord(u8 *dst, const u8 *carte, const u32 *tuiles, long groupe)
;   groupes pleins d'une colonne (groupe w du monde) qui vient d'entrer dans la fenetre de ce
;   ruban : dst = ruban + 8 w, carte = carte de rendu + (w >> 1) * 7, groupe = w & 1
; --------------------------------------------------------------
_composer_bord:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1
	move.l	ARGS+4(sp),a2
	move.l	ARGS+8(sp),a4
	move.l	ARGS+12(sp),d2
	moveq	#4,d4				; d4 = offset des donnees du groupe, d5 = de son type
	moveq	#2,d5
	tst.w	d2
	beq.s	.g0
	moveq	#16,d4
	moveq	#3,d5
.g0:	moveq	#7-1,d7				; rangees
.rang:
	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.rvide
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5
	moveq	#TUILE_H-1,d6
.bl:	cmp.b	#8,(a5,d5.w)			; plein ?
	bne.s	.bn
	move.l	4(a5,d4.w),(a1)
	move.l	8(a5,d4.w),4(a1)
.bn:	lea	REC(a5),a5
	lea	RUBAN_LIGNE(a1),a1
	dbra	d6,.bl
	dbra	d7,.rang
	bra.s	.bfin
.rvide:	lea	RUBAN_LIGNE*TUILE_H(a1),a1
	dbra	d7,.rang
.bfin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void copier_lignes(u8 *dst, const u8 *src, long lignes) : 21 groupes par ligne, source suivante
;   a +FOND_LIGNE, destination a +RUBAN_LIGNE (herbe, lignes 175-199, une bande a la fois)
; --------------------------------------------------------------
_copier_lignes:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1
	move.l	ARGS+4(sp),a0
	move.l	ARGS+8(sp),d7
	subq.w	#1,d7
.cl:	move.l	a0,a2
	movem.l	(a2)+,d0-d6/a3-a6		; 44 octets
	movem.l	d0-d6/a3-a6,(a1)
	movem.l	(a2)+,d0-d6/a3-a6
	movem.l	d0-d6/a3-a6,44(a1)
	movem.l	(a2)+,d0-d6/a3-a6
	movem.l	d0-d6/a3-a6,88(a1)
	movem.l	(a2)+,d0-d6/a3-a4		; 36 octets (168 = 3 x 44 + 36)
	movem.l	d0-d6/a3-a4,132(a1)
	lea	FOND_LIGNE(a0),a0
	lea	RUBAN_LIGNE(a1),a1
	dbra	d7,.cl
	movem.l	(sp)+,d2-d7/a2-a6
	rts

	.bss
	.globl	_compo_impair
_compo_impair:					; w0 & 1 (ecrit par plaine.cpp)
compo_impair:	ds.l	1

	.text
; void boucle_etalon(long n) : n x dbra (10 cycles par tour) : mesure de ce que prennent les
; interruptions (duree mesuree en VBL / duree theorique)
	.globl	_boucle_etalon
_boucle_etalon:
	move.l	4(sp),d0
	move.l	d0,d1
	swap	d1
.be:	dbra	d0,.be
	dbra	d1,.be
	rts

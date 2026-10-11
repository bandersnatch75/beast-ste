*=======================================================*
*	Composition de la plaine (voir src/plaine.cpp et docs/plaine-ste.md)
*
*	Ruban : lignes de 21 groupes de 16 px (168 octets) qui se suivent ; un groupe du monde w de la
*	ligne y est a ruban + 168 y + 8 w. Fond : lignes de 40 groupes par version decalee (5120 octets
*	entre deux lignes de fond de meme version : 16 versions x 40 groupes x 8 octets).
*	Enregistrement d'une ligne de tuile (32 octets, prepare par plaine.cpp) :
*	  +0 mot : (type0 * 4 + type1) * 4 (table des paires) ; +2 octet : type0 * 4 ; +3 : type1 * 4
*	  +4 groupe 0 : masque.l (1 = fond garde), plans 0-1.l, plans 2-3.l ; +16 groupe 1 ; +28 libre
*	  types : 0 vide (fond recopie), 1 melange (fond masque + arbre), 2 plein, 3 fige (melange aux
*	  petits trous) : 2 et 3 ne coutent rien, ils sont deja dans le ruban (voir _composer_bord).
*-------------------------------------------------------*

	.globl	_composer_plan
	.globl	_composer_code
	.globl	_code_copie
	.globl	_code_fin_ligne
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
; void composer_plan(const compo_t *cfg) : lignes 0-174, guidees par un plan par rangee de tuiles
;   (CF_CARTE -> plans : PLAN_TAILLE octets par rangee, la meme pour ses 25 lignes). Entrees :
;   mot P_COPIE, mot (21 - n) * 4 : n groupes vides consecutifs (copie deroulee, sans aiguillage)
;   mot P_PAIRE / P_G0 / P_G1, long : enregistrements de la tuile (2 groupes / groupe 0 / groupe 1)
;   mot P_FIN.
; --------------------------------------------------------------
PLAN_TAILLE	=	256
P_COPIE		=	0
P_PAIRE		=	4
P_G0		=	8
P_G1		=	12
P_FIN		=	16

_composer_plan:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3			; a3 = destination de la ligne
	move.l	CF_CARTE(a6),d4			; d4 = plan de la rangee
	moveq	#0,d6				; d6 = ligne dans la tuile * REC
	moveq	#TUILE_H-1,d3
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	lea	CF_BANDES(a6),a6
.bande:
	move.w	(a6),d7
	subq.w	#1,d7
	move.l	4(a6),a4			; a4 = source de la ligne
	addq.l	#8,a6
.ligne:
	move.l	a4,a0
	move.l	a3,a1
	move.l	d4,a2
.entree:
	move.w	(a2)+,d0
	jmp	.te(pc,d0.w)
.te:	bra.w	.copie
	bra.w	.paire
	bra.w	.g0
	bra.w	.g1
	bra.w	.lsuiv

.copie:	move.w	(a2)+,d0
	jmp	.cp(pc,d0.w)
.cp:
	.rept	21
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	.endr
	bra.s	.entree

.paire:	move.l	(a2)+,a5
	add.l	d6,a5
	move.w	(a5),d0
	jmp	.tp(pc,d0.w)
.tp:	bra.w	.vv
	bra.w	.vm
	bra.w	.vp
	bra.w	.vp
	bra.w	.mv
	bra.w	.mm
	bra.w	.mp
	bra.w	.mp
	bra.w	.pv
	bra.w	.pm
	bra.w	.pp
	bra.w	.pp
	bra.w	.pv
	bra.w	.pm
	bra.w	.pp
	bra.w	.pp
.vv:	vide
	vide
	bra	.entree
.vm:	vide
	melange	16
	bra	.entree
.vp:	vide
	plein
	bra	.entree
.mv:	melange	4
	vide
	bra	.entree
.mm:	melange	4
	melange	16
	bra	.entree
.mp:	melange	4
	plein
	bra	.entree
.pv:	plein
	vide
	bra	.entree
.pm:	plein
	melange	16
	bra	.entree
.pp:	plein
	plein
	bra	.entree

.g0:	move.l	(a2)+,a5
	add.l	d6,a5
	moveq	#0,d0
	move.b	2(a5),d0
	jmp	.t0(pc,d0.w)
.t0:	bra.w	.g0v
	bra.w	.g0m
	bra.w	.g0p
	bra.w	.g0p
.g0v:	vide
	bra	.entree
.g0m:	melange	4
	bra	.entree
.g0p:	plein
	bra	.entree

.g1:	move.l	(a2)+,a5
	add.l	d6,a5
	moveq	#0,d0
	move.b	3(a5),d0
	jmp	.t1(pc,d0.w)
.t1:	bra.w	.g1v
	bra.w	.g1m
	bra.w	.g1p
	bra.w	.g1p
.g1v:	vide
	bra	.entree
.g1m:	melange	16
	bra	.entree
.g1p:	plein
	bra	.entree

.lsuiv:
	lea	FOND_LIGNE(a4),a4
	lea	RUBAN_LIGNE(a3),a3
	add.w	#REC,d6
	dbra	d3,.meme_rangee
	moveq	#TUILE_H-1,d3
	moveq	#0,d6
	add.l	#PLAN_TAILLE,d4			; rangee suivante
.meme_rangee:
	dbra	d7,.ligne
	dbra	d2,.bande
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void composer_code(const compo_t *cfg) : lignes 0-174 par tuiles compilees (make_plaine.py)
;   CF_CARTE -> plans : PLAN_TAILLE octets par rangee de tuiles, liste de pointeurs de tables de 25
;   adresses de code (une par ligne de la tuile) : morceaux de tuile, suite de groupes vides
;   (_code_copie + (21 - n) * 4), fin de ligne (_code_fin_ligne). Chaque morceau enchaine sur le
;   suivant (SUITE) ; registres des morceaux : a0 fond, a1 ruban, a2 plan, a5, d0, d6 = ligne * 4.
; --------------------------------------------------------------
	.macro	suite
	move.l	(a2)+,a5
	move.l	0(a5,d6.w),a5
	jmp	(a5)
	.endm

_composer_code:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3			; a3 = destination de la ligne
	move.l	CF_CARTE(a6),d4			; d4 = plan de la rangee
	moveq	#0,d6				; d6 = ligne dans la tuile * 4
	moveq	#TUILE_H-1,d3
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	lea	CF_BANDES(a6),a6
cc_bande:
	move.w	(a6),d7
	subq.w	#1,d7
	move.l	4(a6),a4			; a4 = source de la ligne
	addq.l	#8,a6
cc_ligne:
	move.l	a4,a0
	move.l	a3,a1
	move.l	d4,a2
	suite

_code_copie:
	.rept	21
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	.endr
	suite

_code_fin_ligne:
	lea	FOND_LIGNE(a4),a4
	lea	RUBAN_LIGNE(a3),a3
	addq.w	#4,d6
	dbra	d3,.meme_rangee
	moveq	#TUILE_H-1,d3
	moveq	#0,d6
	add.l	#PLAN_TAILLE,d4			; rangee suivante
.meme_rangee:
	dbra	d7,cc_ligne
	dbra	d2,cc_bande
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void composer_bord(u8 *dst, const u8 *carte, const u32 *tuiles, long groupe, const compo_t *cfg,
;                    long k8)
;   colonne (groupe w du monde) qui vient d'entrer dans la fenetre de ce ruban : groupes pleins
;   (arbre) et figes (fond masque + arbre, une fois pour toutes) ; dst = ruban + 8 w, carte = carte
;   de rendu + (w >> 1) * 7, groupe = w & 1, k8 = 8 (w - w0) : la colonne dans les sources des
;   bandes de cfg (memes bandes que _composer_plan)
; --------------------------------------------------------------
_composer_bord:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1
	move.l	ARGS+4(sp),a2
	move.l	ARGS+8(sp),a4
	move.l	ARGS+12(sp),d2
	move.l	ARGS+16(sp),a6
	move.l	ARGS+20(sp),d1
	moveq	#4,d4				; d4 = offset des donnees du groupe, d5 = de son type
	moveq	#2,d5
	tst.w	d2
	beq.s	.g0
	moveq	#16,d4
	moveq	#3,d5
.g0:	lea	CF_BANDES(a6),a6
	move.w	(a6),d7				; lignes restantes de la bande
	move.l	4(a6),a0
	add.l	d1,a0				; a0 = fond de la ligne, a cette colonne
	moveq	#TUILE_H-1,d3			; lignes restantes de la rangee
	moveq	#7-1,d6				; rangees
.rang:
	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.rvide
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5			; a5 = enregistrement de la ligne
.bl:	move.b	(a5,d5.w),d0
	cmp.b	#8,d0
	blo.s	.bn				; vide, melange : la boucle principale
	bne.s	.fige
	move.l	4(a5,d4.w),(a1)			; plein
	move.l	8(a5,d4.w),4(a1)
	bra.s	.bn
.fige:	move.l	(a5,d4.w),d2			; masque
	move.l	(a0),d0
	and.l	d2,d0
	or.l	4(a5,d4.w),d0
	move.l	d0,(a1)
	move.l	4(a0),d0
	and.l	d2,d0
	or.l	8(a5,d4.w),d0
	move.l	d0,4(a1)
.bn:	lea	REC(a5),a5
	bsr.s	.suivante
	dbra	d3,.bl
	moveq	#TUILE_H-1,d3
	dbra	d6,.rang
	bra.s	.bfin
.rvide:	bsr.s	.suivante			; tuile vide : 25 lignes sans rien
	dbra	d3,.rvide
	moveq	#TUILE_H-1,d3
	dbra	d6,.rang
.bfin:	movem.l	(sp)+,d2-d7/a2-a6
	rts
; ligne suivante : destination, fond (bande suivante a sa fin)
.suivante:
	lea	RUBAN_LIGNE(a1),a1
	lea	FOND_LIGNE(a0),a0
	subq.w	#1,d7
	bne.s	.sret
	addq.l	#8,a6				; bande suivante (la derniere s'arrete a la ligne 175)
	move.w	(a6),d7
	move.l	4(a6),a0
	add.l	d1,a0
.sret:	rts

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

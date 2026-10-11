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

	.globl	_composer_code
	.globl	_code_copie
	.globl	_code_fin_ligne
	.globl	_composer_bord

RUBAN_LIGNE	=	168
FOND_LIGNE	=	16*40*8
REC		=	32
TUILE_H		=	25

; structure passee par plaine.cpp (compo_t)
CF_DST		=	0	; u8* : ruban + 8 w0 (ligne 0)
CF_LIGNES	=	4	; u32* : [ligne 0-174] -> plan de la ligne (_composer_code)
CF_TUILES	=	8	; u32* : [tuile] -> enregistrements de la tuile (ligne 0)
CF_NBANDES	=	12	; w : nombre de bandes (lignes 0-174)
CF_BANDES	=	16	; [bande] : w nombre de lignes, w (libre), l source de la 1re ligne

ARGS	=	4+44

; --------------------------------------------------------------
; void composer_code(const compo_t *cfg) : lignes 0-174 par tuiles compilees (make_plaine.py)
;   CF_LIGNES -> plan de chaque ligne (celui de sa rangee de tuiles, ou un plan vide en mode B) :
;   liste de pointeurs de tables de 25 adresses de code (une par ligne de la tuile) : morceaux de
;   tuile, suite de groupes vides (_code_copie + (21 - n) * 4), fin de ligne (_code_fin_ligne). Chaque morceau enchaine sur le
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
	move.l	CF_LIGNES(a6),d4		; d4 -> plan de la ligne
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
	move.l	(a2),a2
	addq.l	#4,d4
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
	moveq	#TUILE_H-1,d3			; rangee suivante
	moveq	#0,d6
.meme_rangee:
	dbra	d7,cc_ligne
	dbra	d2,cc_bande
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void composer_bord(u8 *dst, const u16 *carte, const u32 *tuiles, long groupe, const compo_t *cfg,
;                    long k8, long rangees, long rang0)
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
	move.l	ARGS+24(sp),d6			; rangees (arbres : 7 ; mur : 1)
	subq.w	#1,d6
	move.l	ARGS+28(sp),d0			; premiere rangee (heros : seulement ses lignes)
	beq.s	.r0
	add.w	d0,d0				; carte : mots
	add.w	d0,a2
	move.l	ARGS+28(sp),d0
	mulu	#TUILE_H,d0
	subq.w	#1,d0
.saute:	bsr.s	.suivante			; lignes sautees (destination, fond, bandes)
	dbra	d0,.saute
.r0:
.rang:
	move.w	(a2)+,d0			; tuile de rendu (0 = vide)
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
; void dessiner_heros(const u32 *lignes, long n) : n lignes, chacune (destination, source) ;
;   source = 3 groupes de (masque, plans 0-3) (make_plaine.py, HEROS), masque 1 = fond garde
; --------------------------------------------------------------
	.globl	_dessiner_heros
_dessiner_heros:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a2
	move.l	ARGS+4(sp),d7
	subq.w	#1,d7
.dl:	move.l	(a2)+,a1
	move.l	(a2)+,a0
	.rept	3
	move.w	(a0)+,d1
	.rept	4
	move.w	(a1),d0
	and.w	d1,d0
	or.w	(a0)+,d0
	move.w	d0,(a1)+
	.endr
	.endr
	dbra	d7,.dl
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void effacer_heros(u8 * const *dst, long n, long delta) : remet 3 groupes (24 octets) a chacune des
;   n adresses, depuis l'adresse + delta (fond0 : l'original de la copie du tampon)
; --------------------------------------------------------------
	.globl	_effacer_heros
_effacer_heros:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a2
	move.l	ARGS+4(sp),d7
	move.l	ARGS+8(sp),d6
	subq.w	#1,d7
	bmi.s	.fin
.el:	move.l	(a2)+,a1
	lea	(a1,d6.l),a0
	movem.l	(a0),d0-d5
	movem.l	d0-d5,(a1)
	dbra	d7,.el
.fin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; void boucle_etalon(long n) : n x dbra (12 cycles par tour sur le bus du ST) : mesure de la part
; du processeur prise par les interruptions (son, liste d'affichage)
	.globl	_boucle_etalon
_boucle_etalon:
	move.l	4(sp),d0
	move.l	d0,d1
	swap	d1
.be:	dbra	d0,.be
	dbra	d1,.be
	rts

; --------------------------------------------------------------
; void sauver_heros(u8 * const *dst, long n, u8 *sauve) : 3 groupes (24 octets) de chacune des n adresses,
;   copies a la suite dans sauve (lignes en mode A du ruban, avant le dessin du heros)
; void restaurer_heros(u8 * const *dst, long n, const u8 *sauve) : l'inverse (ruban sans le heros)
; --------------------------------------------------------------
	.globl	_sauver_heros
	.globl	_restaurer_heros
_sauver_heros:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a2
	move.l	ARGS+4(sp),d7
	move.l	ARGS+8(sp),a3
	subq.w	#1,d7
	bmi.s	.fin
.sl:	move.l	(a2)+,a1
	movem.l	(a1),d0-d5
	movem.l	d0-d5,(a3)
	lea	24(a3),a3
	dbra	d7,.sl
.fin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

_restaurer_heros:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a2
	move.l	ARGS+4(sp),d7
	move.l	ARGS+8(sp),a3
	subq.w	#1,d7
	bmi.s	.fin
.rl:	move.l	(a2)+,a1
	movem.l	(a3)+,d0-d5
	movem.l	d0-d5,(a1)
	dbra	d7,.rl
.fin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

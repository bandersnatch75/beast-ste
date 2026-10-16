*=======================================================*
*	Objets (heros, ennemis, creatures...) dessines par le Blitter : voir src/plaine.cpp
*	("Objets") et tools-py/make_objets.py (format des images).
*
*	Une "passe" = des lignes consecutives d'un objet qui vont dans le meme tampon avec le meme
*	decalage fin (ruban en mode A, copie du fond en mode B : une bande) et la meme variante de
*	couleurs. Image : masque en lignes de w + 2 mots (mots 0 et w + 1 vides), 4 plans entrelaces en
*	lignes de w groupes. Mot de destination i (0 = groupe de l'objet) = (mot i - 1 : mot i) >> s de
*	la source : le Blitter lit un mot d'avance (FXSR), on peut donc commencer a n'importe quel mot
*	(decoupe) ; dans les plans, ce qu'il lit avant ou apres l'image (autre ligne) est coupe par le
*	masque decale (masques de fin).
*	1. masque : decale par le Blitter dans un tampon (n mots par ligne) ;
*	2. plans : par colonne de 3 mots de destination au plus, ligne par ligne, un transfert de
*	   4 lignes (les 4 plans : increment Y = 2) dont les masques de fin sont les 3 mots du
*	   masque decale (copie de la source la ou le masque vaut 1). Mode HOG, mais chaque transfert
*	   est court (~160 cycles) : la liste d'affichage (Timer B) n'est pas retardee.
*	   Flash (heros touche) : demi-teinte (registres 0-3 = plans de la couleur) au lieu de la source.
*-------------------------------------------------------*

	.globl	_objet_passe
	.globl	_copie_rect

BLT_HT	=	$ffff8a00			; demi-teinte (16 mots)
BLT_SXI	=	$ffff8a20
BLT_SYI	=	$ffff8a22
BLT_SRC	=	$ffff8a24
BLT_EM1	=	$ffff8a28
BLT_EM3	=	$ffff8a2c
BLT_DXI	=	$ffff8a2e
BLT_DYI	=	$ffff8a30
BLT_DST	=	$ffff8a32
BLT_XC	=	$ffff8a36
BLT_YC	=	$ffff8a38
BLT_HOP	=	$ffff8a3a
BLT_OP	=	$ffff8a3b
BLT_CTRL =	$ffff8a3c
BLT_SKEW =	$ffff8a3d

; passe_t (plaine.cpp)
P_DST	=	0	; l : destination, premier mot dessine, premiere ligne
P_DPAS	=	4	; w : octets entre deux lignes de destination
P_N	=	6	; w : lignes
P_SRC	=	8	; l : source des plans : groupe du mot lu d'avance, premiere ligne
P_SPAS	=	12	; w : octets par ligne des plans (8 w)
P_MOTS	=	14	; w : mots de destination par ligne (n)
P_MSK	=	16	; l : masque : mot lu d'avance, premiere ligne
P_MPAS	=	20	; w : octets par ligne du masque (2 (w + 2))
P_SKEW	=	22	; w : decalage fin s
P_TAMPON =	24	; l : tampon du masque decale (n mots par ligne)
P_COUL	=	28	; w : -1, ou couleur du flash (demi-teinte)
P_DEBUT	=	30	; w : 1 si le premier mot dessine est le mot 0 de l'objet (premiere colonne sans FXSR)

ARGS	=	4+44
MASQUE_MOTS =	20			; mots au plus par transfert du masque (~170 cycles)

; --------------------------------------------------------------
; void objet_passe(const passe_t *p)
; --------------------------------------------------------------
_objet_passe:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	moveq	#$ffffffff,d0
	move.l	d0,BLT_EM1.w			; masques de fin 1-2
	move.w	d0,BLT_EM3.w
	move.w	P_SKEW(a6),d0
	or.w	#$80,d0				; FXSR
	move.b	d0,BLT_SKEW.w
	move.w	#$0203,BLT_HOP.w		; source, copie

	; 1. masque decale -> tampon (lignes de n mots, a la suite)
	move.w	P_MOTS(a6),d1			; n
	move.w	#2,BLT_SXI.w
	move.w	P_MPAS(a6),d0
	sub.w	d1,d0
	sub.w	d1,d0
	move.w	d0,BLT_SYI.w			; mpas - 2n (n + 1 lectures, la derniere : Y)
	move.w	#2,BLT_DXI.w
	move.w	#2,BLT_DYI.w
	move.l	P_MSK(a6),BLT_SRC.w
	move.l	P_TAMPON(a6),BLT_DST.w
	move.w	d1,BLT_XC.w
	moveq	#MASQUE_MOTS,d2			; lignes par transfert : max(1, 20 / n)
	ext.l	d2
	divu	d1,d2
	tst.w	d2
	bne.s	.k
	moveq	#1,d2
.k:	move.w	P_N(a6),d3			; lignes restantes
	lea	BLT_YC.w,a5
.mt:	move.w	d2,d4
	cmp.w	d3,d4
	ble.s	.mk
	move.w	d3,d4
.mk:	move.w	d4,(a5)
	move.b	#$c0,BLT_CTRL.w			; HOG (les adresses continuent d'un transfert a l'autre)
	sub.w	d4,d3
	bgt.s	.mt

	; 2. plans
	move.w	P_COUL(a6),d0
	bmi.s	.src
	lea	BLT_HT.w,a0			; flash : demi-teinte, plans 0-3 aux lignes 0, 1, 2, 3 et
	moveq	#0,d2				;  0, 15, 14, 13 (increment Y de destination negatif : le
.ht:	moveq	#0,d4				;  numero de ligne decroit)
	btst	d2,d0
	beq.s	.ht0
	moveq	#-1,d4
.ht0:	move.w	d2,d7
	add.w	d7,d7
	move.w	d4,(a0,d7.w)
	neg.w	d7
	and.w	#30,d7
	move.w	d4,(a0,d7.w)
	addq.w	#1,d2
	cmp.w	#4,d2
	bne.s	.ht
	move.b	#1,BLT_HOP.w
.src:	move.w	#8,BLT_SXI.w
	move.w	#8,BLT_DXI.w
	lea	BLT_EM1.w,a2
	lea	BLT_SRC.w,a3
	lea	BLT_DST.w,a4
	moveq	#4,d5				; 4 lignes de transfert : les plans
	move.w	P_SPAS(a6),d3
	move.w	P_DPAS(a6),d6
	move.w	P_MOTS(a6),d4
	add.w	d4,d4				; d4 = octets par ligne du tampon
	move.w	P_MOTS(a6),d1			; d1 = mots restants (colonnes)
	moveq	#0,d2				; d2 = decalage de la colonne (8 par mot)
	move.l	P_TAMPON(a6),a1			; a1 -> masque de la colonne
.col:	move.w	d1,d0				; mots de la colonne : 3 au plus
	cmp.w	#3,d0
	ble.s	.c3
	moveq	#3,d0
.c3:	move.w	d0,BLT_XC.w
	move.w	d0,d7				; source : (n + 1) lectures, Y = 2 - 8 n
	lsl.w	#3,d7
	neg.w	d7
	addq.w	#2,d7
	move.w	d7,BLT_SYI.w
	addq.w	#8,d7				; destination : n ecritures, Y = 2 - 8 (n - 1)
	move.w	d7,BLT_DYI.w
	move.l	P_SRC(a6),a0
	add.w	d2,a0
	move.w	P_SKEW(a6),d7			; FXSR, sauf pour la colonne du mot 0 de l'objet (le mot
	tst.w	d2				;  lu d'avance serait le groupe vide, et le masque y est a 0 :
	bne.s	.fx				;  4 acces de moins par ligne)
	tst.w	P_DEBUT(a6)
	beq.s	.fx
	addq.l	#8,a0				; source : n lectures, Y = 2 - 8 (n - 1)
	move.w	BLT_DYI.w,BLT_SYI.w
	bra.s	.sk
.fx:	or.w	#$80,d7
.sk:	move.b	d7,BLT_SKEW.w
	move.l	P_DST(a6),d7
	add.w	d2,d7
	move.l	d7,a6				; (a6 : destination ; la passe est relue par la pile)
	move.l	a1,-(sp)
	move.w	d1,-(sp)
	move.l	ARGS+6(sp),a5			; passe
	move.w	P_N(a5),d7
	subq.w	#1,d7
	lea	BLT_YC.w,a5
	cmp.w	#2,d0
	blt	.l1
	beq	.l2
; colonne de 3 mots
.l3:	move.l	(a1),d0				; masques 1-2
	move.w	4(a1),d1			; 3
	add.w	d4,a1
	move.l	d0,d2
	swap	d2
	or.w	d0,d2
	or.w	d1,d2
	beq.s	.v3				; rien sur cette ligne
	move.l	d0,(a2)
	move.w	d1,4(a2)
	move.l	a0,(a3)
	move.l	a6,(a4)
	move.w	d5,(a5)
	move.b	#$c0,4(a5)
.v3:	add.w	d3,a0
	add.w	d6,a6
	dbra	d7,.l3
	bra.s	.cf
; colonne de 2 mots (masques 1 et 3)
.l2:	move.w	(a1),d0
	move.w	2(a1),d1
	add.w	d4,a1
	move.w	d0,d2
	or.w	d1,d2
	beq.s	.v2
	move.w	d0,(a2)
	move.w	d1,4(a2)
	move.l	a0,(a3)
	move.l	a6,(a4)
	move.w	d5,(a5)
	move.b	#$c0,4(a5)
.v2:	add.w	d3,a0
	add.w	d6,a6
	dbra	d7,.l2
	bra.s	.cf
; colonne de 1 mot (masque 1)
.l1:	move.w	(a1),d0
	add.w	d4,a1
	tst.w	d0
	beq.s	.v1
	move.w	d0,(a2)
	move.l	a0,(a3)
	move.l	a6,(a4)
	move.w	d5,(a5)
	move.b	#$c0,4(a5)
.v1:	add.w	d3,a0
	add.w	d6,a6
	dbra	d7,.l1
.cf:	move.w	(sp)+,d1
	move.l	(sp)+,a1
	move.l	ARGS(sp),a6
	addq.l	#6,a1				; colonne suivante : 3 mots plus loin dans le tampon
	move.w	d1,d0
	cmp.w	#3,d0
	ble.s	.fin
	subq.w	#3,d1
	; (d2 : decalage de la colonne, recalcule depuis les mots faits)
	move.w	P_MOTS(a6),d2
	sub.w	d1,d2
	lsl.w	#3,d2
	bra	.col
.fin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void copie_rect(const u8 *src, long spas, u8 *dst, long dpas, long nlongs, long nlignes)
;   nlignes lignes de nlongs mots longs (sauvegarde / restauration sous les objets ; nlongs <= 48) :
;   suite deroulee de move.l, entree calculee (20 cycles par mot long, sans boucle)
; --------------------------------------------------------------
_copie_rect:
	movem.l	d2-d5/a2,-(sp)
	move.l	4+20(sp),a0
	move.l	8+20(sp),d2
	move.l	12+20(sp),a1
	move.l	16+20(sp),d3
	move.l	20+20(sp),d4
	move.l	24+20(sp),d5
	subq.w	#1,d5
	bmi.s	.f
	move.w	d4,d0
	lsl.w	#2,d0
	sub.w	d0,d2				; pas apres la ligne
	sub.w	d0,d3
	add.w	d4,d4				; 2 octets par move.l
	lea	.fin_copie,a2
	sub.w	d4,a2
.lg:	jmp	(a2)
	.rept	48
	move.l	(a0)+,(a1)+
	.endr
.fin_copie:
	add.w	d2,a0
	add.w	d3,a1
	dbra	d5,.lg
.f:	movem.l	(sp)+,d2-d5/a2
	rts

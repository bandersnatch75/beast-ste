*=======================================================*
*	Composition de la plaine (voir src/plaine.cpp et docs/plaine-ste.md)
*
*	Ruban : lignes de 21 groupes de 16 px (168 octets) qui se suivent ; un groupe du monde w de la
*	ligne y est a ruban + 168 y + 8 w. Fond : lignes de 40 groupes par version decalee (5120 octets
*	entre deux lignes de fond de meme version : 16 versions x 40 groupes x 8 octets).
*	Enregistrement d'une ligne de tuile (28 octets, prepare par plaine.cpp) :
*	  +0 mot : (type0 * 4 + type1) * 4 (table des paires) ; +2 octet : type0 * 4 ; +3 : type1 * 4
*	  +4 groupe 0 : masque.l (1 = fond garde), plans 0-1.l, plans 2-3.l ; +16 groupe 1
*	  types : 0 vide (fond recopie), 1 melange (fond masque + arbre), 2 plein, 3 fige (melange aux
*	  petits trous) : 2 et 3 ne coutent rien, ils sont deja dans le ruban (voir _composer_bord).
*-------------------------------------------------------*

	.globl	_composer_code
	.globl	_code_copie
	.globl	_code_fin_ligne
	.globl	_composer_bord
	.globl	_fond_pas_code
	.globl	_fond_pas_lignes

RUBAN_LIGNE	=	168
NG_FEN		=	21	; groupes de la fenetre d un ruban
FOND_LIGNE	=	16*40*8
REC		=	28		; (enregistrement d'une ligne de tuile, plaine.cpp)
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
_fond_pas_code:					; (deplacement modifie par plaine.cpp si FOND_V < 16 : fond reduit)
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
; void composer_lignes(const compo_t *cfg) : lignes 0-174, un plan par ligne (plans du monde, plaine.cpp) :
;   CF_LIGNES -> [ligne] adresse de la premiere entree de son plan : adresses de code, chaque morceau
;   enchaine sur le suivant (SUITE2 : move.l (a2)+,a5 ; jmp (a5)) ; recopie de n groupes : _code_copie2 +
;   (21 - n) * 4 ; fin : _code_fin_ligne2. Registres des morceaux : a0 fond, a1 ruban, a2 plan.
; --------------------------------------------------------------
	.globl	_composer_lignes
	.globl	_code_copie2
	.globl	_code_fin_ligne2

	.macro	suite2
	move.l	(a2)+,a5
	jmp	(a5)
	.endm

_composer_lignes:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3			; a3 = destination de la ligne
	move.l	CF_LIGNES(a6),d4		; d4 -> plan de la ligne
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	lea	CF_BANDES(a6),a6
cl_bande:
	move.w	(a6),d7
	subq.w	#1,d7
	move.l	4(a6),a4			; a4 = source de la ligne
	addq.l	#8,a6
cl_ligne:
	move.l	a4,a0
	move.l	a3,a1
	move.l	d4,a2
	move.l	(a2),a2
	addq.l	#4,d4
	suite2

_code_copie2:
	.rept	21
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	.endr
	suite2

_code_fin_ligne2:
_fond_pas_lignes:				; (idem)
	lea	FOND_LIGNE(a4),a4
	lea	RUBAN_LIGNE(a3),a3
	dbra	d7,cl_ligne
	dbra	d2,cl_bande
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void composer_bord(u8 *dst, const u16 *carte, const u32 *tuiles, long groupe, const bord_ligne_t *lignes,
;                    long k8, long rangees, long rang0)
;   colonne (groupe w du monde) qui vient d'entrer dans la fenetre de ce ruban : groupes pleins
;   (arbre) et figes (fond masque + arbre, une fois pour toutes) ; dst = ruban + 8 w, carte = carte
;   de rendu + (w >> 1) * 7, groupe = w & 1, k8 = 8 (w - w0) : la colonne dans les sources des
;   bandes ; lignes[y] = (decalage dans sa bande, adresse de la source de la bande dans cfg :
;   plaine.cpp, bord_lignes), lue seulement pour les groupes figes ; une tuile vide est sautee d'un coup
; --------------------------------------------------------------
_composer_bord:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1			; a1 = destination (ligne 0)
	move.l	ARGS+4(sp),a2			; a2 = carte (colonne)
	move.l	ARGS+8(sp),a4			; a4 = tuiles
	move.l	ARGS+12(sp),d2
	move.l	ARGS+16(sp),a6			; a6 = fond de chaque ligne (table : decalage, adresse de la source)
	move.l	ARGS+20(sp),d1			; d1 = k8 (colonne dans les sources des bandes)
	moveq	#4,d4				; d4 = offset des donnees du groupe, d5 = de son type
	moveq	#2,d5
	tst.w	d2
	beq.s	.g0
	moveq	#16,d4
	moveq	#3,d5
.g0:	move.l	ARGS+32(sp),d7			; d7 = tous (0 : pleins et figes seulement)
	move.l	ARGS+24(sp),d6			; rangees
	subq.w	#1,d6
	move.l	ARGS+28(sp),d0			; premiere rangee
	beq.s	.rang
	add.w	d0,d0				; carte : mots
	add.w	d0,a2
	move.l	ARGS+28(sp),d0
	mulu	#TUILE_H*RUBAN_LIGNE,d0
	add.l	d0,a1
	move.l	ARGS+28(sp),d0
	mulu	#TUILE_H*8,d0
	add.l	d0,a6
.rang:	move.w	(a2)+,d0			; tuile de rendu (0 = vide)
	beq.s	.rvide
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a4,d0.w),a5			; a5 = enregistrement de la ligne
	moveq	#TUILE_H-1,d3
.bl:	move.b	(a5,d5.w),d0
	cmp.b	#8,d0
	bhi.s	.fige
	beq.s	.plein
	tst.w	d7				; vide, melange : la boucle principale (sauf tous :
	beq.s	.bn				;  plaine.cpp, fond ancre)
	tst.b	d0
	bne.s	.fige				; melange : comme fige
	move.l	4(a6),a0			; vide : le fond
	move.l	(a0),a0
	add.l	(a6),a0
	add.l	d1,a0
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	bra.s	.bn
.plein:	move.l	4(a5,d4.w),(a1)			; plein
	move.l	8(a5,d4.w),4(a1)
.bn:	lea	REC(a5),a5
	lea	RUBAN_LIGNE(a1),a1
	addq.l	#8,a6
	dbra	d3,.bl
	dbra	d6,.rang
	bra.s	.bfin
.fige:	move.l	4(a6),a0			; fond de la ligne, a cette colonne : source de la bande
	move.l	(a0),a0				;  + decalage de la ligne + k8
	add.l	(a6),a0
	add.l	d1,a0
	move.l	(a5,d4.w),d2			; masque
	move.l	(a0),d0
	and.l	d2,d0
	or.l	4(a5,d4.w),d0
	move.l	d0,(a1)
	move.l	4(a0),d0
	and.l	d2,d0
	or.l	8(a5,d4.w),d0
	move.l	d0,4(a1)
	bra.s	.bn
.rvide:	tst.w	d7
	bne.s	.rvt
	lea	TUILE_H*RUBAN_LIGNE(a1),a1	; tuile vide : 25 lignes sans rien
	lea	TUILE_H*8(a6),a6
	dbra	d6,.rang
	bra.s	.bfin
.rvt:	moveq	#TUILE_H-1,d3			; (tous : tuile vide, le fond sur ses 25 lignes)
.rvl:	move.l	4(a6),a0
	move.l	(a0),a0
	add.l	(a6),a0
	add.l	d1,a0
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	lea	RUBAN_LIGNE(a1),a1
	addq.l	#8,a6
	dbra	d3,.rvl
	dbra	d6,.rang
.bfin:	movem.l	(sp)+,d2-d7/a2-a6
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
; void retoucher_lignes(long w0, const u8 *mode, ligne_t *lg, u32 *plans, const u16 *code_saut, const u32 *plan_vide,
;                       long n)
;   n lignes : une ligne en mode A (0) a son plan retouche pour la fenetre w0 (groupes w0 a w0 + 20) dans son
;   plan du monde (plaine.cpp, ligne_t, info_t) : mots retouches pour la fenetre precedente remis, curseurs deplaces,
;   entree de gauche et de droite rognees, fin de ligne apres ; plans[ligne] = premiere entree. Ligne B : plan_vide
;   (sa retouche reste en place jusqu'a son prochain usage).
; --------------------------------------------------------------
	.globl	_retoucher_lignes

LG_PSE	=	0			; u32 * : entree de gauche (dans les adresses de code)
LG_PSI	=	4			; info_t * : son info
LG_PEE	=	8			; entree de droite
LG_PEI	=	12
LG_SG	=	16			; w : premier groupe de l'entree de gauche
LG_EG	=	18			; w : premier groupe de l'entree de droite
LG_V	=	20			; 3 longs : mots d'origine (gauche, droite, apres la droite)
LG_CT1	=	32			; u32 * : morceaux des demi-tuiles, variante 1 (groupe 0) de cette ligne
LG_CT2	=	36			; variante 2 (groupe 1)
LG_RET	=	40			; w : retouche en place
LG_TAILLE =	44
; info_t : +0 w groupes, +2 w tuile * 100 (X), +4 octet genre (0 recopie, 1 saut, 2 morceau) ; 8 octets

; adresse d'une suite de d3 groupes (1-21) de genre d1.b (0 recopie, 1 saut) -> d3, par la table d5 (sans
; branchement : ~35 cycles de moins qu'un sous-programme) ; \1 : registre d'adresse libre
	.macro	adr_suite
	lsl.w	#3,d3
	and.w	#1,d1
	add.w	d1,d1
	add.w	d1,d1
	add.w	d1,d3
	move.l	d5,\1
	move.l	(\1,d3.w),d3
	.endm

_retoucher_lignes:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),d7			; d7 = w0
	move.l	ARGS+4(sp),a5			; a5 = modes
	move.l	ARGS+8(sp),a6			; a6 = ligne
	move.l	ARGS+12(sp),a4			; a4 = plans
	move.l	ARGS+16(sp),d5			; d5 = table des suites : [n 0-21][genre 0 recopie, 1 saut] adresses
	moveq	#NG_FEN-1,d6
	add.w	d7,d6				; d6 = dernier groupe de la fenetre
	move.l	ARGS+24(sp),d4
	subq.w	#1,d4
	bmi	.rl_fin
.rl_ligne:
	tst.b	(a5)+
	beq.s	.rl_a
	move.l	ARGS+20(sp),(a4)+		; ligne B : plan vide
	lea	LG_TAILLE(a6),a6
	dbra	d4,.rl_ligne
	bra	.rl_fin
.rl_a:
	movem.l	(a6),a0-a3			; curseurs
	movem.w	LG_SG(a6),d0/d2
.rl_sav:					; gauche : entree qui contient w0 (les curseurs ne lisent que les infos)
	move.w	(a1),d1
	add.w	d0,d1
	cmp.w	d7,d1
	bgt.s	.rl_sar
	move.w	d1,d0
	addq.l	#4,a0
	addq.l	#8,a1
	bra.s	.rl_sav
.rl_sar:
	cmp.w	d7,d0
	ble.s	.rl_eav
	subq.l	#4,a0
	subq.l	#8,a1
	sub.w	(a1),d0
	bra.s	.rl_sar
.rl_eav:					; droite : entree qui contient w0 + 20
	move.w	(a3),d1
	add.w	d2,d1
	cmp.w	d6,d1
	bgt.s	.rl_ear
	move.w	d1,d2
	addq.l	#4,a2
	addq.l	#8,a3
	bra.s	.rl_eav
.rl_ear:
	cmp.w	d6,d2
	ble.s	.rl_eok
	subq.l	#4,a2
	subq.l	#8,a3
	sub.w	(a3),d2
	bra.s	.rl_ear
.rl_eok:
	tst.w	LG_RET(a6)
	beq.s	.rl_neuf
	cmp.l	LG_PSE(a6),a0			; memes entrees qu'avant : seules les valeurs rognees changent
	bne.s	.rl_remet
	cmp.l	LG_PEE(a6),a2
	beq.s	.rl_meme
.rl_remet:					; sinon remettre les mots d'origine des anciennes entrees
	move.l	a5,d1
	move.l	LG_PEE(a6),a5
	move.l	LG_V+8(a6),4(a5)
	move.l	LG_V+4(a6),(a5)
	move.l	LG_PSE(a6),a5
	move.l	LG_V(a6),(a5)
	move.l	d1,a5
.rl_neuf:
	move.l	(a0),LG_V(a6)			; mots d'origine des nouvelles
	move.l	(a2),LG_V+4(a6)
	move.l	4(a2),LG_V+8(a6)
	move.l	#_code_fin_ligne2,4(a2)
	move.w	#1,LG_RET(a6)
	movem.l	a0-a3,(a6)
.rl_meme:
	movem.w	d0/d2,LG_SG(a6)
	neg.w	d0
	add.w	d7,d0				; d0 = groupes rognes a gauche
	add.w	(a3),d2
	subq.w	#1,d2
	sub.w	d6,d2				; d2 = groupes rognes a droite
	cmp.l	a0,a2
	bne.s	.rl_deux
	move.w	(a1),d3				; une seule suite : n - gauche - droite
	sub.w	d0,d3
	sub.w	d2,d3
	move.b	4(a1),d1
	adr_suite	a1
	move.l	d3,(a0)
	bra.s	.rl_bout
.rl_deux:
	move.l	LG_V(a6),d3			; gauche : d'origine, ou rognee
	tst.w	d0
	beq.s	.rl_g
	move.b	4(a1),d1
	cmp.b	#2,d1
	bne.s	.rl_gs
	moveq	#0,d3				; morceau : demi-tuile (groupe 1)
	move.w	2(a1),d3
	move.l	LG_CT2(a6),a1
	move.l	(a1,d3.l),d3
	bra.s	.rl_g
.rl_gs:	move.w	(a1),d3
	sub.w	d0,d3
	adr_suite	a1
.rl_g:	move.l	d3,(a0)
	move.l	LG_V+4(a6),d3			; droite
	tst.w	d2
	beq.s	.rl_d
	move.b	4(a3),d1
	cmp.b	#2,d1
	bne.s	.rl_ds
	moveq	#0,d3				; morceau : demi-tuile (groupe 0)
	move.w	2(a3),d3
	move.l	LG_CT1(a6),a3
	move.l	(a3,d3.l),d3
	bra.s	.rl_d
.rl_ds:	move.w	(a3),d3
	sub.w	d2,d3
	adr_suite	a3
.rl_d:	move.l	d3,(a2)
.rl_bout:
	move.l	a0,(a4)+
	lea	LG_TAILLE(a6),a6
	dbra	d4,.rl_ligne
.rl_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void herbe_2p(const compo_t *cfg) : MUR2P (plaine.cpp) : plans 0-1 de l herbe dans le ruban du mur
;   (lignes 179-199 : 21 groupes par ligne, plans 2-3 du mur laisses) ; source : CF_BANDES comme composer_code,
;   pas entre deux lignes du fond : celui de _fond_pas_lignes
; --------------------------------------------------------------
	.globl	_herbe_2p
_herbe_2p:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3
	move.w	_fond_pas_lignes+2,d5
	ext.l	d5
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	bmi	h2_fin
	lea	CF_BANDES(a6),a6
h2_bande:
	move.w	(a6),d7
	subq.w	#1,d7
	move.l	4(a6),a4
	addq.l	#8,a6
h2_ligne:
	move.l	a4,a0
	move.l	a3,a1
	move.l	(a0),(a1)
	move.l	8(a0),8(a1)
	move.l	16(a0),16(a1)
	move.l	24(a0),24(a1)
	move.l	32(a0),32(a1)
	move.l	40(a0),40(a1)
	move.l	48(a0),48(a1)
	move.l	56(a0),56(a1)
	move.l	64(a0),64(a1)
	move.l	72(a0),72(a1)
	move.l	80(a0),80(a1)
	move.l	88(a0),88(a1)
	move.l	96(a0),96(a1)
	move.l	104(a0),104(a1)
	move.l	112(a0),112(a1)
	move.l	120(a0),120(a1)
	move.l	128(a0),128(a1)
	move.l	136(a0),136(a1)
	move.l	144(a0),144(a1)
	move.l	152(a0),152(a1)
	move.l	160(a0),160(a1)
	add.l	d5,a4
	lea	RUBAN_LIGNE(a3),a3
	dbra	d7,h2_ligne
	dbra	d2,h2_bande
h2_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void ciel_2p(const ciel2_t *c) : TITRE2P (src/ecrans.inl) : nuages du bandeau du titre, plans 0-1, par le
;   Blitter (decalage fin par le skew) ; plans 2-3 (logo) laisses. ciel2_t : w nombre de bandes, w (libre), puis par
;   bande : l source (ciel 2 plans : 40 groupes de 4 octets par ligne, groupe du premier mot), l destination (bandeau,
;   160 octets par ligne), w lignes, w decalage s (0-15 : pixels a gauche). Mode HOG, une ligne par transfert
;   (~170 cycles : la liste d'affichage attend au plus ce temps, comme objets.s).
; --------------------------------------------------------------
C2_XI	=	$ffff8a20
C2_YI	=	$ffff8a22
C2_SRC	=	$ffff8a24
C2_EM1	=	$ffff8a28
C2_DXI	=	$ffff8a2e
C2_DYI	=	$ffff8a30
C2_DST	=	$ffff8a32
C2_XC	=	$ffff8a36
C2_YC	=	$ffff8a38
C2_HOP	=	$ffff8a3a
C2_CTRL	=	$ffff8a3c
C2_SKEW	=	$ffff8a3d

	.globl	_ciel_2p
_ciel_2p:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.w	(a6),d2				; bandes
	subq.w	#1,d2
	bmi	c2_fin
	addq.l	#4,a6
	moveq	#-1,d0
	move.w	d0,C2_EM1.w
	move.w	d0,C2_EM1+2.w
	move.w	d0,C2_EM1+4.w
	move.w	#4,C2_XI.w
	move.w	#8,C2_DXI.w
	move.w	#8,C2_DYI.w			; (19 x 8 + 8 = 160)
	move.w	#20,C2_XC.w
	move.w	#$0203,C2_HOP.w			; source seule, copie
	lea	C2_YC.w,a5
	lea	C2_CTRL.w,a4
c2_bande:
	move.l	(a6)+,a0			; source
	move.l	(a6)+,a1			; destination
	move.w	(a6)+,d3			; lignes
	move.w	(a6)+,d4			; s
	beq.s	c2_s0
	moveq	#16,d5
	sub.w	d4,d5
	or.w	#$80,d5				; FXSR, skew 16 - s : (mot j << s) | (mot j + 1 >> 16 - s)
	move.w	#80,d6				; 21 lectures : 20 x 4 + 80 = 160
	bra.s	c2_plans
c2_s0:	moveq	#0,d5
	move.w	#84,d6				; 20 lectures : 19 x 4 + 84
c2_plans:
	move.b	d5,C2_SKEW.w
	move.w	d6,C2_YI.w
	moveq	#1,d7				; plan 0, puis 1
c2_plan:
	move.l	a0,C2_SRC.w
	move.l	a1,C2_DST.w
	move.w	d3,d1
	subq.w	#1,d1
c2_ligne:
	move.w	#1,(a5)
	move.b	#$c0,(a4)			; HOG, une ligne (les adresses continuent)
	dbra	d1,c2_ligne
	addq.l	#2,a0
	addq.l	#2,a1
	dbra	d7,c2_plan
	dbra	d2,c2_bande
c2_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void *ciel_objet(u8 *dst, const u16 *d, long h) : TITRE2P : lune ou dirigeable derriere les nuages (plans 0-1
;   du bandeau, seulement sur le bleu du ciel), h lignes a partir de dst (160 octets par ligne). Par ligne : n, e0, e1
;   (bits de la valeur du bleu : 0 ou $ffff), puis n groupes : octet dans la ligne, masque, plan 0, plan 1. Rend
;   l'adresse apres les donnees de l'objet.
; --------------------------------------------------------------
	.globl	_ciel_objet
_ciel_objet:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a2
	move.l	ARGS+4(sp),a0
	move.l	ARGS+8(sp),d6
	subq.w	#1,d6
	bmi.s	co_fin
co_ligne:
	move.w	(a0)+,d5
	move.w	(a0)+,d4			; e0
	move.w	(a0)+,d3			; e1
	subq.w	#1,d5
	bmi.s	co_suite
co_groupe:
	move.w	(a0)+,d0
	lea	(a2,d0.w),a1
	move.w	(a1),d0				; plans 0-1 des nuages
	move.w	2(a1),d1
	move.w	d0,d2				; m = masque & (pixels de la valeur du bleu)
	eor.w	d4,d2
	move.w	d1,d7
	eor.w	d3,d7
	or.w	d7,d2
	not.w	d2
	and.w	(a0)+,d2
	move.w	(a0)+,d7			; p ^= (p ^ objet) & m
	eor.w	d0,d7
	and.w	d2,d7
	eor.w	d7,d0
	move.w	d0,(a1)+
	move.w	(a0)+,d7
	eor.w	d1,d7
	and.w	d2,d7
	eor.w	d7,d1
	move.w	d1,(a1)
	dbra	d5,co_groupe
co_suite:
	lea	160(a2),a2
	dbra	d6,co_ligne
co_fin:
	move.l	a0,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void plans23(const plans23_t *p) : T2_ARBRE (src/ecrans.inl) : plans 2-3 d'un rectangle d'une copie du fond
;   (fond0b, 320 octets par ligne), par le Blitter : copie decalee de s pixels vers la droite (source a 2 plans, un
;   groupe vide de chaque cote : FXSR) ou mise a zero (op 0). plans23_t : l source (groupe precedant le premier mot),
;   l destination (plan 2 du premier groupe), w lignes, w mots par ligne et par plan (n), w s, w octets par ligne de la
;   source, w op (0 zero, 3 copie). HOG, une ligne par transfert (comme objets.s).
; --------------------------------------------------------------
P23_SRC	=	0
P23_DST	=	4
P23_N	=	8
P23_MOTS =	10
P23_S	=	12
P23_SPAS =	14
P23_OP	=	16

	.globl	_plans23
_plans23:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.w	P23_MOTS(a6),d3			; n
	ble	p23_fin
	move.w	P23_N(a6),d4
	ble	p23_fin
	moveq	#-1,d0
	move.w	d0,C2_EM1.w
	move.w	d0,C2_EM1+2.w
	move.w	d0,C2_EM1+4.w
	move.w	#4,C2_XI.w
	move.w	P23_SPAS(a6),d0			; source : n + 1 lectures, n x 4 octets avant le saut de ligne
	move.w	d3,d1
	add.w	d1,d1
	add.w	d1,d1
	sub.w	d1,d0
	move.w	d0,C2_YI.w
	move.w	#8,C2_DXI.w
	move.w	#320+8,d0			; destination : 320 - 8 (n - 1)
	move.w	d3,d1
	lsl.w	#3,d1
	sub.w	d1,d0
	move.w	d0,C2_DYI.w
	move.w	d3,C2_XC.w
	move.w	P23_S(a6),d0
	or.w	#$80,d0				; FXSR, skew s
	move.b	d0,C2_SKEW.w
	tst.w	P23_OP(a6)
	beq.s	p23_zero
	move.w	#$0203,C2_HOP.w			; source seule, copie
	bra.s	p23_go
p23_zero:
	move.w	#$0000,C2_HOP.w			; zero (ni source ni destination lues)
p23_go:
	move.l	P23_SRC(a6),a0
	move.l	P23_DST(a6),a1
	lea	C2_YC.w,a5
	lea	C2_CTRL.w,a4
	moveq	#1,d7				; plan 2, puis 3
p23_plan:
	move.l	a0,C2_SRC.w
	move.l	a1,C2_DST.w
	move.w	d4,d1
	subq.w	#1,d1
p23_ligne:
	move.w	#1,(a5)
	move.b	#$c0,(a4)
	dbra	d1,p23_ligne
	addq.l	#2,a0
	addq.l	#2,a1
	dbra	d7,p23_plan
p23_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void arbre_haut(const haut_t *p) : T2_ARBRE (src/ecrans.inl) : haut du grand arbre dans le bandeau du titre
;   (lignes au-dessus de t2_h : nuages dans les plans 0-1, logo dans les plans 2-3), derriere le logo : la ou le logo est
;   transparent, plans 2-3 = l'arbre (valeur w), plans 0-1 a zero (places 4, 8, 12 : les couleurs de l'arbre). haut_t :
;   l source (groupe precedant le premier mot : plan 2, plan 3), l destination (premier groupe, ligne 0), w lignes,
;   w groupes, w s (decalage vers la droite), w octets par ligne de la source.
; --------------------------------------------------------------
H_SRC	=	0
H_DST	=	4
H_N	=	8
H_G	=	10
H_S	=	12
H_SPAS	=	14

	.globl	_arbre_haut
_arbre_haut:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	H_SRC(a6),a4
	move.l	H_DST(a6),a5
	move.w	H_S(a6),d5
	move.w	H_N(a6),a2			; lignes
	bra.s	ah_test
ah_ligne:
	move.l	a4,a0
	move.l	a5,a1
	move.w	(a0)+,d2			; groupe precedent : en haut des registres
	move.w	(a0)+,d3
	swap	d2
	swap	d3
	move.w	H_G(a6),d4
	subq.w	#1,d4
	bmi.s	ah_suite
ah_groupe:
	move.w	(a0)+,d2
	move.w	(a0)+,d3
	move.l	d2,d6				; groupe sans pixel de l'arbre (ce groupe et le precedent vides) : rien
	or.l	d3,d6
	beq.s	ah_vide
	move.w	4(a1),d0			; logo
	move.w	6(a1),d1
	move.w	d0,d7
	or.w	d1,d7
	not.w	d7				; ~ logo
	move.l	d2,d6
	lsr.l	d5,d6
	and.w	d7,d6				; arbre (plan 2) hors du logo
	or.w	d6,d0
	move.w	d6,a3
	move.l	d3,d6
	lsr.l	d5,d6
	and.w	d7,d6
	or.w	d6,d1
	move.w	a3,d7
	or.w	d6,d7
	not.w	d7				; ~ (pixels de l'arbre affiches)
	and.w	d7,(a1)
	and.w	d7,2(a1)
	move.w	d0,4(a1)
	move.w	d1,6(a1)
ah_vide:
	addq.l	#8,a1
	swap	d2
	swap	d3
	dbra	d4,ah_groupe
ah_suite:
	add.w	H_SPAS(a6),a4
	lea	160(a5),a5
ah_test:
	move.w	a2,d0
	subq.w	#1,a2
	tst.w	d0
	bgt.s	ah_ligne
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void masquer_01(u8 *bande, const u16 *liste) : T2_DEVANT (src/ecrans.inl) : plans 0-1 a zero sous le gros
;   dirigeable (devant les nuages). liste : n, puis n x (w octet dans le bandeau, l masque des plans 0-1).
; --------------------------------------------------------------
	.globl	_masquer_01
_masquer_01:
	move.l	4(sp),a1
	move.l	8(sp),a0
	move.w	(a0)+,d1
	subq.w	#1,d1
	bmi.s	m01_fin
m01_groupe:
	move.w	(a0)+,d0
	move.l	(a0)+,d2
	and.l	d2,(a1,d0.w)
	dbra	d1,m01_groupe
m01_fin:
	rts

; --------------------------------------------------------------
; void herbe_2p_blit(const compo_t *cfg) : comme herbe_2p (plans 0-1 de l'herbe dans le ruban du mur, 21 groupes par
;   ligne), par le Blitter : un plan a la fois, HOG une ligne par transfert (21 mots, ~170 cycles : comme objets.s).
; --------------------------------------------------------------
	.globl	_herbe_2p_blit
_herbe_2p_blit:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	CF_DST(a6),a3			; destination de la bande
	move.w	CF_NBANDES(a6),d2
	subq.w	#1,d2
	bmi	hb_fin
	moveq	#-1,d0
	move.w	d0,C2_EM1.w
	move.w	d0,C2_EM1+2.w
	move.w	d0,C2_EM1+4.w
	move.w	#8,C2_XI.w
	move.w	_fond_pas_lignes+2,d0
	sub.w	#20*8,d0			; source : 20 x 8 + (pas - 160)
	move.w	d0,C2_YI.w
	move.w	#8,C2_DXI.w
	move.w	#RUBAN_LIGNE-(20*8),C2_DYI.w	; (RMAC : de gauche a droite, parentheses)
	move.w	#NG_FEN,C2_XC.w
	move.w	#$0203,C2_HOP.w			; source seule, copie
	clr.b	C2_SKEW.w
	lea	CF_BANDES(a6),a6
	lea	C2_YC.w,a5
	lea	C2_CTRL.w,a4
hb_bande:
	move.w	(a6),d3				; lignes
	move.l	4(a6),a0			; source
	addq.l	#8,a6
	move.l	a3,a1
	moveq	#1,d7				; plan 0, puis 1
hb_plan:
	move.l	a0,C2_SRC.w
	move.l	a1,C2_DST.w
	move.w	d3,d1
	subq.w	#1,d1
hb_ligne:
	move.w	#1,(a5)
	move.b	#$c0,(a4)
	dbra	d1,hb_ligne
	addq.l	#2,a0
	addq.l	#2,a1
	dbra	d7,hb_plan
	move.w	d3,d0
	mulu.w	#RUBAN_LIGNE,d0
	add.l	d0,a3
	dbra	d2,hb_bande
hb_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void fond_2p_blit(const run_t *r, long n) : prototype PP2P (plaine.cpp) : plans 0-1 du fond dans le ruban, n suites de
;   lignes (run_t : l destination (groupe w0 de la premiere ligne), l source (sa bande, version et groupe), w lignes,
;   w libre), 21 groupes par ligne, par le Blitter (un plan a la fois, HOG une ligne par transfert, comme herbe_2p_blit)
; --------------------------------------------------------------
	.globl	_fond_2p_blit
_fond_2p_blit:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a6
	move.l	ARGS+4(sp),d2
	subq.w	#1,d2
	bmi	fb_fin
	moveq	#-1,d0
	move.w	d0,C2_EM1.w
	move.w	d0,C2_EM1+2.w
	move.w	d0,C2_EM1+4.w
	move.w	#8,C2_XI.w
	move.w	_fond_pas_lignes+2,d0
	sub.w	#20*8,d0
	move.w	d0,C2_YI.w
	move.w	#8,C2_DXI.w
	move.w	#RUBAN_LIGNE-(20*8),C2_DYI.w
	move.w	#NG_FEN,C2_XC.w
	move.w	#$0203,C2_HOP.w
	clr.b	C2_SKEW.w
	lea	C2_YC.w,a5
	lea	C2_CTRL.w,a4
fb_suite:
	move.l	(a6)+,a1			; destination
	move.l	(a6)+,a0			; source
	move.w	(a6)+,d3			; lignes
	addq.l	#2,a6
	moveq	#1,d7				; plan 0, puis 1
fb_plan:
	move.l	a0,C2_SRC.w
	move.l	a1,C2_DST.w
	move.w	d3,d1
	subq.w	#1,d1
fb_ligne:
	move.w	#1,(a5)
	move.b	#$c0,(a4)
	dbra	d1,fb_ligne
	addq.l	#2,a0
	addq.l	#2,a1
	dbra	d7,fb_plan
	dbra	d2,fb_suite
fb_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; --------------------------------------------------------------
; void dirigeable_2p(const dirig_t *p) : T2_MOBILE (src/ecrans.inl) : le gros dirigeable mobile dans le bandeau d'un
;   tampon, apres les nuages. Pour chaque groupe : A = plans 2-3 du dirigeable (decale au pixel), L = plans 2-3 du logo
;   seul ; m = pixels du dirigeable hors du logo ; plans 2-3 = L | (A & m), plans 0-1 (nuages) &= ~m. Les plans 2-3
;   valent deja L partout (rectangle precedent remis par l'appelant) : groupes sans pixel visible sautes.
;   dirig_t : dst.l (bandeau, premier groupe), logo.l (L, meme groupe), src.l (A), h.w, n.w (groupes par ligne),
;   dsaut.w, lsaut.w, ssaut.w (octets a ajouter en fin de ligne)
; --------------------------------------------------------------
DG_DST		=	0
DG_LOGO		=	4
DG_SRC		=	8
DG_H		=	12
DG_N		=	14
DG_DSAUT	=	16
DG_LSAUT	=	18
DG_SSAUT	=	20
	.globl	_dirigeable_2p
_dirigeable_2p:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	40(sp),a4
	move.l	DG_DST(a4),a0
	move.l	DG_LOGO(a4),a2
	move.l	DG_SRC(a4),a1
	move.w	DG_H(a4),d6
	subq.w	#1,d6
	bmi	dg_fin
	move.w	DG_N(a4),d7
	subq.w	#1,d7
	bmi	dg_fin
dg_ligne:
	move.w	d7,d5
dg_groupe:
	move.l	(a1)+,d0			; A
	beq.s	dg_vide
	move.l	(a2)+,d1			; L
	move.l	d0,d2
	swap	d2
	or.w	d0,d2				; pixels du dirigeable
	move.l	d1,d3
	swap	d3
	or.w	d1,d3
	not.w	d3				; hors du logo
	and.w	d3,d2				; m
	beq.s	dg_cache
	move.w	d2,d3
	swap	d3
	move.w	d2,d3				; m:m
	and.l	d3,d0
	or.l	d1,d0
	move.l	d0,4(a0)			; plans 2-3
	not.l	d3
	and.l	d3,(a0)				; plans 0-1
dg_cache:
	addq.l	#8,a0
	dbra	d5,dg_groupe
	bra.s	dg_finl
dg_vide:
	addq.l	#4,a2
	addq.l	#8,a0
	dbra	d5,dg_groupe
dg_finl:
	add.w	DG_DSAUT(a4),a0
	add.w	DG_LSAUT(a4),a2
	add.w	DG_SSAUT(a4),a1
	dbra	d6,dg_ligne
dg_fin:
	movem.l	(sp)+,d2-d7/a2-a4
	rts

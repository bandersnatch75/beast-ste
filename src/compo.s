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
NG_FEN		=	21	; groupes de la fenetre d un ruban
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
	lea	FOND_LIGNE(a4),a4
	lea	RUBAN_LIGNE(a3),a3
	dbra	d7,cl_ligne
	dbra	d2,cl_bande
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

_retoucher_lignes:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),d7			; d7 = w0
	move.l	ARGS+4(sp),a5			; a5 = modes
	move.l	ARGS+8(sp),a6			; a6 = ligne
	move.l	ARGS+12(sp),a4			; a4 = plans
	move.l	ARGS+16(sp),d5			; d5 = code_saut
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
	bsr.s	.rl_adr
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
	bsr.s	.rl_adr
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
	bsr.s	.rl_adr
.rl_d:	move.l	d3,(a2)
.rl_bout:
	move.l	a0,(a4)+
	lea	LG_TAILLE(a6),a6
	dbra	d4,.rl_ligne
.rl_fin:
	movem.l	(sp)+,d2-d7/a2-a6
	rts
; adresse d'une suite de d3 groupes (1-21) de genre d1 (0 recopie, 1 saut) -> d3
.rl_adr:
	tst.b	d1
	bne.s	.rl_saut
	neg.w	d3
	add.w	#NG_FEN,d3
	add.w	d3,d3
	add.w	d3,d3
	ext.l	d3
	add.l	#_code_copie2,d3
	rts
.rl_saut:
	subq.w	#1,d3				; (n - 1) * 12
	move.w	d3,d1
	add.w	d3,d3
	add.w	d1,d3
	add.w	d3,d3
	add.w	d3,d3
	ext.l	d3
	add.l	d5,d3
	rts

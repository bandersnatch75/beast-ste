; recette.i - moteur des recettes du convertisseur (tools-py/recette_ste.py : le format et le modele de chaque operation ;
; docs/byod-ste.md) : a6 = bytecode, a5 = source courante. rc_flush_hook : appele avec a0 = donnees, d0.l = longueur ;
; rc_fin_hook : appele a la fin d'une sortie (d7.w = son rang).

RC_OB		equ	32768		; tampon de sortie
RC_IMG		equ	$24000		; image : 672 x 200 au plus (rc_img2 ; rc_img : RC_IMGG)
RC_IMGG		equ	$40000		; le grand tampon : 640 x 400 (le tableau). Les operations echangent rc_img et rc_img2 (flip,
				;  crop, boite...) : rc_vide prend le grand pour une image qui ne tient pas dans le petit
				;  (jusqu'au 2026-11-26 : selon la parite des echanges, le tableau debordait ; vu en
				;  ajoutant OBJ2P.BIN a la recette)
RC_SAUVE	equ	$10000
RC_COLS		equ	$8000
RC_RVB		equ	$38400		; reduction : 320 x 240 x 3 (230400 octets ; $38000 jusqu au 2026-11-26 : 1 Ko de debordement)
RC_COU		equ	$14000
RC_UNIQ_MAX	equ	8192
RC_HB		equ	12		; bits du hachage des morceaux

	section	text

; a0 = bytecode -> d0.l = 0, ou l'adresse d'un message
rc_run:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	sp,rc_sp
	move.w	#-1,rc_rc_k
	bsr	op_morceau_suivant
	move.w	#-1,rc_cur_sp
	move.w	#-1,rc_out_n
.op:	move.w	(a6)+,d0
	cmp.w	#RC_NOPS,d0
	bhs	.mauv
	add.w	d0,d0
	add.w	d0,d0
	lea	rc_ops(pc),a0
	move.l	(a0,d0.w),a0
	jsr	(a0)
	bra.s	.op
.mauv:	lea	rc_t_op(pc),a0
	move.l	a0,d0
	bra.s	rc_sortir
rc_sortir:
	move.l	rc_sp,sp
	movem.l	(sp)+,d1-d7/a0-a6
	rts
; (d0.l = message)
rc_echec:
	bra	rc_sortir

; le morceau suivant du bytecode, decompresse -> a6
op_morceau_suivant:
	addq.w	#1,rc_rc_k
	move.w	rc_rc_k,d0
	lsl.w	#2,d0
	lea	rc_chunks,a0
	move.l	(a0,d0.w),a0
	add.l	#rc_code,a0
	move.l	rc_rc,a1
	move.l	a1,a6
; a0 = flux lzm (en-tete compris), a1 = sortie
rc_depack:
	movem.l	d0-d4/a0-a2,-(sp)
	addq.l	#4,a0
	move.l	(a0)+,d4		; taille
	addq.l	#4,a0
	add.l	a1,d4
.t:	cmp.l	a1,d4
	bls.s	.f
	moveq	#0,d0
	move.w	(a0)+,d0
	move.w	d0,d1
	lsr.w	#8,d0
	and.w	#255,d1
	cmp.w	#255,d0
	bne.s	.lb
.le:	moveq	#0,d2
	move.w	(a0)+,d2
	add.l	d2,d0
	cmp.w	#-1,d2
	beq.s	.le
.lb:	subq.l	#1,d0
	bmi.s	.nl
.l:	move.w	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.l
.nl:	cmp.l	a1,d4
	bls.s	.f
	moveq	#0,d3
	move.w	(a0)+,d3
	moveq	#0,d0
	move.w	d1,d0
	cmp.w	#255,d0
	bne.s	.mb
.me:	moveq	#0,d2
	move.w	(a0)+,d2
	add.l	d2,d0
	cmp.w	#-1,d2
	beq.s	.me
.mb:	addq.l	#1,d0
	add.l	d3,d3
	move.l	a1,a2
	sub.l	d3,a2
.c:	move.w	(a2)+,(a1)+
	subq.l	#1,d0
	bpl.s	.c
	bra.s	.t
.f:	movem.l	(sp)+,d0-d4/a0-a2
	rts

rc_ops:
	dc.l	op_fin,op_out,op_src,op_copie,op_zero,op_lit,op_couls,op_mauv,op_mauv,op_mauv
	dc.l	op_plan,op_spr,op_flip,op_crop,op_boite,op_lut,op_lutr,op_sauve,op_reprend
	dc.l	op_plans,op_masque,op_mp,op_bande,op_police,op_coult,op_reduit,op_proche,op_sprites,op_mots,op_efface
	dc.l	op_tuiles,op_paires,op_ttp,op_codep,op_carter,op_remplir,op_tts,op_codes,op_pic_mur,op_libere
	dc.l	op_double,op_blocs,op_tdp,op_ctab,op_tds,op_lmask,op_cdeb
	dc.l	op_rvb,op_pcs,op_si_bmp,op_bmp,op_saute,op_morceau_suivant,op_reduit_o,op_pcsx
	dc.l	op_trame,op_pp2p,op_pcsp,op_reech
RC_NOPS		equ	59
op_mauv:
	lea	rc_t_op(pc),a0
	move.l	a0,d0
	bra	rc_echec

rc_t_op:	dc.b	"unknown operation in the recipe",13,10,0
	even

; --- sorties -----------------------------------------------------------------------------------------------------
op_fin:	bsr	rc_fin_out
	moveq	#0,d0
	bra	rc_sortir

op_out:	bsr	rc_fin_out
	move.w	(a6)+,rc_out_n
	clr.l	rc_ob_n
	clr.l	rc_total
	move.l	#0,rc_somme
	rts

rc_fin_out:
	tst.w	rc_out_n
	bmi.s	.r
	bsr	rc_vider
	move.w	rc_out_n,d7
	move.l	rc_fin_hook,a0
	jsr	(a0)
.r:	rts

rc_vider:
	movem.l	d0-d3/a0-a2,-(sp)
	move.l	rc_ob_n,d0
	beq.s	.f
	add.l	d0,rc_total
	move.l	rc_ob,a0
	move.l	d0,d1			; somme : rol.l #5 + octet
	move.l	rc_somme,d2
	subq.l	#1,d1
	moveq	#0,d3
	move.l	a0,a1
.s:	move.b	(a1)+,d3
	rol.l	#5,d2
	add.l	d3,d2
	dbra	d1,.s			; (au plus RC_OB)
	move.l	d2,rc_somme
	move.l	rc_flush_hook,a1
	jsr	(a1)
	clr.l	rc_ob_n
.f:	movem.l	(sp)+,d0-d3/a0-a2
	rts

; a0 = donnees, d0.l = longueur (preserve a5-a6, d7)
rc_emit:
	movem.l	d0-d2/a0-a1,-(sp)
	move.l	d0,d2
.b:	tst.l	d2
	beq.s	.f
	move.l	#RC_OB,d1
	sub.l	rc_ob_n,d1
	bne.s	.pl
	bsr	rc_vider
	move.l	#RC_OB,d1
.pl:	cmp.l	d2,d1
	bls.s	.m
	move.l	d2,d1
.m:	sub.l	d1,d2
	move.l	rc_ob,a1
	add.l	rc_ob_n,a1
	add.l	d1,rc_ob_n
	subq.w	#1,d1
.c:	move.b	(a0)+,(a1)+
	dbra	d1,.c
	bra.s	.b
.f:	movem.l	(sp)+,d0-d2/a0-a1
	rts

; d0.w : un mot en sortie
rc_emitw:
	move.l	a1,-(sp)
	cmp.l	#RC_OB-2,rc_ob_n
	bls.s	.p
	bsr	rc_vider
.p:	move.l	rc_ob,a1
	add.l	rc_ob_n,a1
	addq.l	#2,rc_ob_n
	move.w	d0,-(sp)
	move.b	(sp),(a1)+
	move.w	(sp)+,d0
	move.b	d0,(a1)
	move.l	(sp)+,a1
	rts

; d0.l octets nuls
rc_zero:
	movem.l	d0-d2/a1,-(sp)
	move.l	d0,d2
.b:	tst.l	d2
	beq.s	.f
	move.l	#RC_OB,d1
	sub.l	rc_ob_n,d1
	bne.s	.pl
	bsr	rc_vider
	move.l	#RC_OB,d1
.pl:	cmp.l	d2,d1
	bls.s	.m
	move.l	d2,d1
.m:	sub.l	d1,d2
	move.l	rc_ob,a1
	add.l	rc_ob_n,a1
	add.l	d1,rc_ob_n
	subq.w	#1,d1
.c:	clr.b	(a1)+
	dbra	d1,.c
	bra.s	.b
.f:	movem.l	(sp)+,d0-d2/a1
	rts

op_zero:
	move.l	(a6)+,d0
	bra	rc_zero

op_lit:	moveq	#0,d0
	move.w	(a6)+,d0
	move.l	a6,a0
	bsr	rc_emit
	addq.l	#1,d0
	bclr	#0,d0
	add.l	d0,a6
	rts

op_copie:
	move.l	(a6)+,a0
	add.l	a5,a0
	move.l	(a6)+,d0
	bra	rc_emit

op_blocs:
	move.l	(a6)+,a2
	add.l	a5,a2
	move.w	(a6)+,d3		; n
	move.w	(a6)+,d4		; longueur
	move.w	(a6)+,d5		; pas
	move.w	(a6)+,d6		; nuls
	subq.w	#1,d3
.b:	move.l	a2,a0
	moveq	#0,d0
	move.w	d4,d0
	bsr	rc_emit
	moveq	#0,d0
	move.w	d6,d0
	bsr	rc_zero
	add.w	d5,a2
	dbra	d3,.b
	rts

; d0.w $0RGB (bits de poids fort gardes) -> mot du STE
rc_ste:
	move.w	d1,-(sp)
	move.w	d0,d1
	and.w	#$f000,d1
	move.w	d1,-(sp)
	move.w	d0,d1
	lsr.w	#1,d1
	and.w	#$777,d1
	lsl.w	#3,d0
	and.w	#$888,d0
	or.w	d1,d0
	or.w	(sp)+,d0
	move.w	(sp)+,d1
	rts

op_couls:
	move.l	(a6)+,a2
	add.l	a5,a2
	move.w	(a6)+,d3
	move.w	(a6)+,d4
	subq.w	#1,d3
.c:	move.b	(a2),d0
	lsl.w	#8,d0
	move.b	1(a2),d0
	bsr	rc_ste
	bsr	rc_emitw
	add.w	d4,a2
	dbra	d3,.c
	rts

; --- sources -----------------------------------------------------------------------------------------------------
op_src:	move.w	(a6)+,d0
	move.w	(a6)+,d1
rc_source:
	cmp.w	rc_cur_sp,d0
	bne.s	.ch
	cmp.w	rc_cur_i,d1
	beq.s	.r
.ch:	move.w	d0,rc_cur_sp
	move.w	d1,rc_cur_i
	cmp.w	#2,d0
	beq	rc_etat
	cmp.w	#1,d0
	beq.s	.piece
	move.w	d1,d2			; fichier de la table
	and.w	#255,d2
	cmp.w	#256,d1
	bhs.s	.d1
	bsr	cv_unpfile
	beq.s	.perdu
.cp:	move.l	rc_fich,a5		; (la lecture suivante d'un disque ecraserait les donnees)
	move.l	a5,a1
	subq.l	#1,d0
.c:	move.b	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.c
.r:	rts
.d1:	moveq	#0,d0
	move.w	d2,d0
	lsl.l	#3,d0
	add.l	cv_table,d0
	move.l	cv_mem_game,a0
	moveq	#1,d1
	move.l	cv_tmp,a1
	bsr	cv_entry
	tst.l	d0
	bne.s	.cp
.perdu:	lea	cv_t_state,a0
	move.l	a0,d0
	bra	rc_echec
.piece:	move.w	d1,d0
	move.l	cv_tmp,a1
	bsr	cv_lpiece
	tst.l	d0
	beq.s	.perdu
	bra.s	.cp

; d1.w = etat : dans une des places, lu dans son fichier du dossier de travail
rc_etat:
	moveq	#RC_PLACES-1,d2
	lea	rc_pl_i,a0
.k:	cmp.w	(a0)+,d1
	beq.s	.ok
	dbra	d2,.k
	move.w	rc_pl_der,d2		; la plus ancienne (une place peut etre rendue : tuiles)
.uu:	addq.w	#1,d2
	cmp.w	#RC_PLACES,d2
	blo.s	.u
	moveq	#0,d2
.u:	move.w	d2,d0
	lsl.w	#2,d0
	lea	rc_pl_a,a0
	tst.l	(a0,d0.w)
	beq.s	.uu
	move.w	d2,rc_pl_der
	move.w	d2,d0
	add.w	d0,d0
	lea	rc_pl_i,a0
	move.w	d1,(a0,d0.w)
	add.w	d0,d0
	lea	rc_pl_a,a0
	move.l	(a0,d0.w),a5
	move.w	d1,d0
	move.l	a5,a0
	move.l	rc_st_hook,a1
	jsr	(a1)
	tst.l	d0
	bne	rc_echec
	rts
.ok:	sub.w	#RC_PLACES-1,d2
	neg.w	d2
	add.w	d2,d2
	add.w	d2,d2
	lea	rc_pl_a,a0
	move.l	(a0,d2.w),a5
	rts

; --- images ------------------------------------------------------------------------------------------------------
; efface l'image (dimensions d0.w, d1.w)
rc_vide:
	move.w	d0,rc_w
	move.w	d1,rc_h
	mulu.w	d1,d0
	cmp.l	#RC_IMG,d0		; (plus grande que le petit tampon : dans le grand)
	bls.s	.p
	move.l	rc_img,a0
	cmp.l	rc_img_g,a0
	beq.s	.p
	move.l	rc_img2,rc_img
	move.l	a0,rc_img2
.p:	move.l	rc_img,a0
	addq.l	#3,d0
	lsr.l	#2,d0
	subq.l	#1,d0
.c:	clr.l	(a0)+
	subq.l	#1,d0
	bpl.s	.c
	rts

op_plan:
	move.l	(a6)+,a2		; decalage
	add.l	a5,a2
	move.w	(a6)+,d0		; w
	move.w	(a6)+,d1		; h
	bsr	rc_vide
	move.w	(a6)+,d3		; plans
	move.w	(a6)+,d4		; octets par ligne de la source
	move.l	(a6)+,d5		; pas d'un plan
	moveq	#1,d6			; bit du plan
	subq.w	#1,d3
.pl:	move.l	a2,a3
	move.l	rc_img,a1
	move.w	rc_h,d2
	subq.w	#1,d2
.y:	move.l	a3,a0
	move.w	rc_w,d7
	lsr.w	#3,d7
	subq.w	#1,d7
.x:	move.b	(a0)+,d0
	beq.s	.nul
	moveq	#7,d1
.b:	add.b	d0,d0
	bcc.s	.n
	or.b	d6,(a1)
.n:	addq.l	#1,a1
	dbra	d1,.b
	dbra	d7,.x
	bra.s	.fx
.nul:	addq.l	#8,a1
	dbra	d7,.x
.fx:	add.w	d4,a3
	dbra	d2,.y
	add.l	d5,a2
	add.b	d6,d6
	dbra	d3,.pl
	rts

op_spr:	move.l	(a6)+,d3		; decalage
	move.w	(a6)+,d4		; bandes
	move.w	(a6)+,rc_p1		; pas d'une bande
	move.w	(a6)+,d5		; sprites
	move.w	(a6)+,rc_p2		; pas d'un sprite attache
	move.w	(a6)+,d1		; lignes
	move.w	d4,d0
	lsl.w	#4,d0
	bsr	rc_vide
	clr.w	rc_q1			; bande
.b:	moveq	#0,d6			; sprite
	move.l	d3,a2
	add.l	a5,a2
.k:	move.l	a2,a0
	move.l	rc_img,a1
	move.w	rc_q1,d0
	lsl.w	#4,d0
	add.w	d0,a1
	move.w	rc_h,d2
	subq.w	#1,d2
.y:	move.b	(a0)+,d0
	lsl.w	#8,d0
	move.b	(a0)+,d0
	move.b	(a0)+,d1
	lsl.w	#8,d1
	move.b	(a0)+,d1
	moveq	#15,d7
.x:	moveq	#0,d4
	add.w	d1,d1
	addx.w	d4,d4
	add.w	d0,d0
	addx.w	d4,d4
	lsl.b	d6,d4
	lsl.b	d6,d4
	or.b	d4,(a1)+
	dbra	d7,.x
	lea	-16(a1),a1
	add.w	rc_w,a1
	dbra	d2,.y
	add.w	rc_p2,a2
	addq.w	#1,d6
	cmp.w	d5,d6
	blo.s	.k
	add.w	rc_p1,d3
	bcc.s	.h
	add.l	#$10000,d3
.h:	addq.w	#1,rc_q1
	move.w	rc_w,d0
	lsr.w	#4,d0
	cmp.w	rc_q1,d0
	bhi.s	.b
	rts

op_flip:
	move.l	rc_img,a0
	move.w	rc_h,d2
	subq.w	#1,d2
.y:	move.w	rc_w,d0
	lea	(a0,d0.w),a1
	move.l	a1,a2
	lsr.w	#1,d0
	subq.w	#1,d0
.x:	move.b	-(a1),d1
	move.b	(a0),(a1)
	move.b	d1,(a0)+
	dbra	d0,.x
	move.l	a2,a0
	dbra	d2,.y
	rts

; les deux images echangees
rc_echange:
	move.l	rc_img,d0
	move.l	rc_img2,rc_img
	move.l	d0,rc_img2
	rts

op_crop:
	move.w	(a6)+,d2		; x
	move.w	(a6)+,d3		; y
	move.w	(a6)+,d4		; w
	move.w	(a6)+,d5		; h
	move.w	rc_w,d6			; largeur, hauteur d'avant
	move.w	rc_h,d7
	bsr	rc_echange
	move.w	d4,d0
	move.w	d5,d1
	bsr	rc_vide
	move.l	rc_img,a1
	move.l	rc_img2,a2
	move.w	d3,d0
	mulu.w	d6,d0
	add.l	d0,a2
	add.w	d2,a2
	move.w	d5,d1
	subq.w	#1,d1
.y:	cmp.w	d7,d3
	bhs.s	.f
	move.l	a2,a0
	move.l	a1,-(sp)
	move.w	d4,d0
	subq.w	#1,d0
	move.w	d2,-(sp)
.x:	cmp.w	d6,d2
	bhs.s	.fx
	move.b	(a0)+,(a1)+
	addq.w	#1,d2
	dbra	d0,.x
.fx:	move.w	(sp)+,d2
	move.l	(sp)+,a1
	add.w	d4,a1
	add.w	d6,a2
	addq.w	#1,d3
	dbra	d1,.y
.f:	rts

op_boite:
	move.w	(a6)+,d4		; w
	move.w	(a6)+,d5		; h
	move.w	(a6)+,d2		; x
	move.w	(a6)+,d3		; y
	move.w	rc_w,d6
	move.w	rc_h,d7
	bsr	rc_echange
	move.w	d4,d0
	move.w	d5,d1
	bsr	rc_vide
	move.l	rc_img,a1
	move.w	d3,d0
	mulu.w	d4,d0
	add.l	d0,a1
	add.w	d2,a1
	move.l	rc_img2,a0
	subq.w	#1,d7
.y:	move.l	a1,a2
	move.w	d6,d0
	subq.w	#1,d0
.x:	move.b	(a0)+,(a2)+
	dbra	d0,.x
	add.w	d4,a1
	dbra	d7,.y
	rts

op_efface:
	move.w	(a6)+,d2
	move.w	(a6)+,d3
	move.w	(a6)+,d4
	move.w	(a6)+,d5
	move.l	rc_img,a1
	move.w	d3,d0
	mulu.w	rc_w,d0
	add.l	d0,a1
	add.w	d2,a1
	subq.w	#1,d5
.y:	move.l	a1,a0
	move.w	d4,d0
	subq.w	#1,d0
.x:	clr.b	(a0)+
	dbra	d0,.x
	add.w	rc_w,a1
	dbra	d5,.y
	rts

op_double:
	move.w	rc_w,d6
	move.w	rc_h,d7
	bsr	rc_echange
	move.w	d6,d0
	add.w	d0,d0
	move.w	d7,d1
	bsr	rc_vide
	move.l	rc_img,a1
	move.l	rc_img2,a0
	subq.w	#1,d7
.y:	move.w	d6,d0
	subq.w	#1,d0
	move.l	a1,a2
	add.w	d6,a2
.x:	move.b	(a0),(a1)+
	move.b	(a0)+,(a2)+
	dbra	d0,.x
	move.l	a2,a1
	dbra	d7,.y
	rts

; (a6)+ : n, puis n mots -> rc_lut (256 octets)
rc_table:
	lea	rc_lut,a0
	moveq	#63,d0
.c:	clr.l	(a0)+
	dbra	d0,.c
	lea	rc_lut,a0
	move.w	d1,d0
	subq.w	#1,d0
.t:	addq.l	#1,a6
	move.b	(a6)+,(a0)+
	dbra	d0,.t
	rts

op_lut:	move.w	(a6)+,d1
	bsr	rc_table
	lea	rc_lut,a1
	move.l	rc_img,a0
	moveq	#0,d1
	move.w	rc_w,d0
	mulu.w	rc_h,d0
	subq.l	#1,d0
.x:	move.b	(a0),d1
	move.b	(a1,d1.w),(a0)+
	subq.l	#1,d0
	bpl.s	.x
	rts

op_lutr:
	move.w	(a6)+,d3		; lignes
	move.w	(a6)+,d4		; n
	move.l	rc_img,a0
	subq.w	#1,d3
.y:	move.l	a0,-(sp)
	move.w	d4,d1
	bsr	rc_table
	move.l	(sp)+,a0
	lea	rc_lut,a1
	moveq	#0,d1
	move.w	rc_w,d0
	subq.w	#1,d0
.x:	move.b	(a0),d1
	move.b	(a1,d1.w),(a0)+
	dbra	d0,.x
	dbra	d3,.y
	rts

; trame (tools-py/recette_ste.py, Recette.trame ; make_mur2p.choix) : x0, y0, lignes, n, puis par ligne n mots
; va | vb << 4 | k << 8 : le pixel d'index i en (y, x) devient vb si BAYER4[(y + y0) & 3][(x + x0) & 3] < k, sinon va
op_trame:
	move.w	(a6)+,d5		; x0
	move.w	(a6)+,d6		; y0 (puis y + y0)
	move.w	(a6)+,d3		; lignes
	move.w	(a6)+,rc_tr_n
	move.l	rc_img,a0
	subq.w	#1,d3
.y:	move.w	d6,d0
	and.w	#3,d0
	lsl.w	#2,d0
	lea	rc_bayer(pc),a2
	add.w	d0,a2			; ligne de la matrice
	move.l	a6,a1			; table de la ligne
	move.w	d5,d2			; x + x0
	move.w	rc_w,d7
	subq.w	#1,d7
.x:	moveq	#0,d0
	move.b	(a0),d0
	add.w	d0,d0
	move.w	(a1,d0.w),d1		; va | vb << 4 | k << 8
	move.w	d2,d0
	and.w	#3,d0
	move.b	(a2,d0.w),d4		; B
	move.w	d1,d0
	lsr.w	#8,d0			; k
	cmp.b	d0,d4
	bcs.s	.b			; B < k : vb
	and.w	#15,d1
	bra.s	.w
.b:	lsr.w	#4,d1
	and.w	#15,d1
.w:	move.b	d1,(a0)+
	addq.w	#1,d2
	dbra	d7,.x
	addq.w	#1,d6
	move.w	rc_tr_n,d0
	add.w	d0,d0
	add.w	d0,a6
	dbra	d3,.y
	rts
rc_bayer:	dc.b	0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5

op_sauve:
	move.w	rc_w,rc_sv_w
	move.w	rc_h,rc_sv_h
	move.l	rc_img,a0
	move.l	rc_sauve,a1
	bra.s	rc_cp_img
op_reprend:
	move.w	rc_sv_w,rc_w
	move.w	rc_sv_h,rc_h
	move.l	rc_sauve,a0
	move.l	rc_img,a1
rc_cp_img:
	move.w	rc_w,d0
	mulu.w	rc_h,d0
	subq.l	#1,d0
.c:	move.b	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.c
	rts

; a0 = 16 index -> d0-d3 = 4 mots de plan (a0 + 16)
rc_c2p:
	moveq	#15,d4
.b:	move.b	(a0)+,d5
	lsr.b	#1,d5
	addx.w	d0,d0
	lsr.b	#1,d5
	addx.w	d1,d1
	lsr.b	#1,d5
	addx.w	d2,d2
	lsr.b	#1,d5
	addx.w	d3,d3
	dbra	d4,.b
	rts

op_plans:
	move.w	(a6)+,rc_np		; plans par groupe (4, ou 2 : les plans 0-1)
	moveq	#0,d6
	move.w	(a6)+,d6		; ecart
	move.l	rc_img,a2
	move.w	rc_h,d7
	subq.w	#1,d7
.y:	move.w	rc_w,d4
	lsr.w	#4,d4
	subq.w	#1,d4
.g:	move.l	a2,a0
	move.w	d4,-(sp)
	bsr	rc_c2p
	lea	16(a2),a2
	move.w	(sp)+,d4
	move.w	d3,-(sp)
	move.w	d2,-(sp)
	move.w	d1,-(sp)
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	cmp.w	#2,rc_np
	bne.s	.p4
	addq.l	#4,sp			; (2 plans : les plans 2-3 laisses)
	bra.s	.gs
.p4:	move.w	(sp)+,d0
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
.gs:	dbra	d4,.g
	move.l	d6,d0
	beq.s	.e
	bsr	rc_zero
.e:	dbra	d7,.y
	rts

; a0 = 16 index -> d0.w : non nul = 1 (a0 + 16)
rc_masq:
	moveq	#15,d1
	moveq	#0,d0
.b:	tst.b	(a0)+
	sne	d2
	add.b	d2,d2
	addx.w	d0,d0
	dbra	d1,.b
	rts

op_masque:
	move.l	rc_img,a2
	move.w	rc_h,d7
	subq.w	#1,d7
.y:	moveq	#0,d0
	bsr	rc_emitw
	move.w	rc_w,d4
	lsr.w	#4,d4
	subq.w	#1,d4
.g:	move.l	a2,a0
	bsr	rc_masq
	lea	16(a2),a2
	bsr	rc_emitw
	dbra	d4,.g
	moveq	#0,d0
	bsr	rc_emitw
	dbra	d7,.y
	rts

op_mp:	move.l	rc_img,a2
	move.w	rc_h,d7
	subq.w	#1,d7
.y:	move.w	rc_w,d6
	lsr.w	#4,d6
	subq.w	#1,d6
.g:	move.l	a2,a0
	bsr	rc_masq
	bsr	rc_emitw
	move.l	a2,a0
	bsr	rc_c2p
	lea	16(a2),a2
	move.w	d3,-(sp)
	move.w	d2,-(sp)
	move.w	d1,-(sp)
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	dbra	d6,.g
	dbra	d7,.y
	rts

op_mots:
	move.l	rc_img,a2
	move.l	rc_cols,a3
	moveq	#0,d3
	move.w	rc_h,d7
	subq.w	#1,d7
.y:	move.w	rc_w,d6
	subq.w	#1,d6
.x:	moveq	#0,d0
	move.b	(a2)+,d3
	beq.s	.e
	move.w	d3,d0
	add.w	d0,d0
	move.w	(a3,d0.w),d0
	or.w	#$8000,d0
.e:	bsr	rc_emitw
	dbra	d6,.x
	add.w	rc_col_pas,a3
	dbra	d7,.y
	rts

; --- ecrans de chargement ----------------------------------------------------------------------------------------
op_police:
	lea	rc_pol,a1
	move.l	a5,a0
	move.w	#640+832-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	rts

op_bande:
	move.l	(a6)+,a2
	add.l	a5,a2
	move.w	(a6)+,d6		; x0
	move.w	(a6)+,d7		; octets par ligne
	move.w	d7,d0
	lsl.w	#4,d0
	moveq	#1,d1
	bsr	rc_vide			; (l'image : 16 lignes de d7 octets)
.l:	moveq	#0,d0
	move.b	(a2)+,d0
	cmp.b	#$ff,d0
	beq	.fin
	cmp.b	#$40,d0
	blo.s	.mi
	sub.w	#$40,d0
	lsl.w	#4,d0			; bit de depart de la majuscule
	moveq	#16,d3			; largeur
	lea	rc_pol+640,a3
	moveq	#52,d1			; (octets par ligne : 416 / 8)
	moveq	#8,d5			; duree
	bra.s	.pose
.mi:	mulu.w	#10,d0
	moveq	#10,d3
	lea	rc_pol,a3
	moveq	#40,d1
	moveq	#5,d5
.pose:	move.w	d1,rc_p1
	move.l	rc_img,a4
	moveq	#15,d4
.ry:	move.l	d0,-(sp)
	move.w	d3,-(sp)
	move.w	d6,d1			; bit de sortie
.rb:	move.w	d0,d2
	lsr.w	#3,d2
	move.b	(a3,d2.w),d2
	move.w	d0,-(sp)
	not.w	d0
	and.w	#7,d0
	btst	d0,d2
	beq.s	.nb
	move.w	d1,d2
	lsr.w	#3,d2
	move.w	d1,d0
	not.w	d0
	and.w	#7,d0
	bset	d0,(a4,d2.w)
.nb:	move.w	(sp)+,d0
	addq.w	#1,d0
	addq.w	#1,d1
	subq.w	#1,d3
	bne.s	.rb
	move.w	(sp)+,d3
	move.l	(sp)+,d0
	add.w	rc_p1,a3
	add.w	d7,a4
	dbra	d4,.ry
	add.w	d5,d5
	add.w	d5,d6			; x + 2 duree
	bra	.l
.fin:	move.l	rc_img,a0
	moveq	#0,d0
	move.w	d7,d0
	lsl.l	#4,d0
	bra	rc_emit

; --- couleurs, reduction ------------------------------------------------------------------------------------------
op_coult:
	move.w	(a6)+,d3		; lignes
	move.w	(a6)+,d4		; n
	move.w	d4,d0
	add.w	d0,d0
	move.w	d0,rc_col_pas
	cmp.w	#1,d3			; (une ligne : pour toutes)
	bne.s	.pl
	clr.w	rc_col_pas
.pl:	move.l	rc_cols,a1
	subq.w	#1,d3
.y:	move.w	d4,d5
	subq.w	#1,d5
.k:	move.l	(a6)+,d0
	moveq	#0,d1
	cmp.l	#-1,d0
	beq.s	.n
	move.b	(a5,d0.l),d1
	lsl.w	#8,d1
	move.b	1(a5,d0.l),d1
.n:	move.w	d1,(a1)+
	dbra	d5,.k
	dbra	d3,.y
	rts

; poids d'une reduction de d0.w a d1.w points -> table a0 : par point, mots premier point d'entree, nombre, puis les poids
rc_poids:
	movem.l	d0-d7/a1,-(sp)
	moveq	#0,d2			; j
	move.w	d0,d6			; n0
	move.w	d1,d7			; n1
.j:	cmp.w	d7,d2
	bhs.s	.f
	move.w	d2,d3
	mulu.w	d6,d3			; a = j n0
	move.l	d3,d4
	add.l	#0,d4
	moveq	#0,d5
	move.w	d6,d5
	add.l	d5,d4			; b = a + n0
	move.l	d3,d0
	divu.w	d7,d0			; (quotient < 65536)
	and.l	#$ffff,d0		; i0
	move.w	d0,(a0)+
	move.l	a0,a1
	clr.w	(a0)+
	move.w	d0,d1
	mulu.w	d7,d1			; i n1
.i:	cmp.l	d4,d1
	bhs.s	.n
	moveq	#0,d5
	move.w	d7,d5
	add.l	d1,d5			; (i + 1) n1
	cmp.l	d4,d5
	bls.s	.m1
	move.l	d4,d5
.m1:	move.l	d1,d0
	cmp.l	d3,d0
	bhs.s	.m2
	move.l	d3,d0
.m2:	sub.l	d0,d5
	move.w	d5,(a0)+
	addq.w	#1,(a1)
	moveq	#0,d5
	move.w	d7,d5
	add.l	d5,d1
	bra.s	.i
.n:	addq.w	#1,d2
	bra.s	.j
.f:	movem.l	(sp)+,d0-d7/a1
	rts

; d0.l / d1.l, quotient < 256 -> d0.l
rc_div8:
	movem.l	d2-d3,-(sp)
	moveq	#0,d2
	moveq	#7,d3
.b:	move.l	d1,-(sp)
	lsl.l	d3,d1
	add.l	d2,d2
	cmp.l	d1,d0
	blo.s	.n
	sub.l	d1,d0
	addq.l	#1,d2
.n:	move.l	(sp)+,d1
	dbra	d3,.b
	move.l	d2,d0
	movem.l	(sp)+,d2-d3
	rts

; poids de la reduction (rc_w, rc_h) -> (rc_r_w, rc_r_h) : rc_px, rc_py
rc_red_prep:
	move.w	rc_w,d0
	move.w	rc_r_w,d1
	lea	rc_px,a0
	bsr	rc_poids
	move.w	rc_h,d0
	move.w	rc_r_h,d1
	lea	rc_py,a0
	bsr	rc_poids
	move.w	rc_w,d0
	mulu.w	rc_h,d0
	move.l	d0,rc_r_tot
	rts

; (tout opaque : le tableau)
op_reduit_o:
	move.w	#1,rc_opaque
	bsr.s	op_reduit
	clr.w	rc_opaque
	rts
op_reduit:
	move.w	(a6)+,rc_r_w
	move.w	(a6)+,rc_r_h
	move.l	a6,rc_a6
	bsr	rc_red_prep
	move.l	rc_rvb,rc_r_o
	move.l	rc_cou,rc_r_c
	lea	rc_py,a4
	clr.w	rc_q1			; y de sortie
.y:	move.w	(a4)+,d0		; i0
	move.w	(a4)+,rc_ny
	move.w	d0,rc_i0
	move.l	a4,rc_wy
	move.w	rc_ny,d0
	add.w	d0,d0
	add.w	d0,a4
	lea	rc_px,a3
	clr.w	rc_q2
.x:	move.w	(a3)+,rc_j0
	move.w	(a3)+,rc_nx
	move.l	a3,rc_wx
	move.w	rc_nx,d0
	add.w	d0,d0
	add.w	d0,a3
	clr.l	rc_s0
	clr.l	rc_s1
	clr.l	rc_s2
	clr.l	rc_sn
	move.w	rc_i0,d6		; lignes d'entree
	move.l	rc_wy,a1
	move.w	rc_ny,d7
	subq.w	#1,d7
.ey:	move.w	(a1)+,d4		; poids y
	move.w	d6,d0
	mulu.w	rc_w,d0
	move.l	rc_img,a0
	add.l	d0,a0
	add.w	rc_j0,a0
	move.w	d6,d0
	mulu.w	rc_col_pas,d0
	move.l	rc_cols,a2
	add.l	d0,a2			; couleurs de cette ligne
	move.l	rc_wx,a6
	move.w	rc_nx,d5
	subq.w	#1,d5
.ex:	move.w	(a6)+,d3		; poids x
	moveq	#0,d0
	move.b	(a0)+,d0
	bne.s	.op
	tst.w	rc_opaque
	beq.s	.tr
.op:	add.w	d0,d0
	move.w	(a2,d0.w),d0		; $0RGB
	move.w	d4,d1
	mulu.w	d3,d1
	add.l	d1,rc_sn
	move.w	d0,d1			; b
	and.w	#15,d1
	mulu.w	#17,d1
	mulu.w	d4,d1
	move.l	d1,d2
	mulu.w	d3,d2
	add.l	d2,rc_s2
	move.w	d0,d1
	lsr.w	#4,d1
	and.w	#15,d1
	mulu.w	#17,d1
	mulu.w	d4,d1
	move.l	d1,d2
	mulu.w	d3,d2
	add.l	d2,rc_s1
	move.w	d0,d1
	lsr.w	#8,d1
	and.w	#15,d1
	mulu.w	#17,d1
	mulu.w	d4,d1
	move.l	d1,d2
	mulu.w	d3,d2
	add.l	d2,rc_s0
.tr:	dbra	d5,.ex
	addq.w	#1,d6
	dbra	d7,.ey
	bsr	rc_red_pix
	addq.w	#1,rc_q2
	move.w	rc_q2,d0
	cmp.w	rc_r_w,d0
	blo	.x
	addq.w	#1,rc_q1
	move.w	rc_q1,d0
	cmp.w	rc_r_h,d0
	blo	.y
	move.l	rc_a6,a6
	rts

; moyenne d'un point : rc_s0-2, rc_sn -> rc_r_o, rc_r_c (avancent)
rc_red_pix:
	move.l	rc_r_o,a0
	move.l	rc_sn,d1
	beq.s	.vide
	move.l	d1,d2
	lsr.l	#1,d2
	move.l	rc_s0,d0
	add.l	d2,d0
	bsr	rc_div8
	move.b	d0,(a0)+
	move.l	rc_s1,d0
	add.l	d2,d0
	bsr	rc_div8
	move.b	d0,(a0)+
	move.l	rc_s2,d0
	add.l	d2,d0
	bsr	rc_div8
	move.b	d0,(a0)+
	move.l	a0,rc_r_o
	move.l	rc_sn,d0		; couverture : 255 n / total
	move.l	d0,d3
	lsl.l	#8,d0
	sub.l	d3,d0
	move.l	rc_r_tot,d1
	move.l	d1,d2
	lsr.l	#1,d2
	add.l	d2,d0
	bsr	rc_div8
	move.l	rc_r_c,a0
	move.b	d0,(a0)+
	move.l	a0,rc_r_c
	rts
.vide:	clr.b	(a0)+
	clr.b	(a0)+
	clr.b	(a0)+
	move.l	a0,rc_r_o
	move.l	rc_r_c,a0
	clr.b	(a0)+
	move.l	a0,rc_r_c
	rts

op_proche:
	move.w	(a6)+,d3		; lignes
	move.w	(a6)+,d4		; cibles
	move.w	(a6)+,rc_seuil_p
	move.w	rc_r_w,d0
	move.w	rc_r_h,d1
	bsr	rc_vide
	move.l	rc_img,a1
	move.l	rc_rvb,a2
	move.l	rc_cou,a3
	subq.w	#1,d3
.y:	lea	rc_cib,a0		; les cibles de la ligne : place, r, v, b (mots)
	move.w	d4,d5
	subq.w	#1,d5
.c:	move.w	(a6)+,(a0)+		; place
	move.w	(a6)+,d6		; y, ou $ffff
	move.w	(a6)+,d0		; k, ou couleur
	cmp.w	#$ffff,d6
	beq.s	.cl
	mulu.w	rc_col_pas,d6
	move.l	rc_cols,a4
	add.l	d6,a4
	add.w	d0,d0
	move.w	(a4,d0.w),d0
.cl:	move.w	d0,d1
	lsr.w	#8,d1
	and.w	#15,d1
	mulu.w	#17,d1
	move.w	d1,(a0)+
	move.w	d0,d1
	lsr.w	#4,d1
	and.w	#15,d1
	mulu.w	#17,d1
	move.w	d1,(a0)+
	and.w	#15,d0
	mulu.w	#17,d0
	move.w	d0,(a0)+
	dbra	d5,.c
	move.w	rc_w,d7
	subq.w	#1,d7
.x:	moveq	#0,d0
	move.b	(a3)+,d0
	cmp.w	rc_seuil_p,d0
	bls.s	.non
	movem.l	d3-d4/d7,-(sp)
	moveq	#-1,d7			; meilleure distance
	lea	rc_cib,a0
	move.w	d4,d5
	subq.w	#1,d5
	moveq	#0,d6
.t:	moveq	#0,d0
	move.b	(a2),d0
	sub.w	2(a0),d0
	muls.w	d0,d0
	moveq	#0,d1
	move.b	1(a2),d1
	sub.w	4(a0),d1
	muls.w	d1,d1
	add.l	d1,d0
	moveq	#0,d1
	move.b	2(a2),d1
	sub.w	6(a0),d1
	muls.w	d1,d1
	add.l	d1,d0
	cmp.l	d7,d0
	bhs.s	.pp
	move.l	d0,d7
	move.w	(a0),d6
.pp:	addq.l	#8,a0
	dbra	d5,.t
	move.b	d6,(a1)
	movem.l	(sp)+,d3-d4/d7
.non:	addq.l	#1,a1
	addq.l	#3,a2
	dbra	d7,.x
	dbra	d3,.y
	rts

; --- sprites ------------------------------------------------------------------------------------------------------
op_sprites:
	move.w	(a6)+,rc_p1		; masque
	move.w	(a6)+,d7		; entrees
	move.l	a6,rc_ents
	move.w	d7,rc_ents_n
	mulu.w	#14,d7
	add.l	d7,a6
	move.w	#320,d0
	move.w	#200,d1
	bsr	rc_vide
	moveq	#0,d6			; paire
.p:	move.w	d6,d0
	add.w	d0,d0
	bsr.s	rc_spr_liste		; pairs
	move.w	d6,d0
	add.w	d0,d0
	addq.w	#1,d0
	bsr.s	rc_spr_liste		; impairs
	addq.w	#1,d6
	cmp.w	#4,d6
	blo.s	.p
	rts

; d0.w = sprite, d6.w = paire
rc_spr_liste:
	movem.l	d6-d7,-(sp)
	move.w	rc_p1,d1
	btst	d0,d1
	beq.s	.f
	move.w	d0,rc_q1
	move.l	rc_ents,a3
	move.w	rc_ents_n,d7
	subq.w	#1,d7
	bmi.s	.f
.e:	cmp.w	(a3),d0
	bne.s	.n
	btst	#0,d0
	beq.s	.d
	tst.w	8(a3)			; (attache : dessine avec son pair)
	bne.s	.n
.d:	move.l	a3,a4
	bsr	rc_spr_un
	move.w	rc_q1,d0
.n:	lea	14(a3),a3
	dbra	d7,.e
.f:	movem.l	(sp)+,d6-d7
	rts

; a4 = entree (mots sprite, vstart, vstop, hstart, attache, adresse.l), d6.w = paire
rc_spr_un:
	movem.l	d6-d7/a3,-(sp)
	sub.l	a2,a2			; le sprite attache
	moveq	#0,d3
	move.w	d6,d3
	lsl.w	#2,d3			; premiere valeur (attache : 0)
	btst	#0,1(a4)
	bne.s	.s
	move.l	rc_ents,a3		; impair attache au meme endroit
	move.w	rc_ents_n,d7
	subq.w	#1,d7
	move.w	(a4),d0
	addq.w	#1,d0
.a:	cmp.w	(a3),d0
	bne.s	.an
	tst.w	8(a3)
	beq.s	.an
	move.w	2(a3),d1
	cmp.w	2(a4),d1
	bne.s	.an
	move.w	6(a3),d1
	cmp.w	6(a4),d1
	bne.s	.an
	move.l	a3,a2
	moveq	#0,d3
	bra.s	.s
.an:	lea	14(a3),a3
	dbra	d7,.a
.s:	move.w	10(a4),d0		; (l'adresse : 2 mots)
	swap	d0
	move.w	12(a4),d0
	move.l	d0,a0
	add.l	a5,a0
	move.l	a2,d0
	beq.s	.pa
	move.w	10(a2),d0
	swap	d0
	move.w	12(a2),d0
	move.l	d0,a2
	add.l	a5,a2
.pa:	move.w	2(a4),d6		; y = vstart - $2c
	sub.w	#$2c,d6
	move.w	4(a4),d7
	sub.w	2(a4),d7
	subq.w	#1,d7
.y:	cmp.w	#200,d6
	bhs	.ny			; (non signe : y < 0 aussi)
	move.l	rc_img,a1
	move.w	d6,d0
	mulu.w	#320,d0
	add.l	d0,a1
	move.w	6(a4),d0
	sub.w	#$81,d0
	move.w	d0,rc_q2
	move.b	(a0),d1
	lsl.w	#8,d1
	move.b	1(a0),d1
	move.b	2(a0),d2
	lsl.w	#8,d2
	move.b	3(a0),d2
	moveq	#0,d4
	moveq	#0,d5
	move.l	a2,d0
	beq.s	.nat
	move.b	(a2),d4
	lsl.w	#8,d4
	move.b	1(a2),d4
	move.b	2(a2),d5
	lsl.w	#8,d5
	move.b	3(a2),d5
.nat:	move.w	#16,rc_q3
.x:	moveq	#0,d0
	add.w	d5,d5
	addx.w	d0,d0
	add.w	d4,d4
	addx.w	d0,d0
	add.w	d2,d2
	addx.w	d0,d0
	add.w	d1,d1
	addx.w	d0,d0
	tst.w	d0			; (addx ne met pas Z)
	beq.s	.tr
	add.w	d3,d0
	move.l	d6,-(sp)
	move.w	rc_q2,d6
	cmp.w	#320,d6
	bhs.s	.h
	move.b	d0,(a1,d6.w)
.h:	move.l	(sp)+,d6
.tr:	addq.w	#1,rc_q2
	subq.w	#1,rc_q3
	bne.s	.x
.ny:	addq.l	#4,a0
	move.l	a2,d0
	beq.s	.na
	addq.l	#4,a2
.na:	addq.w	#1,d6
	dbra	d7,.y
	movem.l	(sp)+,d6-d7/a3
	rts

; --- tuiles ------------------------------------------------------------------------------------------------------
rc_memoire:
	lea	ct_t_nomem,a0
	move.l	a0,d0
	bra	rc_echec

; d0.l octets -> a0 ; sinon la recette s'arrete
rc_alloc:
	bsr	ct_alloc
	beq.s	rc_memoire
	rts

op_tuiles:
	move.l	(a6)+,a0		; decalage
	add.l	a5,a0
	move.w	(a6)+,d3		; n
	move.w	(a6)+,d4		; 0 : d'abord, 1 : a la suite, 2 : vides
	tst.l	rc_tu
	bne.s	.a
	move.l	a0,-(sp)
	move.l	#RC_TU,d0
	bsr	rc_alloc
	move.l	a0,rc_tu
	move.l	(sp)+,a0
.a:	tst.w	d4
	bne.s	.s
	clr.w	rc_tn
	move.l	a0,-(sp)
	bsr	rc_place_rendre		; (pendant les tuiles : une place de moins)
	move.l	(sp)+,a0
.s:	move.w	rc_tn,d0
	mulu.w	#300,d0
	move.l	rc_tu,a1
	add.l	d0,a1
	add.w	d3,rc_tn
	mulu.w	#300,d3
	subq.l	#1,d3
	cmp.w	#2,d4
	beq.s	.z
.c:	move.b	(a0)+,(a1)+
	subq.l	#1,d3
	bpl.s	.c
	bra.s	.f
.z:	clr.b	(a1)+
	subq.l	#1,d3
	bpl.s	.z
.f:	move.w	#-1,rc_ti_t
	rts

op_remplir:
	move.w	(a6)+,rc_rs
	rts

; d0.w = tuile -> rc_ti : 25 lignes de 32 index
rc_tuile:
	cmp.w	rc_ti_t,d0
	beq	.r
	movem.l	d0-d7/a0-a3,-(sp)
	move.w	d0,rc_ti_t
	mulu.w	#300,d0
	move.l	rc_tu,a0
	add.l	d0,a0
	lea	rc_ti,a2
	moveq	#24,d7
.y:	moveq	#31,d6
	move.l	a0,a1
	lea	100(a1),a3
	move.b	(a1)+,d0
	lsl.l	#8,d0
	move.b	(a1)+,d0
	lsl.l	#8,d0
	move.b	(a1)+,d0
	lsl.l	#8,d0
	move.b	(a1)+,d0
	move.b	(a3)+,d1
	lsl.l	#8,d1
	move.b	(a3)+,d1
	lsl.l	#8,d1
	move.b	(a3)+,d1
	lsl.l	#8,d1
	move.b	(a3)+,d1
	lea	200(a0),a3
	move.b	(a3)+,d2
	lsl.l	#8,d2
	move.b	(a3)+,d2
	lsl.l	#8,d2
	move.b	(a3)+,d2
	lsl.l	#8,d2
	move.b	(a3)+,d2
.x:	moveq	#0,d3
	add.l	d2,d2
	addx.w	d3,d3
	add.l	d1,d1
	addx.w	d3,d3
	add.l	d0,d0
	addx.w	d3,d3
	move.b	d3,(a2)+
	dbra	d6,.x
	addq.l	#4,a0
	dbra	d7,.y
	movem.l	(sp)+,d0-d7/a0-a3
.r:	rts

; rc_ti -> rc_vert (bit 0 : trou entre deux verts, couleurs 1-4 ; bit 1 : trou isole), make_plaine.py trous_*
rc_trous:
	movem.l	d0-d3/a0-a1,-(sp)
	lea	rc_ti,a0
	lea	rc_vert,a1
	moveq	#24,d3
.y:	moveq	#0,d1			; pixel d'arbre a gauche
	moveq	#31,d2
.g:	moveq	#0,d0
	tst.b	(a0)
	bne.s	.go
	cmp.b	#1,d1
	blo.s	.gn
	cmp.b	#4,d1
	bhi.s	.gn
	moveq	#1,d0
	bra.s	.gn
.go:	move.b	(a0),d1
.gn:	move.b	d0,(a1)+
	addq.l	#1,a0
	dbra	d2,.g
	moveq	#0,d1			; pixel d'arbre a droite
	moveq	#31,d2
.d:	subq.l	#1,a1
	subq.l	#1,a0
	tst.b	(a0)
	bne.s	.dov
	cmp.b	#1,d1
	blo.s	.dz
	cmp.b	#4,d1
	bls.s	.isol
.dz:	clr.b	(a1)
	bra.s	.isol
.dov:	move.b	(a0),d1
.isol:	tst.b	(a0)
	bne.s	.dn
	cmp.w	#31,d2			; bord droit : voisin inconnu
	beq.s	.dn
	tst.w	d2
	beq.s	.dn
	tst.b	-1(a0)
	beq.s	.dn
	tst.b	1(a0)
	beq.s	.dn
	bset	#1,(a1)
.dn:	dbra	d2,.d
	lea	32(a0),a0
	lea	32(a1),a1
	dbra	d3,.y
	movem.l	(sp)+,d0-d3/a0-a1
	rts

; d3.w = paire -> rc_gb : 25 x 2 groupes (6 mots : type, masque, plans 0-3) (make_plaine.tuiles_rendu)
rc_pt:	movem.l	d0-d7/a0-a4,-(sp)
	move.w	rc_nt,d0
	sub.w	#10,d0
	cmp.w	d0,d3
	bhs	.mur
	moveq	#0,d6			; rangee
	moveq	#0,d0
	tst.w	d3
	beq.s	.vide
	move.w	d3,d0
	add.w	d0,d0
	lea	rc_paires,a0
	moveq	#0,d1
	move.w	(a0,d0.w),d1		; cle : t x rangees + r
	divu.w	rc_rangees,d1
	move.w	d1,d0
	swap	d1
	move.w	d1,d6
	bsr	rc_tuile
	cmp.w	rc_vt,d0
	beq.s	.pret
	move.w	d0,rc_vt
	bsr	rc_trous
	bra.s	.pret
.vide:	lea	rc_ti,a0		; (paire 0 : vide)
	move.w	#-1,rc_ti_t
	move.w	#-1,rc_vt
	move.w	#25*32-1,d1
.vz:	clr.b	(a0)+
	dbra	d1,.vz
	lea	rc_vert,a0
	move.w	#25*32-1,d1
.vv:	clr.b	(a0)+
	dbra	d1,.vv
.pret:	lea	rc_ti,a2
	lea	rc_vert,a3
	lea	rc_gb,a4
	mulu.w	#25,d6			; y de la ligne de la tuile
	moveq	#24,d7
.ly:	moveq	#1,d5
.gr:	bsr	rc_groupe_p
	lea	16(a2),a2
	lea	16(a3),a3
	lea	12(a4),a4
	dbra	d5,.gr
	addq.w	#1,d6
	dbra	d7,.ly
	movem.l	(sp)+,d0-d7/a0-a4
	rts
.mur:	sub.w	d0,d3			; colonne de 32 px du motif
	lsl.w	#5,d3
	move.l	rc_mur,a2
	add.w	d3,a2
	lea	rc_gb,a4
	moveq	#0,d6			; ligne
.my:	moveq	#1,d5
.mg:	bsr	rc_groupe_m
	lea	16(a2),a2
	lea	12(a4),a4
	dbra	d5,.mg
	add.w	#320-32,a2
	addq.w	#1,d6
	cmp.w	#25,d6
	blo.s	.my
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; a2 = 16 pixels, a3 = leurs indicateurs, d6.w = ligne de l'ecran -> un groupe en a4
rc_groupe_p:
	movem.l	d5-d7/a2-a3,-(sp)
	moveq	#0,d0			; opaques
	moveq	#-1,d1			; tous les trous : verts
	moveq	#-1,d2			; tous les trous : isoles
	moveq	#15,d4
	move.l	a2,a0
	move.l	a3,a1
.c:	tst.b	(a0)+
	bne.s	.o
	btst	#0,(a1)
	bne.s	.v
	moveq	#0,d1
.v:	btst	#1,(a1)
	bne.s	.w
	moveq	#0,d2
	bra.s	.w
.o:	addq.w	#1,d0
.w:	addq.l	#1,a1
	dbra	d4,.c
	clr.w	rc_fk
	moveq	#0,d3			; couleur des trous
	move.w	d0,d7			; opaques apres remplissage
	beq.s	.fr
	cmp.w	#16,d0
	bhs.s	.fr
	moveq	#16,d4
	sub.w	d0,d4
	cmp.w	rc_remplir,d4
	bhi.s	.fr
	tst.w	rc_feuilles		; (feuillage seul a partir de la ligne Y)
	beq.s	.oui
	cmp.w	rc_feuilles,d6
	blo.s	.oui
	tst.l	d1
	beq.s	.fr
.oui:	lea	rc_dom,a0
	move.b	(a0,d6.w),d3
	moveq	#0,d4			; (trame : place 2, seuil, ligne)
	lea	rc_dom2,a0
	move.b	(a0,d6.w),d4
	move.w	d4,rc_fp2
	lea	rc_domk,a0
	move.b	(a0,d6.w),d4
	move.w	d4,rc_fk
	move.w	d6,rc_fy
	moveq	#16,d7
.fr:	moveq	#0,d1			; type
	tst.w	d7
	beq.s	.ty
	moveq	#2,d1
	cmp.w	#16,d7
	beq.s	.ty
	moveq	#1,d1
	moveq	#16,d4
	sub.w	d7,d4
	cmp.w	rc_figer,d4
	bhi.s	.ty
	tst.l	d2
	beq.s	.ty
	moveq	#3,d1
.ty:	move.w	d1,(a4)
	bsr	rc_groupe_fin
	movem.l	(sp)+,d5-d7/a2-a3
	rts

; pixels (a2) -> index + 8, trous : d3.b -> masque (index nul), plans en a4 + 2
rc_groupe_fin:
	moveq	#15,d7
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d4
	moveq	#0,d5
	move.l	a2,a0
.p:	move.b	(a0)+,d6
	beq.s	.t
	addq.b	#8,d6
	bra.s	.u
.t:	move.b	d3,d6
	tst.w	rc_fk			; (trame : place 2 si BAYER4[y & 3][x & 3] < seuil, x = 15 - d7)
	beq.s	.u
	move.l	a1,-(sp)
	move.w	rc_fy,d6
	and.w	#3,d6
	lsl.w	#2,d6
	lea	rc_bayer(pc),a1
	add.w	d6,a1
	move.w	d7,d6
	not.w	d6
	and.w	#3,d6
	move.b	(a1,d6.w),d6
	move.l	(sp)+,a1
	cmp.w	rc_fk,d6
	bcc.s	.p1
	move.b	rc_fp2+1,d6
	bra.s	.u
.p1:	move.b	d3,d6
.u:	tst.b	d6
	seq	-(sp)
	move.b	(sp)+,rc_b
	add.b	d6,d6			; (bit de poids fort : pas de plan)
	lsr.b	#1,d6
	lsr.b	#1,d6
	addx.w	d0,d0
	lsr.b	#1,d6
	addx.w	d1,d1
	lsr.b	#1,d6
	addx.w	d2,d2
	lsr.b	#1,d6
	addx.w	d4,d4
	move.b	rc_b,d6
	add.b	d6,d6
	addx.w	d5,d5
	dbra	d7,.p
	move.w	d5,2(a4)
	move.w	d0,4(a4)
	move.w	d1,6(a4)
	move.w	d2,8(a4)
	move.w	d4,10(a4)
	rts

; mur : a2 = 16 pixels (lignes >= hauteur du mur : vides), d6.w = ligne de la tuile
rc_groupe_m:
	movem.l	d5-d7/a2,-(sp)
	clr.w	rc_fk
	cmp.w	rc_mur_h,d6
	blo.s	.d
	lea	rc_vide16(pc),a2
.d:	moveq	#0,d0
	moveq	#15,d4
	move.l	a2,a0
.c:	tst.b	(a0)+
	beq.s	.n
	addq.w	#1,d0
.n:	dbra	d4,.c
	moveq	#0,d3
	move.w	d0,d7
	beq.s	.fr
	cmp.w	#16,d0
	bhs.s	.fr
	cmp.w	rc_mur_h,d6
	bhs.s	.fr
	moveq	#16,d4
	sub.w	d0,d4
	cmp.w	rc_remplir,d4
	bhi.s	.fr
	move.w	d6,d0
	add.w	rc_mur_y,d0
	lea	rc_dom,a0
	move.b	(a0,d0.w),d3
	moveq	#16,d7
.fr:	moveq	#0,d1
	tst.w	d7
	beq.s	.ty
	moveq	#2,d1
	cmp.w	#16,d7
	beq.s	.ty
	moveq	#1,d1
.ty:	move.w	d1,(a4)
	bsr	rc_groupe_fin
	movem.l	(sp)+,d5-d7/a2
	rts
rc_vide16:	ds.b	16
	even

op_pic_mur:
	move.l	#320*25,d0
	bsr	rc_alloc
	move.l	a0,rc_mur
	move.l	a0,a1
	move.l	rc_img,a0
	move.w	rc_w,d0
	mulu.w	rc_h,d0
	subq.l	#1,d0
.c:	move.b	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.c
	rts

; cartes : colonnes, rangees, t0, t1, colonne de la zone 4, n0
op_paires:
	move.w	(a6)+,d3		; colonnes
	move.w	(a6)+,d4		; rangees
	move.w	d4,rc_rangees
	move.w	(a6)+,rc_p1		; t0
	move.w	(a6)+,rc_p2		; t1
	move.w	(a6)+,rc_q1		; colonne
	move.w	(a6)+,rc_q2		; n0
	; tuiles vides
	lea	rc_vides,a1
	move.l	rc_tu,a0
	move.w	rc_tn,d7
	subq.w	#1,d7
.tv:	moveq	#0,d1
	move.w	#299,d0
.tb:	or.b	(a0)+,d1
	dbra	d0,.tb
	tst.b	d1
	seq	(a1)+
	dbra	d7,.tv
	; couples utilises
	lea	rc_used,a1
	move.w	rc_tn,d0
	mulu.w	d4,d0
	subq.w	#1,d0
.cu:	clr.b	(a1)+
	dbra	d0,.cu
	moveq	#1,d5			; 1er passage : marque ; 2e : carte de rendu
.pass:	move.l	a5,a2
	lea	rc_carter,a3
	moveq	#0,d6			; colonne
.col:	moveq	#0,d7			; rangee
.rg:	moveq	#0,d0
	move.b	(a2)+,d0
	cmp.w	rc_q1,d6
	blo.s	.z0
	cmp.w	rc_p1,d0
	blo.s	.z0
	cmp.w	rc_p2,d0
	bhs.s	.z0
	sub.w	rc_p1,d0
	add.w	rc_q2,d0
.z0:	lea	rc_vides,a0
	tst.b	(a0,d0.w)
	bne.s	.vd
	mulu.w	d4,d0
	add.w	d7,d0
	tst.w	d5
	beq.s	.ecr
	lea	rc_used,a0
	st	(a0,d0.w)
	bra.s	.nx
.ecr:	add.w	d0,d0
	lea	rc_rang,a0
	move.w	(a0,d0.w),(a3)+
	bra.s	.nx
.vd:	tst.w	d5
	bne.s	.nx
	clr.w	(a3)+
.nx:	addq.w	#1,d7
	cmp.w	d4,d7
	blo.s	.rg
	addq.w	#1,d6
	cmp.w	d3,d6
	blo.s	.col
	tst.w	d5
	beq.s	.fin
	; rangs, dans l'ordre (tuile, rangee)
	lea	rc_used,a0
	lea	rc_rang,a1
	lea	rc_paires+2,a2
	moveq	#1,d1			; rang
	moveq	#0,d2			; cle
	move.w	rc_tn,d0
	mulu.w	d4,d0
	subq.w	#1,d0
.rk:	tst.b	(a0)+
	beq.s	.rn
	move.w	d1,(a1)
	move.w	d2,(a2)+
	addq.w	#1,d1
.rn:	addq.l	#2,a1
	addq.w	#1,d2
	dbra	d0,.rk
	moveq	#0,d5
	bra	.pass
.fin:	move.l	a3,d0
	lea	rc_carter,a0
	sub.l	a0,d0
	move.l	d0,rc_carter_n
	rts

; PP2P.BIN (BEAST2P, tools-py/make_pp2p.py) : apres PALPF de PLAINM8.BIN, tuiles et carte de rendu encore en memoire.
; nA (tuiles de la region A : les paires 0 a nA - 1), COL_B, nB, nB paires de la region B (croissantes), 2 x 8 mots de
; tramage (couleur f 0-7 -> va | vb << 4 | k << 8 ; region A, puis B). Sortie : la carte de rendu (colonnes >= COL_B :
; paire de B -> nA + son rang), puis les tuiles (A, puis B) : 25 lignes x 2 groupes x (plan 2, plan 3).
op_pp2p:
	move.w	(a6)+,d3		; nA
	move.w	(a6)+,d4		; COL_B
	move.w	(a6)+,d5		; nB
	move.l	a6,a3			; paires de B
	move.w	d5,d0
	add.w	d0,d0
	lea	(a3,d0.w),a4		; table A ; table B : 16(a4)
	lea	32(a4),a6
	; carte
	lea	rc_carter,a0
	move.l	rc_carter_n,d6
	lsr.l	#1,d6			; mots
	moveq	#0,d7			; colonne
.col:	move.w	rc_rangees,d2
	subq.w	#1,d2
.rg:	tst.l	d6
	beq.s	.tuiles
	subq.l	#1,d6
	move.w	(a0)+,d0
	beq.s	.e
	cmp.w	d4,d7
	blo.s	.e
	move.l	a3,a1			; rang dans les paires de B
	moveq	#0,d1
.ch:	cmp.w	(a1)+,d0
	beq.s	.tr
	addq.w	#1,d1
	cmp.w	d5,d1
	blo.s	.ch
	bra.s	.e			; (absente : ne peut pas arriver)
.tr:	move.w	d3,d0
	add.w	d1,d0
.e:	bsr	rc_emitw
	dbra	d2,.rg
	addq.w	#1,d7
	bra.s	.col
.tuiles:
	moveq	#0,d6			; paire
.ta:	cmp.w	d3,d6
	bhs.s	.b
	move.w	d6,d0
	bsr	rc_pp2p_tuile
	addq.w	#1,d6
	bra.s	.ta
.b:	lea	16(a4),a4
	moveq	#0,d6
.tb:	cmp.w	d5,d6
	bhs.s	.f
	move.w	(a3)+,d0
	bsr	rc_pp2p_tuile
	addq.w	#1,d6
	bra.s	.tb
.f:	rts

; d0.w paire (0 : vide), a4 table de tramage -> 25 x 2 x 2 mots en sortie
rc_pp2p_tuile:
	movem.l	d0-d7/a0-a2,-(sp)
	tst.w	d0
	bne.s	.p
	moveq	#99,d7
.z:	moveq	#0,d0
	bsr	rc_emitw
	dbra	d7,.z
	bra	.f
.p:	add.w	d0,d0
	lea	rc_paires,a0
	moveq	#0,d1
	move.w	(a0,d0.w),d1		; tuile x rangees + rangee
	divu.w	rc_rangees,d1
	move.w	d1,d0
	bsr	rc_tuile
	lea	rc_ti,a0
	moveq	#0,d7			; ligne
.y:	move.w	d7,d0
	and.w	#3,d0
	lsl.w	#2,d0
	lea	rc_bayer(pc),a2
	add.w	d0,a2
	moveq	#1,d6			; groupes
.g:	moveq	#0,d2			; plan 2
	moveq	#0,d3			; plan 3
	moveq	#0,d5			; x
.x:	moveq	#0,d0
	move.b	(a0)+,d0
	add.w	d0,d0
	move.w	(a4,d0.w),d1		; va | vb << 4 | k << 8
	move.w	d5,d0
	and.w	#3,d0
	move.b	(a2,d0.w),d4		; B
	move.w	d1,d0
	lsr.w	#8,d0			; k
	cmp.b	d0,d4
	bcs.s	.vb			; B < k : vb
	and.w	#15,d1
	bra.s	.v
.vb:	lsr.w	#4,d1
.v:	add.w	d2,d2
	add.w	d3,d3
	btst	#0,d1
	beq.s	.v1
	addq.w	#1,d2
.v1:	btst	#1,d1
	beq.s	.v2
	addq.w	#1,d3
.v2:	addq.w	#1,d5
	cmp.w	#16,d5
	blo.s	.x
	move.w	d2,d0
	bsr	rc_emitw
	move.w	d3,d0
	bsr	rc_emitw
	dbra	d6,.g
	addq.w	#1,d7
	cmp.w	#25,d7
	blo.s	.y
.f:	movem.l	(sp)+,d0-d7/a0-a2
	rts

op_carter:
	lea	rc_carter,a0
	move.l	rc_carter_n,d0
	bra	rc_emit

; nt, seuil des trous figes, remplir, feuilles, y et hauteur du mur ; couleur des trous remplis des 200 lignes : places 1
; (la dominante), places 2, seuils de la trame (make_plaine.trous_trame)
op_ttp:	move.w	(a6)+,rc_nt
	move.w	(a6)+,rc_figer
	move.w	(a6)+,rc_remplir
	move.w	(a6)+,rc_feuilles
	move.w	(a6)+,rc_mur_y
	move.w	(a6)+,rc_mur_h
	lea	rc_dom,a0
	move.w	#3*200-1,d0		; (rc_dom, rc_dom2, rc_domk se suivent)
.d:	addq.l	#1,a6
	move.b	(a6)+,(a0)+
	dbra	d0,.d
	move.w	#-1,rc_vt
	moveq	#0,d3
.k:	bsr	rc_pt
	lea	rc_gb,a0
	moveq	#49,d4
.t:	move.w	(a0),d0
	move.b	d0,-(sp)
	move.l	a0,-(sp)
	lea	4(sp),a0
	moveq	#1,d0
	bsr	rc_emit
	move.l	(sp)+,a0
	addq.l	#2,sp
	lea	12(a0),a0
	dbra	d4,.t
	addq.w	#1,d3
	cmp.w	rc_nt,d3
	blo.s	.k
	rts

op_tdp:	moveq	#0,d3
.k:	bsr	rc_pt
	lea	rc_gb,a2
	moveq	#49,d4
.t:	move.w	2(a2),d0
	bsr	rc_emitw
	move.w	2(a2),d0
	bsr	rc_emitw
	move.w	4(a2),d0
	bsr	rc_emitw
	move.w	6(a2),d0
	bsr	rc_emitw
	move.w	8(a2),d0
	bsr	rc_emitw
	move.w	10(a2),d0
	bsr	rc_emitw
	lea	12(a2),a2
	dbra	d4,.t
	addq.w	#1,d3
	cmp.w	rc_nt,d3
	blo.s	.k
	rts

; memoire du code compile
rc_code_prep:
	move.l	rc_code_max,d0
	bsr	rc_alloc
	move.l	a0,rc_code_a
	clr.l	rc_code_n
	move.l	#RC_UNIQ_MAX*12,d0
	bsr	rc_alloc
	move.l	a0,rc_ur
	clr.w	rc_un
	lea	rc_uh,a0
	move.w	#(1<<RC_HB)-1,d0
.c:	clr.l	(a0)+
	dbra	d0,.c
	rts

; a0 = mots, d0.l = longueur en octets -> d0.l = position dans le code (ajoutes s'ils sont nouveaux)
rc_uniq:
	movem.l	d1-d5/a0-a4,-(sp)
	move.l	a0,a2
	move.l	d0,d5
	lsr.l	#1,d0
	subq.l	#1,d0
	moveq	#0,d1
.h:	move.w	(a0)+,d2
	rol.l	#5,d1
	add.w	d2,d1
	dbra	d0,.h
	move.l	d1,d0
	swap	d0
	eor.w	d0,d1
	and.w	#(1<<RC_HB)-1,d1
	lsl.w	#2,d1
	lea	rc_uh,a3
	add.w	d1,a3
	move.l	(a3),d3			; rang + 1
.ch:	beq.s	.nou
	move.l	d3,d0
	subq.l	#1,d0
	mulu.w	#12,d0
	move.l	rc_ur,a1
	add.l	d0,a1
	cmp.l	8(a1),d5
	bne.s	.su
	move.l	rc_code_a,a0
	add.l	4(a1),a0
	move.l	a2,a4
	move.l	d5,d0
	lsr.l	#1,d0
	subq.l	#1,d0
.cm:	cmpm.w	(a0)+,(a4)+
	bne.s	.su
	dbra	d0,.cm
	move.l	4(a1),d0
	bra.s	.f
.su:	move.l	(a1),d3
	bra.s	.ch
.nou:	moveq	#0,d0
	move.w	rc_un,d0
	cmp.w	#RC_UNIQ_MAX,d0
	bhs	rc_memoire
	addq.w	#1,rc_un
	move.l	d0,d1
	addq.l	#1,d1
	mulu.w	#12,d0
	move.l	rc_ur,a1
	add.l	d0,a1
	move.l	(a3),(a1)
	move.l	d1,(a3)
	move.l	rc_code_n,d0
	move.l	d0,4(a1)
	move.l	d5,8(a1)
	move.l	rc_code_a,a0
	add.l	d0,a0
	add.l	d5,rc_code_n
	move.l	rc_code_max,d1
	cmp.l	rc_code_n,d1
	blo	rc_memoire
	move.l	d5,d1
	lsr.l	#1,d1
	subq.l	#1,d1
.ap:	move.w	(a2)+,(a0)+
	dbra	d1,.ap
.f:	movem.l	(sp)+,d1-d5/a0-a4
	rts

; variante d2.w (0 : les deux groupes, 1 : le 0, 2 : le 1), a4 = 25 x 2 groupes (rc_gb), d3 : tuile, d4 : pleins ->
; morceaux (make_plaine.morceau)
op_codep:
	move.l	#RC_CODE_P,rc_code_max
	bsr	rc_code_prep
	move.w	rc_nt,d0
	mulu.w	#3*25*4,d0
	move.l	d0,rc_ctab_n
	bsr	rc_alloc
	move.l	a0,rc_ctab
	move.l	a0,a3
	moveq	#0,d6			; variante
.v:	moveq	#0,d3			; tuile
.k:	bsr	rc_pt
	moveq	#0,d4
	move.w	rc_nt,d0
	sub.w	#10,d0
	cmp.w	d0,d3
	blo.s	.np
	moveq	#1,d4			; (les 10 dernieres : le mur)
.np:	lea	rc_gb,a4
	moveq	#24,d7
.ly:	bsr	rc_morceau
	move.l	d0,(a3)+
	lea	24(a4),a4
	dbra	d7,.ly
	addq.w	#1,d3
	cmp.w	rc_nt,d3
	blo.s	.k
	addq.w	#1,d6
	cmp.w	#3,d6
	blo.s	.v
	move.l	rc_code_a,a0
	move.l	rc_code_n,d0
	bra	rc_emit

; a4 = les 2 groupes d'une ligne, d6.w = variante, d4.w = pleins -> d0.l = position du morceau
rc_morceau:
	movem.l	d1-d7/a1-a4,-(sp)
	lea	rc_mb,a1
	moveq	#0,d1			; saut0
	moveq	#0,d2			; saut1
	moveq	#1,d5			; groupes
	move.l	a4,a2
	cmp.w	#1,d6
	bne.s	.a
	moveq	#0,d5			; le groupe 0
.a:	cmp.w	#2,d6
	bne.s	.g
	lea	12(a2),a2		; le groupe 1
	moveq	#0,d5
.g:	move.w	(a2),d3			; type
	cmp.w	#2,d3
	blo.s	.nf
	tst.w	d4
	bne.s	.pl
	addq.w	#8,d1
	addq.w	#8,d2
	bra.s	.ng
.pl:	tst.w	d2			; plein, ecrit (mur)
	beq.s	.p0
	bsr	rc_sauter
.p0:	addq.w	#8,d1
	move.w	#$22fc,(a1)+
	move.w	4(a2),(a1)+
	move.w	6(a2),(a1)+
	move.w	#$22fc,(a1)+
	move.w	8(a2),(a1)+
	move.w	10(a2),(a1)+
	bra.s	.ng
.nf:	bsr	rc_sauter
	tst.w	d3
	bne.s	.mel
	move.w	#$22d8,(a1)+
	move.w	#$22d8,(a1)+
	bra.s	.ng
.mel:	lea	4(a2),a3
	moveq	#1,d7
.m2:	move.w	#$2018,(a1)+
	move.w	#$0280,(a1)+
	move.w	2(a2),(a1)+
	move.w	2(a2),(a1)+
	move.w	#$0080,(a1)+
	move.w	(a3)+,(a1)+
	move.w	(a3)+,(a1)+
	move.w	#$22c0,(a1)+
	dbra	d7,.m2
.ng:	lea	12(a2),a2
	dbra	d5,.g
	bsr	rc_sauter
	move.w	#$2a5a,(a1)+
	tst.w	d4
	beq.s	.su2
	move.w	#$2a75,(a1)+
	move.w	#$6000,(a1)+
.su2:	move.w	#$4ed5,(a1)+
	move.l	a1,d0
	lea	rc_mb,a0
	sub.l	a0,d0
	bsr	rc_uniq
	movem.l	(sp)+,d1-d7/a1-a4
	rts
rc_sauter:
	tst.w	d1
	beq.s	.b
	move.w	#$41e8,(a1)+
	move.w	d1,(a1)+
	moveq	#0,d1
.b:	tst.w	d2
	beq.s	.f
	move.w	#$43e9,(a1)+
	move.w	d2,(a1)+
	moveq	#0,d2
.f:	rts

op_ctab:
	move.l	rc_ctab,a0
	move.l	rc_ctab_n,d0
	bsr	rc_emit
	move.l	rc_ctab,a0
	bsr	ct_free
	clr.l	rc_ctab
	rts

op_libere:
	bsr	rc_liberer
	bsr	rc_place_reprendre
	rts

; rend la place de la source courante n'etant pas celle-ci
rc_place_rendre:
	lea	rc_pl_a,a0
	tst.l	4(a0)
	beq.s	.r
	moveq	#4,d0
	cmp.l	4(a0),a5
	bne.s	.d
	moveq	#0,d0
.d:	move.w	d0,d1
	lsr.w	#1,d1
	lea	rc_pl_i,a1
	move.w	#-1,(a1,d1.w)
	move.l	(a0,d0.w),-(sp)
	clr.l	(a0,d0.w)
	move.l	(sp)+,a0
	bsr	ct_free
.r:	rts
rc_place_reprendre:
	lea	rc_pl_a,a2
	moveq	#0,d3
.b:	tst.l	(a2,d3.w)
	bne.s	.n
	move.l	#$80000,d0
	bsr	ct_alloc
	beq.s	.n
	move.l	a0,(a2,d3.w)
	bra.s	.f
.n:	addq.w	#4,d3
	cmp.w	#8,d3
	blo.s	.b
.f:	rts
rc_liberer:
	move.l	rc_code_a,a0
	bsr	ct_free
	clr.l	rc_code_a
	move.l	rc_ur,a0
	bsr	ct_free
	clr.l	rc_ur
	move.l	rc_mur,a0
	bsr	ct_free
	clr.l	rc_mur
	rts

; --- tuiles des souterrains (make_souter.blocs_tuiles) ------------------------------------------------------------
; d3.w = tuile -> rc_ti (trous remplis), rc_gb
rc_st:	movem.l	d0-d7/a0-a4,-(sp)
	move.w	d3,d0
	bsr	rc_tuile
	move.w	#-1,rc_ti_t		; (rc_ti modifiee)
	lea	rc_ti,a2
	lea	rc_gb,a4
	moveq	#49,d7
.g:	move.l	a2,a0			; trous de ce groupe
	moveq	#0,d0
	moveq	#15,d4
.c:	tst.b	(a0)+
	bne.s	.o
	addq.w	#1,d0
.o:	dbra	d4,.c
	tst.w	d0
	beq.s	.p
	cmp.w	rc_rs,d0
	bhi.s	.p
	; chaque trou : le pixel opaque le plus proche (a gauche si egalite)
	lea	rc_ot,a3		; copie : le trou prend une valeur des pixels d'origine
	move.l	a2,a0
	moveq	#15,d4
.cp:	move.b	(a0)+,(a3)+
	dbra	d4,.cp
	lea	rc_ot,a3
	moveq	#0,d4			; i
.t:	tst.b	(a3,d4.w)
	bne.s	.tn
	moveq	#1,d5			; distance
.di:	move.w	d4,d6
	sub.w	d5,d6
	bmi.s	.dr
	move.b	(a3,d6.w),d0
	bne.s	.pose
.dr:	move.w	d4,d6
	add.w	d5,d6
	cmp.w	#16,d6
	bhs.s	.dn
	move.b	(a3,d6.w),d0
	bne.s	.pose
.dn:	addq.w	#1,d5
	bra.s	.di
.pose:	move.b	d0,(a2,d4.w)
.tn:	addq.w	#1,d4
	cmp.w	#16,d4
	blo.s	.t
.p:	bsr	rc_groupe_s
	lea	16(a2),a2
	lea	12(a4),a4
	dbra	d7,.g
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; a2 = 16 pixels -> un groupe en a4
rc_groupe_s:
	movem.l	d5-d7,-(sp)
	moveq	#0,d3			; opaques
	moveq	#15,d7
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d4
	moveq	#0,d5
	move.l	a2,a0
.p:	move.b	(a0)+,d6
	beq.s	.t
	addq.w	#1,d3
	add.w	d5,d5
	bra.s	.u
.t:	add.w	d5,d5
	addq.w	#1,d5
.u:	lsr.b	#1,d6
	addx.w	d0,d0
	lsr.b	#1,d6
	addx.w	d1,d1
	lsr.b	#1,d6
	addx.w	d2,d2
	lsr.b	#1,d6
	addx.w	d4,d4
	dbra	d7,.p
	move.w	d5,2(a4)
	move.w	d0,4(a4)
	move.w	d1,6(a4)
	move.w	d2,8(a4)
	move.w	d4,10(a4)
	moveq	#0,d0
	tst.w	d3
	beq.s	.ty
	moveq	#2,d0
	cmp.w	#16,d3
	beq.s	.ty
	moveq	#1,d0
.ty:	move.w	d0,(a4)
	movem.l	(sp)+,d5-d7
	rts

op_tts:	moveq	#0,d3
.k:	bsr	rc_st
	lea	rc_gb,a0
	moveq	#49,d4
.t:	move.w	(a0),d0
	move.b	d0,-(sp)
	move.l	a0,-(sp)
	lea	4(sp),a0
	moveq	#1,d0
	bsr	rc_emit
	move.l	(sp)+,a0
	addq.l	#2,sp
	lea	12(a0),a0
	dbra	d4,.t
	addq.w	#1,d3
	cmp.w	#256,d3
	blo.s	.k
	rts

op_tds:	moveq	#0,d3
.k:	bsr	rc_st
	lea	rc_gb,a2
	moveq	#49,d4
.t:	move.w	2(a2),d0
	bsr	rc_emitw
	move.w	2(a2),d0
	bsr	rc_emitw
	move.w	4(a2),d0
	bsr	rc_emitw
	move.w	6(a2),d0
	bsr	rc_emitw
	move.w	8(a2),d0
	bsr	rc_emitw
	move.w	10(a2),d0
	bsr	rc_emitw
	moveq	#0,d0
	bsr	rc_emitw
	moveq	#0,d0
	bsr	rc_emitw
	lea	12(a2),a2
	dbra	d4,.t
	addq.w	#1,d3
	cmp.w	#256,d3
	blo.s	.k
	rts

; code compile des souterrains : CODE ici ; CTAB, LMASK, CDEB gardes pour la suite
op_codes:
	move.l	#RC_CODE_S,rc_code_max
	bsr	rc_code_prep
	move.l	#3*256*25*4,rc_ctab_n
	move.l	rc_ctab_n,d0
	bsr	rc_alloc
	move.l	a0,rc_ctab
	move.l	#3*256*4,d0
	bsr	rc_alloc
	move.l	a0,rc_lmask
	move.l	#3*256*26*4,d0
	bsr	rc_alloc
	move.l	a0,rc_cdeb
	moveq	#0,d6			; variante
.v:	moveq	#0,d3			; tuile
.k:	bsr	rc_st
	bsr	rc_tuile_code
	addq.w	#1,d3
	cmp.w	#256,d3
	blo.s	.k
	addq.w	#1,d6
	cmp.w	#3,d6
	blo.s	.v
	move.l	rc_code_a,a0
	move.l	rc_code_n,d0
	bra	rc_emit

op_lmask:
	move.l	rc_lmask,a0
	move.l	#3*256*4,d0
	bsr	rc_emit
	move.l	rc_lmask,a0
	bsr	ct_free
	clr.l	rc_lmask
	rts

op_cdeb:
	move.l	rc_cdeb,a0
	move.l	#3*256*26*4,d0
	bsr	rc_emit
	move.l	rc_cdeb,a0
	bsr	ct_free
	clr.l	rc_cdeb
	rts

RC_LF	equ	320			; FOND_LIGNE
RC_LR	equ	168			; RUBAN_LIGNE

; rc_gb, d6.w = variante, d3.w = tuile (make_souter.tuile_code) -> la routine, ses entrees dans CTAB, ses debuts dans CDEB,
; LMASK
rc_tuile_code:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	rc_tc,a1
	moveq	#0,d1			; position de a0, a1 (octets)
	moveq	#0,d2
	moveq	#0,d7			; ligne
	lea	rc_tc_d,a3		; debuts : mot, position 0, position 1
	clr.l	rc_lm
.ly:	move.l	a1,d0
	lea	rc_tc,a0
	sub.l	a0,d0
	lsr.l	#1,d0
	move.w	d0,(a3)+
	move.w	d1,(a3)+
	move.w	d2,(a3)+
	move.w	d7,d0
	mulu.w	#2*12,d0
	lea	rc_gb,a2
	add.l	d0,a2
	moveq	#0,d4			; groupe (position j)
	moveq	#1,d5
	cmp.w	#1,d6
	bne.s	.a
	moveq	#0,d5
.a:	cmp.w	#2,d6
	bne.s	.g
	lea	12(a2),a2
	moveq	#0,d5
.g:	move.w	(a2),d3
	beq.s	.nl
	move.l	d0,-(sp)		; ligne avec un pixel de tuile
	move.l	rc_lm,d0
	bset	d7,d0
	move.l	d0,rc_lm
	move.l	(sp)+,d0
.nl:	cmp.w	#2,d3
	bhs.s	.ng
	move.w	d7,d0			; aller(ly fond + 8 j, ly ruban + 8 j)
	mulu.w	#RC_LF,d0
	add.w	d4,d0
	sub.w	d1,d0
	beq.s	.a1
	move.w	#$41e8,(a1)+
	move.w	d0,(a1)+
	add.w	d0,d1
.a1:	move.w	d7,d0
	mulu.w	#RC_LR,d0
	add.w	d4,d0
	sub.w	d2,d0
	beq.s	.a2
	move.w	#$43e9,(a1)+
	move.w	d0,(a1)+
	add.w	d0,d2
.a2:	tst.w	d3
	bne.s	.mel
	move.w	#$22d8,(a1)+
	move.w	#$22d8,(a1)+
	bra.s	.av
.mel:	move.l	a2,a0
	addq.l	#4,a0
	moveq	#1,d0
.m2:	move.w	#$2018,(a1)+
	move.w	#$0280,(a1)+
	move.w	2(a2),(a1)+
	move.w	2(a2),(a1)+
	move.w	#$0080,(a1)+
	move.w	(a0)+,(a1)+
	move.w	(a0)+,(a1)+
	move.w	#$22c0,(a1)+
	dbra	d0,.m2
.av:	addq.w	#8,d1
	addq.w	#8,d2
.ng:	addq.w	#8,d4
	lea	12(a2),a2
	dbra	d5,.g
	addq.w	#1,d7
	cmp.w	#25,d7
	blo	.ly
	; (un bra.w ecrit en debut de ligne ne doit pas deborder sur la sortie)
	move.l	a1,d0
	lea	rc_tc,a0
	sub.l	a0,d0
	lsr.l	#1,d0			; mots
	lea	rc_tc_d,a3
	moveq	#24,d7
.nop:	move.w	d0,d3
	sub.w	(a3),d3
	cmp.w	#1,d3
	beq.s	.nn
	addq.l	#6,a3
	dbra	d7,.nop
	bra.s	.so
.nn:	move.w	#$4e71,(a1)+
	addq.w	#1,d0
.so:	move.w	d0,rc_tc_s		; sortie
	moveq	#16,d3			; largeur : 8 x groupes
	tst.w	d6
	beq.s	.lf
	moveq	#8,d3
.lf:	move.w	#$41eb,(a1)+
	move.w	d3,(a1)+
	move.w	#$43ec,(a1)+
	move.w	d3,(a1)+
	move.w	#$2a5a,(a1)+
	move.w	#$2648,(a1)+
	move.w	#$2849,(a1)+
	move.w	#$4ed5,(a1)+
	; entrees
	lea	rc_tc_d,a3
	lea	rc_tc_e,a4
	moveq	#0,d7
.en:	move.w	(a3)+,d5		; mot du debut
	move.w	(a3)+,d1
	move.w	(a3)+,d2
	move.w	d7,d0
	mulu.w	#RC_LF,d0
	sub.w	d0,d1
	move.w	d7,d0
	mulu.w	#RC_LR,d0
	sub.w	d0,d2
	move.w	d1,d0
	or.w	d2,d0
	bne.s	.rel
	move.w	d5,d0
	add.w	d0,d0
	move.w	d0,(a4)+
	bra.s	.enx
.rel:	move.l	a1,d0
	lea	rc_tc,a0
	sub.l	a0,d0
	move.w	d0,(a4)+
	tst.w	d1
	beq.s	.r1
	move.w	#$41e8,(a1)+
	move.w	d1,(a1)+
.r1:	tst.w	d2
	beq.s	.r2
	move.w	#$43e9,(a1)+
	move.w	d2,(a1)+
.r2:	move.l	a1,d0
	lea	rc_tc,a0
	sub.l	a0,d0
	lsr.l	#1,d0
	move.w	#$6000,(a1)+
	sub.w	d5,d0
	neg.w	d0
	add.w	d0,d0
	subq.w	#2,d0
	move.w	d0,(a1)+
.enx:	addq.w	#1,d7
	cmp.w	#25,d7
	blo.s	.en
	; la routine, unique ; les tables
	move.l	a1,d0
	lea	rc_tc,a0
	sub.l	a0,d0
	bsr	rc_uniq
	move.l	d0,d5			; sa position
	move.w	d6,d0			; [variante][tuile]
	mulu.w	#256,d0
	add.w	14(sp),d0		; (d3 sauve : tuile)
	move.l	d0,d4
	mulu.w	#25*4,d0
	move.l	rc_ctab,a0
	add.l	d0,a0
	lea	rc_tc_e,a1
	moveq	#24,d7
.ct:	moveq	#0,d0
	move.w	(a1)+,d0
	add.l	d5,d0
	move.l	d0,(a0)+
	dbra	d7,.ct
	move.l	d4,d0
	mulu.w	#26*4,d0
	move.l	rc_cdeb,a0
	add.l	d0,a0
	lea	rc_tc_d,a1
	moveq	#24,d7
.db:	moveq	#0,d0
	move.w	(a1),d0
	add.l	d0,d0
	add.l	d5,d0
	move.l	d0,(a0)+
	addq.l	#6,a1
	dbra	d7,.db
	moveq	#0,d0
	move.w	rc_tc_s,d0
	add.l	d0,d0
	add.l	d5,d0
	move.l	d0,(a0)+
	move.l	d4,d0
	lsl.l	#2,d0
	move.l	rc_lmask,a0
	move.l	rc_lm,(a0,d0.l)
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; --- op_reech (op 58) : une note de SONPREP.BIN (recette_ste.py reech, make_sonprep.py reechantillonner), depuis la
; source (la banque de son) : trame f = octet i = f * CLOCK // D de l'attaque (deb, la octets), puis de la boucle
; (bdeb, lb octets ; i - la modulo lb), eor $80. i avance de q (CLOCK / D) et d'un de plus quand le reste (rr par
; trame) passe D : le calcul exact, sans division. Parametres : deb.l, la.l, bdeb.l, lb.l, q.w, rr.l, D.l, n.l
RC_RE_T		equ	256		; octets par envoi (rc_emit)
op_reech:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	(a6)+,a3
	add.l	a5,a3			; attaque
	move.l	(a6)+,d6		; la
	move.l	(a6)+,a1
	add.l	a5,a1			; boucle
	move.l	(a6)+,d7		; lb
	moveq	#0,d5
	move.w	(a6)+,d5		; q
	move.l	(a6)+,d3		; rr
	move.l	(a6)+,d4		; D
	move.l	(a6)+,a4		; n (trames restantes)
	moveq	#0,d1			; i (attaque), puis la position dans la boucle
	moveq	#0,d2			; reste
	sf	rc_re_mode		; (0 : attaque, $ff : boucle)
.paquet:
	move.l	a4,d0
	beq	.fin
	cmp.l	#RC_RE_T,d0
	bls	.p
	move.l	#RC_RE_T,d0
.p:	sub.l	d0,a4
	move.l	d0,-(sp)
	lea	rc_re_buf,a2
	subq.w	#1,d0
.t:	tst.b	rc_re_mode
	bne	.bo
	move.b	(a3,d1.l),(a2)
	eor.b	#$80,(a2)+
	add.l	d5,d1			; i += q (+ 1)
	add.l	d3,d2
	cmp.l	d4,d2
	blo	.a1
	sub.l	d4,d2
	addq.l	#1,d1
.a1:	cmp.l	d6,d1
	blo	.s
	sub.l	d6,d1			; dans la boucle : i - la
	st	rc_re_mode
.m1:	cmp.l	d7,d1
	blo	.s
	sub.l	d7,d1
	bra	.m1
.bo:	move.b	(a1,d1.l),(a2)
	eor.b	#$80,(a2)+
	add.l	d5,d1
	add.l	d3,d2
	cmp.l	d4,d2
	blo	.m2
	sub.l	d4,d2
	addq.l	#1,d1
.m2:	cmp.l	d7,d1
	blo	.s
	sub.l	d7,d1
	bra	.m2
.s:	dbra	d0,.t
	move.l	(sp)+,d0
	lea	rc_re_buf,a0
	movem.l	d1-d7/a1/a3-a4,-(sp)	; (le crochet d'ecriture ne garde que a5-a6, d7)
	bsr	rc_emit
	movem.l	(sp)+,d1-d7/a1/a3-a4
	bra	.paquet
.fin:	movem.l	(sp)+,d2-d7/a2-a4
	rts

RC_TU		equ	$20000		; tuiles, 300 octets chacune
RC_CODE_P	equ	$40000		; le code compile : plaine, souterrains
RC_CODE_S	equ	$70000

	section	bss
rc_sp:		ds.l	1
rc_re_buf:	ds.b	RC_RE_T
rc_re_mode:	ds.b	1
	even
rc_opaque:	ds.w	1
	even
rc_rc:		ds.l	1
rc_rc_k:	ds.w	1
rc_code_max:	ds.l	1
rc_flush_hook:	ds.l	1
rc_fin_hook:	ds.l	1
rc_st_hook:	ds.l	1
rc_ob:		ds.l	1
rc_ob_n:	ds.l	1
rc_total:	ds.l	1
rc_somme:	ds.l	1
rc_out_n:	ds.w	1
rc_cur_sp:	ds.w	1
rc_cur_i:	ds.w	1
rc_w:		ds.w	1
rc_h:		ds.w	1
rc_sv_w:	ds.w	1
rc_sv_h:	ds.w	1
rc_col_pas:	ds.w	1
rc_p1:		ds.w	1
rc_p2:		ds.w	1
rc_q1:		ds.w	1
rc_q2:		ds.w	1
rc_q3:		ds.w	1
rc_pl_der:	ds.w	1
rc_pl_i:	ds.w	RC_PLACES
rc_pl_a:	ds.l	RC_PLACES
rc_fich:	ds.l	1
rc_img:		ds.l	1
rc_np:		ds.w	1		; op_plans : plans par groupe
rc_tr_n:	ds.w	1		; op_trame : mots de table par ligne (rc_np + rc_tr_n : les ds.l suivants restent alignes)
rc_img2:	ds.l	1
rc_img_g:	ds.l	1		; le grand des deux (RC_IMGG)
rc_sauve:	ds.l	1
rc_cols:	ds.l	1
rc_rvb:		ds.l	1
rc_cou:		ds.l	1
rc_a6:		ds.l	1
rc_r_o:		ds.l	1
rc_r_c:		ds.l	1
rc_r_tot:	ds.l	1
rc_r_w:		ds.w	1
rc_r_h:		ds.w	1
rc_i0:		ds.w	1
rc_j0:		ds.w	1
rc_nx:		ds.w	1
rc_ny:		ds.w	1
rc_wx:		ds.l	1
rc_wy:		ds.l	1
rc_s0:		ds.l	1
rc_s1:		ds.l	1
rc_s2:		ds.l	1
rc_sn:		ds.l	1
rc_seuil_p:	ds.w	1
rc_ents_n:	ds.w	1
rc_ents:	ds.l	1
rc_cib:		ds.w	4*8
rc_lut:		ds.b	256
rc_pol:		ds.b	640+832
	even
rc_px:		ds.b	8192
rc_py:		ds.b	8192
rc_tu:		ds.l	1
rc_tn:		ds.w	1
rc_ti_t:	ds.w	1
rc_vt:		ds.w	1
rc_rs:		ds.w	1
rc_rangees:	ds.w	1
rc_nt:		ds.w	1
rc_figer:	ds.w	1
rc_remplir:	ds.w	1
rc_feuilles:	ds.w	1
rc_mur_y:	ds.w	1
rc_mur_h:	ds.w	1
rc_b:		ds.w	1
rc_un:		ds.w	1
rc_tc_s:	ds.w	1
rc_mur:		ds.l	1
rc_carter_n:	ds.l	1
rc_code_a:	ds.l	1
rc_code_n:	ds.l	1
rc_ur:		ds.l	1
rc_ctab:	ds.l	1
rc_ctab_n:	ds.l	1
rc_lmask:	ds.l	1
rc_cdeb:	ds.l	1
rc_lm:		ds.l	1
rc_uh:		ds.l	1<<RC_HB
rc_ti:		ds.b	25*32
rc_vert:	ds.b	25*32
rc_ot:		ds.b	16
rc_dom:		ds.b	200
rc_dom2:	ds.b	200		; (trame des trous : place 2, seuil ; op_ttp les lit a la suite de rc_dom)
rc_domk:	ds.b	200
rc_fk:		ds.w	1		; groupe en cours : seuil de la trame des trous (0 : place d3 seule), place 2, ligne
rc_fp2:		ds.w	1
rc_fy:		ds.w	1
	even
rc_gb:		ds.b	50*12
rc_mb:		ds.w	64
rc_vides:	ds.b	512
rc_used:	ds.b	4096
rc_rang:	ds.w	4096
rc_paires:	ds.w	4096
rc_carter:	ds.w	768*7
rc_tc:		ds.w	2600
rc_tc_d:	ds.w	3*26
rc_tc_e:	ds.w	25
	section	text

; memoire des images et de la sortie -> Z mis si elle manque
rc_init:
	lea	rc_tab_alloc(pc),a2
.a:	move.l	(a2)+,d0
	beq.s	.ok
	move.l	(a2)+,a3
	bsr	ct_alloc
	beq.s	.no
	move.l	a0,(a3)
	bra.s	.a
.ok:	move.l	rc_img,rc_img_g
	moveq	#1,d0
	rts
.no:	moveq	#0,d0
	rts
rc_tab_alloc:
	dc.l	RC_OB,rc_ob,RC_IMGG,rc_img,RC_IMG,rc_img2,RC_SAUVE,rc_sauve,RC_COLS,rc_cols
	dc.l	RC_RVB,rc_rvb,RC_COU,rc_cou,CV_TMP_SIZE,rc_fich,84*199,rc_pc_b,20*200,rc_pc_c,RC_CHUNK_MAX,rc_rc,0

; --- images de l'intro --------------------------------------------------------------------------------------------
; image + couleurs -> rc_rvb (rc_r_w, rc_r_h)
op_rvb:	move.w	rc_w,rc_r_w
	move.w	rc_h,rc_r_h
	move.l	rc_img,a0
	move.l	rc_rvb,a1
	move.l	rc_cols,a2
	move.w	rc_w,d0
	mulu.w	rc_h,d0
	subq.l	#1,d0
	moveq	#0,d1
.x:	move.b	(a0)+,d1
	add.w	d1,d1
	move.w	(a2,d1.w),d2
	move.w	d2,d3
	lsr.w	#8,d3
	and.w	#15,d3
	mulu.w	#17,d3
	move.b	d3,(a1)+
	move.w	d2,d3
	lsr.w	#4,d3
	and.w	#15,d3
	mulu.w	#17,d3
	move.b	d3,(a1)+
	and.w	#15,d2
	mulu.w	#17,d2
	move.b	d2,(a1)+
	moveq	#0,d1
	subq.l	#1,d0
	bpl.s	.x
	rts

; un BMP du joueur ? sinon on saute le mot suivant de la recette (OP_BMP, largeur, hauteur, OP_SAUTE, n)
op_si_bmp:
	tst.w	rc_bmp_ok
	bne.s	.r
	lea	18(a6),a6		; OP_BMP w h, OP_PCS w h sy, OP_SAUTE n
.r:	rts
op_saute:
	move.w	(a6)+,d0
	add.w	d0,d0
	add.w	d0,a6
	rts

; le BMP de 640 x 400, 24 bits, reduit a w x h (reduire.py) -> rc_rvb
op_bmp:	move.w	(a6)+,rc_r_w
	move.w	(a6)+,rc_r_h
	move.l	a6,rc_a6
	move.w	#640,rc_w
	move.w	#400,rc_h
	bsr	rc_red_prep
	move.l	rc_img,a4		; lignes lues : 1920 octets chacune (2 au plus par sortie : tableau)
	move.l	rc_rvb,rc_r_o
	move.l	rc_cou,rc_r_c
	clr.w	-(sp)			; Fopen
	pea	ct_n_paint
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,rc_bmp_h
	lea	rc_py,a3
	moveq	#0,d6
.y:	move.w	(a3)+,d7		; premiere ligne d'entree
	move.w	(a3)+,d5		; nombre
	move.l	a3,a2			; poids
	move.w	d5,d0
	add.w	d0,d0
	add.w	d0,a3
	; ces lignes en memoire
	move.w	d7,d3
	move.l	a4,a1
	move.w	d5,d4
	subq.w	#1,d4
.ln:	move.w	d3,d0
	bsr	rc_bmp_ligne
	lea	1920(a1),a1
	addq.w	#1,d3
	dbra	d4,.ln
	; les points
	move.l	a2,rc_wy
	move.w	d5,rc_ny
	move.l	a4,rc_i0_a
	lea	rc_px,a0
	move.w	rc_r_w,d4
	subq.w	#1,d4
.x:	move.w	(a0)+,rc_j0
	move.w	(a0)+,rc_nx
	move.l	a0,rc_wx
	move.w	rc_nx,d0
	add.w	d0,d0
	add.w	d0,a0
	movem.l	d4-d6/a0/a2-a4,-(sp)
	bsr	rc_bmp_point
	bsr	rc_red_pix
	movem.l	(sp)+,d4-d6/a0/a2-a4
	dbra	d4,.x
	addq.w	#1,d6
	cmp.w	rc_r_h,d6
	blo	.y
	move.w	rc_bmp_h,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.l	rc_a6,a6
	rts

; d0.w = ligne de l'image (du haut), a1 = 1920 octets (B, V, R lus) ; registres gardes
rc_bmp_ligne:
	movem.l	d0-d7/a0-a6,-(sp)
	moveq	#0,d1
	move.w	d0,d1
	tst.w	rc_bmp_haut
	bne.s	.h
	neg.l	d1
	add.l	#399,d1			; (BMP : du bas vers le haut, sauf hauteur negative)
.h:	move.l	d1,d0			; x 1920
	lsl.l	#7,d1
	lsl.l	#7,d0
	lsl.l	#4,d0
	sub.l	d1,d0
	add.l	rc_bmp_off,d0
	clr.w	-(sp)
	move.w	rc_bmp_h,-(sp)
	move.l	d0,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	4*9(sp),a3		; (a1 sauve)
	move.l	a3,-(sp)
	move.l	#1920,-(sp)
	move.w	rc_bmp_h,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; moyenne d'un point depuis les lignes du BMP
rc_bmp_point:
	clr.l	rc_s0
	clr.l	rc_s1
	clr.l	rc_s2
	clr.l	rc_sn
	move.l	rc_i0_a,a4
	move.l	rc_wy,a1
	move.w	rc_ny,d7
	subq.w	#1,d7
.ey:	move.w	(a1)+,d4
	move.w	rc_j0,d0
	mulu.w	#3,d0
	lea	(a4,d0.l),a0
	move.l	rc_wx,a2
	move.w	rc_nx,d5
	subq.w	#1,d5
.ex:	move.w	(a2)+,d3
	move.w	d4,d1
	mulu.w	d3,d1
	add.l	d1,rc_sn
	moveq	#0,d1
	move.b	(a0)+,d1		; B
	mulu.w	d4,d1
	mulu.w	d3,d1
	add.l	d1,rc_s2
	moveq	#0,d1
	move.b	(a0)+,d1		; V
	mulu.w	d4,d1
	mulu.w	d3,d1
	add.l	d1,rc_s1
	moveq	#0,d1
	move.b	(a0)+,d1		; R
	mulu.w	d4,d1
	mulu.w	d3,d1
	add.l	d1,rc_s0
	dbra	d5,.ex
	lea	1920(a4),a4
	dbra	d7,.ey
	rts

; PhotoChrome (make_pcs.convertir) : rc_rvb (w, h : mots en parametre), a partir de la ligne sy ; 408 x 199
PCS_L		equ	408
PCS_N		equ	199
PCS_UN		equ	16
PCS_NIV		equ	272
PCS_MIN		equ	-1024
PCS_MAX		equ	5120

op_pcsx:
	move.w	#1,pc_exact
	bra.s	pc_op
; le tableau des disques (recette_ste.py intro) : w, h, sy, puis les valeurs finales des PCS_NV variables de chaque ligne
; (mots $0RGB, niveaux du STE ; make_pcs.convertir, VALS) : seul le dernier passage (pc_ligne_p)
op_pcsp:
	clr.w	pc_exact
	move.w	#1,pc_pal
	lea	6(a6),a0
	move.l	a0,pc_pv
	bsr.s	pc_op
	clr.w	pc_pal
	add.l	#2*PCS_NV*PCS_N,a6
	rts
op_pcs:	clr.w	pc_exact
pc_op:	move.w	(a6)+,pc_w
	addq.l	#2,a6			; (h)
	move.w	(a6)+,pc_sy
	movem.l	a5-a6,-(sp)
	lea	pc_t_entete(pc),a0
	moveq	#8,d0
	bsr	rc_emit
	move.l	#160,d0
	bsr	rc_zero
	lea	pc_e0,a0		; erreurs : 410 x 3 mots
	move.w	#2*410*3-1,d0
.ze:	clr.w	(a0)+
	dbra	d0,.ze
	bsr	pc_carres
	lea	pc_val,a0		; valeurs de la ligne precedente : noir
	move.w	#PCS_NV*3-1,d0
.zv:	clr.w	(a0)+
	dbra	d0,.zv
	lea	pc_fq,a0		; Q 0-5 : noir (mots r, v, b)
	moveq	#6*3+6*3-1,d0
.zq:	clr.w	(a0)+
	dbra	d0,.zq
	move.l	rc_pc_c,a0		; (derniere rangee : couleurs 6-11 seulement, le reste a zero)
	lea	20*PCS_N+12(a0),a0
	clr.l	(a0)+
	clr.l	(a0)
	clr.w	pc_y
.ligne:	tst.w	pc_exact
	bne.s	.lx
	tst.w	pc_pal
	bne.s	.lp
	bsr	pc_ligne
	bra.s	.ls
.lp:	bsr	pc_ligne_p
	bra.s	.ls
.lx:	bsr	pc_ligne_x
.ls:	addq.w	#1,pc_y
	cmp.w	#PCS_N,pc_y
	blo.s	.ligne
	move.l	#224*2,d0		; (2 lignes de plus)
	bsr	rc_zero
	move.l	rc_pc_b,a0
	move.l	#84*PCS_N,d0
	bsr	rc_emit
	move.l	rc_pc_c,a0
	move.l	#20*(PCS_N+1),d0
	bsr	rc_emit
	movem.l	(sp)+,a5-a6
	rts
pc_t_entete:	dc.b	"PCS1",0,PCS_N,0,0
	even

; carres ponderes des ecarts : pc_sq : [composante 3][ecart -401..401], longs (entrees centrales : PC_SQ_R, _V, _B)
PC_SQ_R		equ	pc_sq+1604
PC_SQ_V		equ	pc_sq+1604+3212
PC_SQ_B		equ	pc_sq+1604+6424
pc_carres:
	lea	pc_sq,a0
	lea	pc_poids(pc),a1
	moveq	#2,d2
.c:	move.w	(a1)+,d3
	move.w	#-401,d1
.e:	move.w	d1,d0
	muls.w	d1,d0			; (jusqu'a 160801 : plus de 16 bits, pas de mulu)
	move.l	d0,d4
	add.l	d0,d0			; x 2
	cmp.w	#2,d3
	beq.s	.st
	cmp.w	#4,d3
	bne.s	.x3
	add.l	d0,d0			; x 4
	bra.s	.st
.x3:	add.l	d4,d0			; x 3
.st:	move.l	d0,(a0)+
	addq.w	#1,d1
	cmp.w	#401,d1
	ble.s	.e
	dbra	d2,.c
	rts
pc_poids:	dc.w	3,4,2

; une ligne
pc_ligne:
	bsr	pc_lire_src
	lea	pc_src,a0		; cible = source + erreur, bornee
	lea	pc_e0+6,a1
	lea	pc_cib,a2
	move.w	#PCS_L*3-1,d7
.c:	move.w	(a0)+,d0
	add.w	(a1)+,d0
	bsr	pc_borne
	move.w	d0,(a2)+
	dbra	d7,.c
	bsr	pc_vars
	; k-moyennes simples
	lea	pcs_depart,a0
	lea	pc_cent,a1
	moveq	#15,d7
.dp:	move.w	(a0)+,d0
	mulu.w	#6,d0
	lea	pc_cib,a2
	add.l	d0,a2
	move.w	(a2)+,(a1)+
	move.w	(a2)+,(a1)+
	move.w	(a2)+,(a1)+
	dbra	d7,.dp
	moveq	#2,d7			; ITER_DEPART - 1
.it:	move.w	d7,-(sp)
	bsr	pc_iter_depart
	move.w	(sp)+,d7
	dbra	d7,.it
	lea	pcs_vc,a0		; variables libres : le centre de leur couleur
	lea	pc_libre,a1
	lea	pc_val,a2
	moveq	#PCS_NV-1,d7
.v:	moveq	#0,d0
	move.b	(a0)+,d0
	tst.b	(a1)+
	beq.s	.vn
	mulu.w	#6,d0
	lea	pc_cent,a3
	add.w	d0,a3
	move.w	(a3)+,(a2)
	move.w	(a3)+,2(a2)
	move.w	(a3)+,4(a2)
.vn:	addq.l	#6,a2
	dbra	d7,.v
	; k-moyennes contraintes
	moveq	#3,d7			; ITER - 1
.ic:	move.w	d7,-(sp)
	bsr	pc_iter_contr
	move.w	(sp)+,d7
	dbra	d7,.ic
	; niveaux du STE
	lea	pc_libre,a1
	lea	pc_val,a2
	moveq	#PCS_NV-1,d7
.nv:	tst.b	(a1)+
	beq.s	.nvn
	moveq	#2,d6
	move.l	a2,a3
.nc3:	move.w	(a3),d0
	bsr	pc_niveau
	move.w	d0,(a3)+
	dbra	d6,.nc3
.nvn:	addq.l	#6,a2
	dbra	d7,.nv
	; choix des pixels, diffusion d'erreur
pc_ligne_fin:
	bsr	pc_diffuse
	; image de la ligne
	bsr	pc_sortir
	; palettes de la ligne ; valeurs fixees de la suivante
	bsr	pc_palettes
	lea	pc_e0,a0		; erreurs : la ligne suivante devient la courante
	lea	pc_e1,a1
	move.w	#410*3-1,d0
.ee:	move.w	(a1),(a0)+
	clr.w	(a1)+
	dbra	d0,.ee
	rts

; une ligne, valeurs des variables donnees (op_pcsp) : pc_val depuis pc_pv, puis la fin de pc_ligne
pc_ligne_p:
	bsr	pc_lire_src
	move.l	pc_pv,a0
	lea	pc_val,a1
	moveq	#PCS_NV-1,d7
.v:	move.w	(a0)+,d1
	moveq	#8,d2			; r, v, b
.c:	move.w	d1,d0
	lsr.w	d2,d0
	and.w	#15,d0
	mulu.w	#PCS_NIV,d0
	move.w	d0,(a1)+
	subq.w	#4,d2
	bpl.s	.c
	dbra	d7,.v
	move.l	a0,pc_pv
	bra	pc_ligne_fin

; une ligne, couleurs exactes (make_pcs.convertir_exact) : chaque couleur prend une variable libre
pc_ligne_x:
	bsr	pc_lire_src
	bsr	pc_vars
	lea	pcs_vp+14,a0		; couleur 0 noire dans les 3 palettes (convertir_exact)
	bsr	pc_fixe_noir
	lea	pc_src,a0		; pc_xc : couleur de chaque pixel, 12 bits
	lea	pc_xc,a1
	move.w	#PCS_L-1,d7
.c:	moveq	#2,d2
	moveq	#0,d1
.c3:	move.w	(a0)+,d0
	lsr.w	#4,d0
	and.w	#15,d0
	lsl.w	#4,d1
	or.w	d0,d1
	dbra	d2,.c3
	move.w	d1,(a1)+
	dbra	d7,.c
	lea	pc_libre,a0		; pc_xv : couleur de chaque variable, -1 : libre (sa valeur a 0)
	lea	pc_val,a1
	lea	pc_xv,a2
	moveq	#PCS_NV-1,d7
.v:	tst.b	(a0)+
	beq.s	.vf
	clr.w	(a1)+
	clr.w	(a1)+
	clr.w	(a1)+
	move.w	#-1,(a2)+
	bra.s	.vs
.vf:	moveq	#2,d2
	moveq	#0,d1
.v3:	moveq	#0,d0
	move.w	(a1)+,d0
	divu.w	#PCS_NIV,d0
	lsl.w	#4,d1
	or.w	d0,d1
	dbra	d2,.v3
	move.w	d1,(a2)+
.vs:	dbra	d7,.v
	move.w	#$4000,(a2)		; indice interdit (pcs_ax) : jamais egal ni libre, le plus lointain
	lea	pc_xc,a1
	lea	pcs_ax,a2
	lea	pc_idx,a3
	lea	pc_xv,a4
	moveq	#0,d7
.x:	move.w	(a1)+,d0
	move.l	a2,a0
	moveq	#0,d1
	moveq	#0,d6
.k:	move.b	(a0)+,d1
	add.w	d1,d1
	cmp.w	(a4,d1.w),d0
	beq.s	.t
	addq.w	#1,d6
	cmp.w	#16,d6
	blo.s	.k
	bsr	pc_x_place
.t:	move.b	d6,(a3)+
	lea	16(a2),a2
	addq.w	#1,d7
	cmp.w	#PCS_L,d7
	blo.s	.x
	bsr	pc_sortir
	bra	pc_palettes

; d0.w = couleur sans variable au pixel d7.w, a2 = ses 16 variables, a4 = pc_xv -> d6.w = indice choisi ; d0 et d7 gardes
pc_x_place:
	movem.l	d0/d7/a0-a3,-(sp)
	lea	pc_xc+2*PCS_L,a0	; sa derniere utilisation
	move.w	#PCS_L-1,d5
.l:	cmp.w	-(a0),d0
	dbeq	d5,.l
	move.w	#-1,pc_xbj		; la plus courte qui tient jusque-la, sinon la plus longue
	move.w	#-1,pc_xlj
	lea	pcs_dom,a1
	moveq	#0,d6
	moveq	#0,d1
.k:	move.b	(a2,d6.w),d1
	move.w	d1,d2
	add.w	d2,d2
	tst.w	(a4,d2.w)		; (-1 : libre)
	bpl.s	.n
	add.w	d2,d2
	move.w	(a1,d2.w),d3		; fin de son domaine
	add.w	2(a1,d2.w),d3
	subq.w	#1,d3
	cmp.w	d5,d3
	blt.s	.lg
	tst.w	pc_xbj
	bmi.s	.bb
	cmp.w	pc_xbf,d3
	bge.s	.lg
.bb:	move.w	d3,pc_xbf
	move.w	d6,pc_xbj
.lg:	tst.w	pc_xlj
	bmi.s	.ll
	cmp.w	pc_xlf,d3
	ble.s	.n
.ll:	move.w	d3,pc_xlf
	move.w	d6,pc_xlj
.n:	addq.w	#1,d6
	cmp.w	#16,d6
	blo.s	.k
	move.w	pc_xbj,d6
	bpl.s	.pris
	move.w	pc_xlj,d6
	bmi.s	.proche
.pris:	moveq	#0,d1			; la variable prend la couleur
	move.b	(a2,d6.w),d1
	move.w	d1,d2
	add.w	d2,d2
	move.w	d0,(a4,d2.w)
	mulu.w	#6,d1
	lea	pc_val,a0
	add.w	d1,a0
	move.w	d0,d1			; (r, v, b : niveaux x NIV)
	lsr.w	#8,d1
	mulu.w	#PCS_NIV,d1
	move.w	d1,(a0)+
	move.w	d0,d1
	lsr.w	#4,d1
	and.w	#15,d1
	mulu.w	#PCS_NIV,d1
	move.w	d1,(a0)+
	move.w	d0,d1
	and.w	#15,d1
	mulu.w	#PCS_NIV,d1
	move.w	d1,(a0)
	bra.s	.f
.proche:				; plus de place : la plus proche, la premiere des ex aequo (poids 3, 4, 2)
	moveq	#-1,d4
	moveq	#0,d3
.pk:	moveq	#0,d1
	move.b	(a2,d3.w),d1
	add.w	d1,d1
	move.w	(a4,d1.w),d1
	move.w	d1,d5			; r
	lsr.w	#8,d5
	move.w	d0,d2
	lsr.w	#8,d2
	sub.w	d2,d5
	muls.w	d5,d5
	mulu.w	#3,d5
	move.l	d5,a0
	move.w	d1,d5			; v
	lsr.w	#4,d5
	and.w	#15,d5
	move.w	d0,d2
	lsr.w	#4,d2
	and.w	#15,d2
	sub.w	d2,d5
	muls.w	d5,d5
	lsl.w	#2,d5
	add.w	d5,a0
	and.w	#15,d1			; b
	move.w	d0,d2
	and.w	#15,d2
	sub.w	d2,d1
	muls.w	d1,d1
	add.w	d1,d1
	add.w	d1,a0
	move.l	a0,d1
	cmp.l	d4,d1
	bhs.s	.pn
	move.l	d1,d4
	move.w	d3,d6
.pn:	addq.w	#1,d3
	cmp.w	#16,d3
	blo.s	.pk
.f:	movem.l	(sp)+,d0/d7/a0-a3
	rts

; pc_src : les pixels de la ligne pc_y (40-359 : l'image)
pc_lire_src:
	lea	pc_src,a0
	move.w	pc_y,d0
	add.w	pc_sy,d0
	mulu.w	pc_w,d0
	move.l	d0,d1
	add.l	d0,d0
	add.l	d1,d0			; x 3
	move.l	rc_rvb,a1
	add.l	d0,a1
	move.w	#PCS_L-1,d7
	moveq	#0,d6			; x
.s:	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	cmp.w	#40,d6
	blo.s	.st
	cmp.w	#360,d6
	bhs.s	.st
	move.b	(a1)+,d0
	move.b	(a1)+,d1
	move.b	(a1)+,d2
	lsl.w	#4,d0
	lsl.w	#4,d1
	lsl.w	#4,d2
.st:	move.w	d0,(a0)+
	move.w	d1,(a0)+
	move.w	d2,(a0)+
	addq.w	#1,d6
	dbra	d7,.s
	rts

; variables libres et fixees (couleur 0 noire a gauche, valeurs de la ligne precedente)
pc_vars:
	lea	pc_libre,a0
	moveq	#PCS_NV-1,d0
.l:	move.b	#1,(a0)+
	dbra	d0,.l
	lea	pcs_vp,a0		; couleur 0 : noire a gauche
	moveq	#0,d0
	bsr	pc_fixe_noir
	lea	pcs_vp+28,a0
	bsr	pc_fixe_noir
	lea	pcs_vq,a2		; Q 0-5 : fixees (valeurs de la ligne precedente)
	lea	pc_fq,a3
	moveq	#5,d7
.q:	moveq	#0,d0
	move.b	(a2)+,d0
	bsr	pc_fixe
	dbra	d7,.q
	tst.w	pc_y
	beq.s	.nc
	lea	pcs_vq+6,a2		; C 6-11 : fixees par la ligne precedente (N)
	lea	pc_fq+6*6,a3
	moveq	#5,d7
.cf:	moveq	#0,d0
	move.b	(a2)+,d0
	bsr	pc_fixe
	dbra	d7,.cf
.nc:	rts

; d0.w -> borne a MIN, MAX
pc_borne:
	cmp.w	#PCS_MIN,d0
	bge.s	.h
	move.w	#PCS_MIN,d0
	rts
.h:	cmp.w	#PCS_MAX,d0
	ble.s	.r
	move.w	#PCS_MAX,d0
.r:	rts

; a0 = rang de la variable -> fixee a 0 (absente : rien)
pc_fixe_noir:
	moveq	#0,d0
	move.b	(a0),d0
	cmp.b	#-1,d0
	beq.s	.r
	lea	pc_libre,a1
	clr.b	(a1,d0.w)
	mulu.w	#6,d0
	lea	pc_val,a1
	clr.w	(a1,d0.w)
	clr.w	2(a1,d0.w)
	clr.w	4(a1,d0.w)
.r:	rts

; d0.w = variable (ou $ff), a3 = valeur (3 mots ; avance)
pc_fixe:
	cmp.b	#-1,d0
	bne.s	.ok
	addq.l	#6,a3
	rts
.ok:	lea	pc_libre,a1
	clr.b	(a1,d0.w)
	mulu.w	#6,d0
	lea	pc_val,a1
	move.w	(a3)+,(a1,d0.w)
	move.w	(a3)+,2(a1,d0.w)
	move.w	(a3)+,4(a1,d0.w)
	rts

; d0.w (unites) -> niveau du STE en unites
pc_niveau:
	add.w	#PCS_NIV/2,d0
	bpl.s	.p
	moveq	#0,d0
	rts
.p:	ext.l	d0
	divu.w	#PCS_NIV,d0
	cmp.w	#15,d0
	bls.s	.m
	moveq	#15,d0
.m:	mulu.w	#PCS_NIV,d0
	rts

; distance : d0-d2 = cible (mots), a0 = valeur -> d5.l ; d3, d4 et a4 detruits
pc_macro_dist	macro
	move.w	d0,d3
	sub.w	(a0)+,d3
	asr.w	#4,d3
	bpl.s	.m1\@
	neg.w	d3
.m1\@:	add.w	d3,d3
	add.w	d3,d3
	move.l	(a4,d3.w),d5
	move.w	d1,d3
	sub.w	(a0)+,d3
	asr.w	#4,d3
	bpl.s	.m2\@
	neg.w	d3
.m2\@:	add.w	d3,d3
	add.w	d3,d3
	add.w	#3212,d3
	add.l	(a4,d3.w),d5
	move.w	d2,d3
	sub.w	(a0)+,d3
	asr.w	#4,d3
	bpl.s	.m3\@
	neg.w	d3
.m3\@:	add.w	d3,d3
	add.w	d3,d3
	add.w	#6424,d3
	add.l	(a4,d3.w),d5
	endm

; meme distance, composante par composante (le vert pese le plus), et abandon des qu'elle atteint la meilleure d4 (le gagnant
; reste le premier minimum, comme argmin) : a0 = valeur, inchange ; a4, a5, a6 = PC_SQ_V, _R, _B ; d3, d5 detruits
pc_dist_ab	macro
	move.w	d1,d3
	sub.w	2(a0),d3
	asr.w	#2,d3
	and.w	#-4,d3
	move.l	(a4,d3.w),d5
	cmp.l	d4,d5
	bhs.s	\1
	move.w	d0,d3
	sub.w	(a0),d3
	asr.w	#2,d3
	and.w	#-4,d3
	add.l	(a5,d3.w),d5
	cmp.l	d4,d5
	bhs.s	\1
	move.w	d2,d3
	sub.w	4(a0),d3
	asr.w	#2,d3
	and.w	#-4,d3
	add.l	(a6,d3.w),d5
	cmp.l	d4,d5
	bhs.s	\1
	endm

pc_iter_depart:
	lea	pc_som,a0		; sommes : 16 x (3 longs, 1 long nombre)
	moveq	#16*4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	pc_cib,a1
	lea	PC_SQ_V,a4
	lea	PC_SQ_R,a5
	lea	PC_SQ_B,a6
	move.w	#PCS_L-1,d7
.x:	move.w	(a1)+,d0
	move.w	(a1)+,d1
	move.w	(a1)+,d2
	moveq	#-1,d4			; meilleure distance
	lea	pc_cent,a0
	moveq	#15,d6
.k:	pc_dist_ab .pp
	move.l	d5,d4
	move.w	d6,rc_q3
.pp:	addq.l	#6,a0
	dbra	d6,.k
	moveq	#15,d6
	sub.w	rc_q3,d6
	lsl.w	#4,d6
	lea	pc_som,a0
	add.w	d6,a0
	bsr	pc_ajoute
	dbra	d7,.x
	lea	pc_som,a0
	lea	pc_cent,a1
	moveq	#15,d7
.c:	tst.l	12(a0)
	beq.s	.cn
	bsr	pc_moyenne
	bra.s	.cs
.cn:	addq.l	#6,a1
.cs:	lea	16(a0),a0
	dbra	d7,.c
	rts

; d0-d2 (valeurs) ajoutees a la somme a0
pc_ajoute:
	add.w	#-PCS_MIN,d0
	add.w	#-PCS_MIN,d1
	add.w	#-PCS_MIN,d2
	moveq	#0,d3
	move.w	d0,d3
	add.l	d3,(a0)
	move.w	d1,d3
	add.l	d3,4(a0)
	move.w	d2,d3
	add.l	d3,8(a0)
	addq.l	#1,12(a0)
	rts

; a0 = somme, a1 = 3 mots -> moyennes (a1 avance)
pc_moyenne:
	movem.l	d2-d4/a0,-(sp)
	move.l	12(a0),d2
	move.l	d2,d3
	lsr.l	#1,d3
	moveq	#2,d4
.c:	move.l	(a0)+,d0
	add.l	d3,d0
	divu.w	d2,d0
	and.l	#$ffff,d0
	add.w	#PCS_MIN,d0
	move.w	d0,(a1)+
	dbra	d4,.c
	movem.l	(sp)+,d2-d4/a0
	rts

pc_iter_contr:
	lea	pc_som,a0
	move.w	#PCS_NV*4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	pc_cib,a1
	lea	pcs_a,a2
	lea	PC_SQ_V,a4
	lea	PC_SQ_R,a5
	lea	PC_SQ_B,a6
	lea	pc_val,a3
	move.l	#pc_pire,pc_pp
	move.w	#PCS_L-1,d7
.x:	move.w	(a1)+,d0
	move.w	(a1)+,d1
	move.w	(a1)+,d2
	moveq	#-1,d4
	moveq	#15,d6
.k:	moveq	#0,d3
	move.b	(a2)+,d3
	add.w	d3,d3
	move.w	d3,d5
	add.w	d3,d3
	add.w	d5,d3			; x 6
	lea	(a3,d3.w),a0
	pc_dist_ab .pp
	move.l	d5,d4
	move.b	-1(a2),rc_q3+1
.pp:	dbra	d6,.k
	move.l	pc_pp,a0		; (le pixel le plus mal servi)
	move.l	d4,(a0)+
	move.l	a0,pc_pp
	clr.b	rc_q3
	move.w	rc_q3,d6
	lsl.w	#4,d6
	lea	pc_som,a0
	add.w	d6,a0
	bsr	pc_ajoute
	dbra	d7,.x
	; nouvelles valeurs, dans l'ordre des variables
	lea	pc_som,a2
	lea	pc_libre,a3
	lea	pc_val,a4
	lea	pcs_dom,a5
	moveq	#PCS_NV-1,d7
.v:	tst.b	(a3)+
	beq.s	.vn
	tst.l	12(a2)
	beq.s	.vide
	move.l	a2,a0
	move.l	a4,a1
	bsr	pc_moyenne
	bra.s	.vn
.vide:	move.w	(a5),d0			; premier pixel du domaine
	move.w	2(a5),d1		; nombre
	beq.s	.vn
	lea	pc_pire,a0
	move.w	d0,d2
	add.w	d2,d2
	add.w	d2,d2
	add.w	d2,a0
	move.l	a0,d4			; le premier maximum
	move.l	(a0)+,d3
	subq.w	#2,d1
	bmi.s	.mf
.m:	move.l	(a0)+,d5
	cmp.l	d3,d5
	bls.s	.mn
	move.l	d5,d3
	move.l	a0,d4
	subq.l	#4,d4
.mn:	dbra	d1,.m
.mf:
	move.l	d4,a0
	clr.l	(a0)			; pire[x] = 0
	sub.l	#pc_pire,d4
	lsr.l	#2,d4
	mulu.w	#6,d4
	lea	pc_cib,a0
	add.l	d4,a0
	move.w	(a0)+,(a4)
	move.w	(a0)+,2(a4)
	move.w	(a0)+,4(a4)
.vn:	lea	16(a2),a2
	addq.l	#6,a4
	addq.l	#4,a5
	dbra	d7,.v
	rts

; choix des pixels (diffusion d'erreur) -> pc_idx
pc_diffuse:
	lea	pc_src,a1
	lea	pc_e0+6,a2
	lea	pcs_a,a3
	lea	pc_e1,a6
	lea	pc_idx,a5
	lea	PC_SQ_R,a4
	clr.w	pc_rep
	clr.w	pc_rep+2
	clr.w	pc_rep+4
	move.w	#PCS_L-1,d7
.x:	move.w	(a1)+,d0		; t = source + erreur + report, borne
	add.w	(a2)+,d0
	add.w	pc_rep,d0
	bsr	pc_borne
	move.w	(a1)+,d1
	add.w	(a2)+,d1
	add.w	pc_rep+2,d1
	exg	d0,d1
	bsr	pc_borne
	exg	d0,d1
	move.w	(a1)+,d2
	add.w	(a2)+,d2
	add.w	pc_rep+4,d2
	exg	d0,d2
	bsr	pc_borne
	exg	d0,d2
	moveq	#-1,d4
	moveq	#0,d6
.k:	moveq	#0,d3
	move.b	(a3)+,d3
	move.w	d3,d5
	add.w	d3,d3
	add.w	d5,d3
	add.w	d3,d3
	lea	pc_val,a0
	add.w	d3,a0
	move.l	a0,-(sp)
	pc_macro_dist
	move.l	(sp)+,a0
	cmp.l	d4,d5
	bhs.s	.pp
	move.l	d5,d4
	move.l	a0,pc_vm
	move.w	d6,rc_q3
.pp:	addq.w	#1,d6
	cmp.w	#16,d6
	blo.s	.k
	move.b	rc_q3+1,(a5)+
	move.l	pc_vm,a0
	lea	pc_rep,a4
	bsr	pc_erreur
	move.w	d1,d0
	bsr	pc_erreur
	move.w	d2,d0
	bsr	pc_erreur
	lea	PC_SQ_R,a4
	addq.l	#6,a6
	dbra	d7,.x
	rts

; d0.w = t, a0 = valeur (avance), a4 = report (avance), a6 = erreurs de la ligne suivante : x, x + 1, x + 2 (une composante)
pc_erreur:
	movem.l	d1-d3,-(sp)
	sub.w	(a0)+,d0
	muls.w	#27,d0
	asr.l	#5,d0			; q
	move.w	d0,d1
	muls.w	#7,d1
	asr.l	#4,d1
	move.w	d1,(a4)+
	move.w	d0,d1
	muls.w	#3,d1
	asr.l	#4,d1
	move.l	a4,d3			; composante : rang (a4 - pc_rep) / 2 - 1
	sub.l	#pc_rep+2,d3
	add.w	d1,(a6,d3.w)
	move.w	d0,d1
	muls.w	#5,d1
	asr.l	#4,d1
	add.w	d1,6(a6,d3.w)
	asr.w	#4,d0
	add.w	d0,12(a6,d3.w)
	movem.l	(sp)+,d1-d3
	rts

; pc_idx -> 208 octets (26 groupes de 4 plans ; les 8 derniers pixels : 0), 16 octets nuls
pc_sortir:
	lea	pc_idx,a2
	moveq	#24,d7
.g:	move.l	a2,a0
	bsr	rc_c2p
	lea	16(a2),a2
	bsr	pc_plans
	dbra	d7,.g
	moveq	#7,d0			; (le 26e groupe : 8 pixels)
	lea	pc_g8,a0
	move.l	a2,a1
.c:	move.b	(a1)+,(a0)+
	dbra	d0,.c
	clr.l	(a0)+
	clr.l	(a0)+
	lea	pc_g8,a0
	bsr	rc_c2p
	bsr	pc_plans
	moveq	#16,d0
	bra	rc_zero
pc_plans:
	move.w	d3,-(sp)
	move.w	d2,-(sp)
	move.w	d1,-(sp)
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	move.w	(sp)+,d0
	bsr	rc_emitw
	move.w	(sp)+,d0
	bra	rc_emitw

; variable d0.w -> d0.w : mot du STE (valeurs : multiples de NIV)
pc_ste:	cmp.b	#-1,d0
	bne.s	.ok
	moveq	#0,d0
	rts
.ok:	movem.l	d1-d3/a0,-(sp)
	mulu.w	#6,d0
	lea	pc_val,a0
	add.w	d0,a0
	moveq	#0,d3
	moveq	#2,d2
.c:	moveq	#0,d0
	move.w	(a0)+,d0
	divu.w	#PCS_NIV,d0
	move.w	d0,d1
	lsr.w	#1,d0
	and.w	#1,d1
	lsl.w	#3,d1
	or.w	d1,d0
	lsl.w	#4,d3
	or.w	d0,d3
	dbra	d2,.c
	move.w	d3,d0
	movem.l	(sp)+,d1-d3/a0
	rts

; bch [3][14], cch[y][10] ; cch[y + 1] 6-11 ; valeurs fixees de la ligne suivante
pc_palettes:
	move.l	rc_pc_b,a1
	move.w	pc_y,d0
	mulu.w	#84,d0
	add.l	d0,a1
	lea	pcs_vp,a2
	moveq	#3*14-1,d7
.b:	moveq	#0,d0
	move.b	(a2)+,d0
	bsr	pc_ste
	move.w	d0,(a1)+
	dbra	d7,.b
	move.l	rc_pc_c,a1
	move.w	pc_y,d0
	mulu.w	#20,d0
	add.l	d0,a1
	lea	pcs_vq+6,a2
	moveq	#9,d7
.c:	moveq	#0,d0
	move.b	(a2)+,d0
	bsr	pc_ste
	move.w	d0,(a1)+
	dbra	d7,.c
	moveq	#5,d7			; cch[y + 1], 6-11 : N
.n:	moveq	#0,d0
	move.b	(a2)+,d0
	bsr	pc_ste
	move.w	d0,(a1)+
	dbra	d7,.n
	; Q 0-5 = P 2, c ; C 6-11 = N
	lea	pcs_vp+28,a2
	lea	pc_fq,a3
	moveq	#5,d7
.q:	bsr.s	pc_garde
	dbra	d7,.q
	lea	pcs_vq+6+10,a2
	moveq	#5,d7
.k:	bsr.s	pc_garde
	dbra	d7,.k
	rts
pc_garde:
	moveq	#0,d0
	move.b	(a2)+,d0
	cmp.b	#-1,d0
	bne.s	.ok
	clr.w	(a3)+
	clr.w	(a3)+
	clr.w	(a3)+
	rts
.ok:	mulu.w	#6,d0
	lea	pc_val,a0
	add.w	d0,a0
	move.w	(a0)+,(a3)+
	move.w	(a0)+,(a3)+
	move.w	(a0)+,(a3)+
	rts

	section	bss
pc_w:		ds.w	1
pc_pal:		ds.w	1		; op_pcsp : valeurs donnees (pc_pv : celles de la ligne suivante)
pc_pv:		ds.l	1
pc_sy:		ds.w	1
pc_y:		ds.w	1
pc_rep:		ds.w	3
pc_vm:		ds.l	1
rc_i0_a:	ds.l	1
rc_bmp_off:	ds.l	1
rc_bmp_ok:	ds.w	1
rc_bmp_haut:	ds.w	1
rc_bmp_h:	ds.w	1
rc_pc_b:	ds.l	1
rc_pc_c:	ds.l	1
pc_libre:	ds.b	PCS_NV
	even
pc_val:		ds.w	3*PCS_NV
pc_fq:		ds.w	3*12
pc_cent:	ds.w	3*16
pc_som:		ds.l	4*PCS_NV
pc_e0:		ds.w	3*410
pc_e1:		ds.w	3*410
pc_src:		ds.w	3*PCS_L
pc_cib:		ds.w	3*PCS_L
pc_pire:	ds.l	PCS_L
pc_idx:		ds.b	PCS_L
pc_g8:		ds.b	16
	even
pc_sq:		ds.l	3*803
pc_xc:		ds.w	PCS_L
pc_xv:		ds.w	PCS_NV+1
pc_pp:		ds.l	1
pc_exact:	ds.w	1
pc_xbf:		ds.w	1
pc_xbj:		ds.w	1
pc_xlf:		ds.w	1
pc_xlj:		ds.w	1
	section	text
	include	"pcs_tables.i"

; convt.s - CONVT.PRG : essai du convertisseur 68000 (scripts/conv_test.sh) : disques du joueur sur C: -> CONV\Snn.BIN (28
; etats), CONV\MEMJEU.BIN, temps en 1/200 s sur la console. GEMDOS seul, pas de video.
	section	text
start:	move.l	4(sp),a5
	lea	stack_top,sp
	move.l	$0c(a5),d0
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	pea	n_dir
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	clock
	move.l	d0,t0
	bsr	ct_sources
	tst.l	d0
	bne	.err
	lea	n_mem,a0
	move.l	cv_mem_game,a1
	move.l	#$80000,d0
	bsr	ct_write
	lea	tx_mem,a0
	bsr	stamp
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,slot
	moveq	#0,d7
.s:	move.l	cv_mem_game,a0
	move.l	slot,a1
	move.w	d7,d0
	bsr	cv_state
	tst.l	d0
	bne	.err
	lea	tx_st,a0
	bsr	stamp
	lea	n_st,a0
	move.w	d7,d1
	ext.l	d1
	divu.w	#10,d1
	add.b	#'0',d1
	move.b	d1,6(a0)
	swap	d1
	add.b	#'0',d1
	move.b	d1,7(a0)
	move.l	slot,a1
	move.l	#$80000,d0
	bsr	ct_write
	addq.w	#1,d7
	cmp.w	#CV_ST_COUNT,d7
	blo.s	.s
	bsr	essai_recette
	tst.l	d0
	bne	.err
	pea	tx_ok
	bsr	ct_print
	bra	.q
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
.err:	move.l	d0,-(sp)
	bsr	ct_print
.q:	clr.w	-(sp)
	pea	n_quit
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	-(sp)
	trap	#1
; les recettes : chaque sortie dans CONV\Rnnn.BIN, temps sur la console
essai_recette:
	move.l	cv_mem_game,a0		; (table des fichiers gardee, la memoire du jeu rendue)
	move.l	cv_table,d0
	lea	(a0,d0.l),a0
	lea	table_c,a1
	move.w	#44*8/4-1,d0
.t:	move.l	(a0)+,(a1)+
	dbra	d0,.t
	move.l	cv_mem_game,a0
	bsr	ct_free
	lea	table_c,a0
	sub.l	cv_table,a0
	move.l	a0,cv_mem_game
	move.l	slot,a0
	bsr	ct_free
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,rc_pl_a
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,rc_pl_a+4
	move.w	#-1,rc_pl_i
	move.w	#-1,rc_pl_i+2
	bsr	rc_init
	beq	.nomem
	move.l	#fl_ecrit,rc_flush_hook
	move.l	#fl_fin,rc_fin_hook
	move.l	#fl_etat,rc_st_hook
	moveq	#-1,d0			; memoire libre
	bsr	ct_alloc
	bsr	memo
	lea	rc_code,a0
	bra	rc_run
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
	rts
RC_PLACES	equ	2

; a0 = donnees, d0.l = longueur
fl_ecrit:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a3
	move.l	d0,d3
	move.w	fl_h,d6
	bne.s	.w
	bsr	fl_nom
	clr.w	-(sp)
	pea	n_r
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d6
	move.w	d0,fl_h
.w:	move.l	a3,-(sp)
	move.l	d3,-(sp)
	move.w	d6,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts
fl_nom:	moveq	#0,d1
	move.w	rc_out_n,d1
	lea	n_r+6,a0
	divu.w	#100,d1
	add.b	#'0',d1
	move.b	d1,(a0)+
	clr.w	d1
	swap	d1
	divu.w	#10,d1
	add.b	#'0',d1
	move.b	d1,(a0)+
	swap	d1
	add.b	#'0',d1
	move.b	d1,(a0)
	rts
; d7.w : sortie finie
fl_fin:	movem.l	d0-d7/a0-a6,-(sp)
	move.w	fl_h,d0
	bne.s	.c
	bsr	fl_nom			; (sortie vide)
	clr.w	-(sp)
	pea	n_r
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
.c:	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	fl_h
	lea	tx_r,a0
	bsr	stamp
	moveq	#-1,d0
	bsr	ct_alloc
	bsr	memo
	movem.l	(sp)+,d0-d7/a0-a6
	rts
; d0.l : memoire libre sur la console
memo:	movem.l	d0-d7/a0-a6,-(sp)
	lea	tx_lib,a0
	bsr	stamp0
	movem.l	(sp)+,d0-d7/a0-a6
	rts
; d0.w = etat, a0 = place -> d0.l = 0, ou message
fl_etat:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a3
	lea	n_st,a0
	ext.l	d0
	divu.w	#10,d0
	add.b	#'0',d0
	move.b	d0,6(a0)
	swap	d0
	add.b	#'0',d0
	move.b	d0,7(a0)
	clr.w	-(sp)
	pea	n_st
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d6
	move.l	a3,-(sp)
	move.l	#$80000,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d6,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	moveq	#0,d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts

clock:	movem.l	d1-d2/a0-a2,-(sp)
	pea	clk(pc)
	move.w	#38,-(sp)
	trap	#14
	addq.l	#6,sp
	move.l	tval,d0
	movem.l	(sp)+,d1-d2/a0-a2
	rts
clk:	move.l	$4ba.w,tval
	rts
; a0 = texte : texte + 1/200 s depuis le debut
stamp:	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,-(sp)
	bsr	ct_print
	bsr	clock
	sub.l	t0,d0
	lea	num+8,a1
	moveq	#7,d3
stamp_d:
.d:	move.l	d0,d1
	moveq	#0,d2
	moveq	#31,d4
.b:	lsl.l	#1,d1
	roxl.l	#1,d2
	cmp.l	#10,d2
	blo.s	.n
	sub.l	#10,d2
	addq.l	#1,d1
.n:	dbra	d4,.b
	add.b	#'0',d2
	move.b	d2,-(a1)
	move.l	d1,d0
	dbra	d3,.d
	pea	num
	bsr	ct_print
	movem.l	(sp)+,d0-d7/a0-a6
	rts
; a0 = texte : texte + d0.l
stamp0:	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,-(sp)
	bsr	ct_print
	lea	num+8,a1
	moveq	#7,d3
	bra	stamp_d
	section	data
num:	dc.b	"00000000",13,10,0
tx_mem:	dc.b	"MEM ",0
tx_st:	dc.b	"ST ",0
tx_ok:	dc.b	"CONVT OK",13,10,0
n_dir:	dc.b	"CONV",0
n_mem:	dc.b	"CONV",92,"MEMJEU.BIN",0	; (92 : une barre inverse ; vasm garde "\\" en deux octets)
n_st:	dc.b	"CONV",92,"S00.BIN",0
n_quit:	dc.b	"QUIT.FLG",0
n_r:	dc.b	"CONV",92,"R000.BIN",0
tx_r:	dc.b	"R ",0
tx_lib:	dc.b	"LIBRE ",0
ct_n_img1:	dc.b	"CONV",92,"IPF1.IMG",0
ct_n_img2:	dc.b	"CONV",92,"IPF2.IMG",0
ct_t_missing:	dc.b	"a file of the disks cannot be read",13,10,0
ct_t_nomem:	dc.b	"not enough memory",13,10,0
ct_t_write:	dc.b	"cannot write",13,10,0
ct_t_reread:	dc.b	"cannot read back a working file",13,10,0
	even
	section	bss
t0:	ds.l	1
tval:	ds.l	1
slot:	ds.l	1
fl_h:	ds.w	1
	even
table_c: ds.l	88
	ds.b	4096
stack_top:
	section	text
	include	"convio.i"
	include	"recette.i"
	include	"recette_data.i"

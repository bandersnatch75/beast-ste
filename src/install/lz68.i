; lz68.i - compresseur lzm du 68000 (format : tools-c/lzm.c, decompresse par src/lzm.s) : chaines de hachage courtes, fenetre
; glissante, les longues suites d'un meme mot en un coup : des fichiers ~10 % plus gros que lzm.c, en quelques minutes a 8 MHz.
; lz_debut (a0 = nom), lz_pousse (a0 = donnees, d0.l = longueur), lz_fin. Echec : d0.l = message, par rc_echec.

LZ_FEN		equ	$40000		; fenetre : 128 Ko de mots + ce qui arrive
LZ_REGARD	equ	4096		; mots d'avance gardes (sauf a la fin)
LZ_HB		equ	12
LZ_PROF		equ	16
LZ_SORT		equ	$8000

	section	text

; memoire -> Z mis si elle manque
lz_init:
	lea	.t(pc),a2
.a:	move.l	(a2)+,d0
	beq.s	.ok
	move.l	(a2)+,a3
	bsr	ct_alloc
	beq.s	.no
	move.l	a0,(a3)
	bra.s	.a
.ok:	moveq	#1,d0
	rts
.no:	moveq	#0,d0
	rts
.t:	dc.l	LZ_FEN,lz_fen,$20000,lz_prec,LZ_SORT,lz_sort,0

lz_debut:
	movem.l	d1-d2/a0-a2,-(sp)
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,lz_h
	bmi	lz_ecrit_non
	clr.l	lz_ent
	move.l	#'LZM1',lz_ent
	clr.l	lz_ent+4
	clr.l	lz_ent+8
	pea	lz_ent
	move.l	#12,-(sp)
	move.w	lz_h,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	clr.l	lz_b
	clr.l	lz_i
	clr.l	lz_lit
	clr.l	lz_n
	clr.l	lz_nd
	clr.l	lz_ecart
	clr.l	lz_sn
	clr.l	lz_octets
	lea	lz_tete,a0
	move.w	#(1<<LZ_HB)-1,d0
.c:	clr.l	(a0)+
	dbra	d0,.c
	movem.l	(sp)+,d1-d2/a0-a2
	rts
lz_ecrit_non:
	lea	ct_t_write,a0
	move.l	a0,d0
	bra	rc_echec

; a0 = donnees, d0.l = longueur (preserve tout)
lz_pousse:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a2
	move.l	d0,d6
.b:	tst.l	d6
	beq.s	.f
	move.l	lz_octets,d1		; place au bout de la fenetre
	move.l	#LZ_FEN,d2
	sub.l	d1,d2
	bne.s	.pl
	movem.l	d6/a2,-(sp)		; (la fenetre est pleine : ce qui reste de ce morceau attend)
	moveq	#0,d0
	bsr	lz_traiter
	bsr	lz_glisse
	movem.l	(sp)+,d6/a2
	bra.s	.b
.pl:	cmp.l	d6,d2
	bls.s	.m
	move.l	d6,d2
.m:	sub.l	d2,d6
	move.l	lz_fen,a1
	add.l	d1,a1
	add.l	d2,lz_octets
	subq.l	#1,d2
.c:	move.b	(a2)+,(a1)+
	subq.l	#1,d2
	bpl.s	.c
	move.l	lz_octets,d0
	lsr.l	#1,d0
	add.l	lz_b,d0
	move.l	d0,lz_n
	bra.s	.b
.f:	moveq	#0,d0
	bsr	lz_traiter
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; la fenetre decalee : on garde 64 K mots derriere la position, et les litteraux en attente
lz_glisse:
	movem.l	d0-d3/a0-a1,-(sp)
	move.l	lz_i,d0
	sub.l	#65536,d0
	cmp.l	lz_lit,d0
	bls.s	.a
	move.l	lz_lit,d0
.a:	cmp.l	lz_b,d0
	bls.s	.non
	move.l	d0,d1
	sub.l	lz_b,d1			; mots retires
	move.l	d0,lz_b
	add.l	d1,d1
	move.l	lz_fen,a1
	lea	(a1,d1.l),a0
	move.l	lz_octets,d2
	sub.l	d1,d2
	move.l	d2,lz_octets
	lsr.l	#1,d2
	subq.l	#1,d2
	bmi.s	.f
.c:	move.w	(a0)+,(a1)+
	subq.l	#1,d2
	bpl.s	.c
	move.l	lz_octets,d2		; (un octet impair en attente : recopie)
	btst	#0,d2
	beq.s	.f
	move.b	(a0),(a1)
.f:	movem.l	(sp)+,d0-d3/a0-a1
	rts
.non:	lea	lz_t_long(pc),a0	; (une suite de litteraux plus longue que la fenetre)
	move.l	a0,d0
	bra	rc_echec
lz_t_long:	dc.b	"data cannot be packed",13,10,0
	even

; d0.w <> 0 : la fin (tout traiter)
lz_traiter:
	move.w	d0,lz_finir
	move.l	lz_n,d7			; limite
	tst.w	d0
	bne.s	.lim
	sub.l	#LZ_REGARD,d7
.lim:	move.l	d7,lz_lim
.b:	move.l	lz_i,d7
	cmp.l	lz_lim,d7
	bge	.f
	; a0 = mot i
	move.l	d7,d0
	sub.l	lz_b,d0
	add.l	d0,d0
	move.l	lz_fen,a0
	add.l	d0,a0
	move.l	lz_n,d6
	sub.l	d7,d6			; mots disponibles (>= 1)
	moveq	#0,d5			; meilleure longueur
	moveq	#0,d4			; distance
	cmp.l	#2,d6
	blo	.pas
	move.w	(a0),d0
	cmp.w	2(a0),d0
	bne.s	.cherche
	tst.l	d7
	beq.s	.cherche
	cmp.w	-2(a0),d0
	bne.s	.cherche
	move.l	a0,a1			; une suite d'un meme mot
	move.l	d6,d1
	moveq	#0,d5
.r:	cmp.w	(a1)+,d0
	bne.s	.rf
	addq.l	#1,d5
	subq.l	#1,d1
	bne.s	.r
.rf:	moveq	#1,d4
	bra	.pris
.cherche:
	; hachage (d3.w : indice x 4)
	move.w	(a0),d3
	rol.w	#5,d3
	move.w	2(a0),d0
	eor.w	d0,d3
	and.w	#(1<<LZ_HB)-1,d3
	add.w	d3,d3
	add.w	d3,d3
	lea	lz_tete,a2
	move.l	(a2,d3.w),d2		; position + 1
	moveq	#LZ_PROF-1,d1
	move.l	lz_prec,a3
.ch:	tst.l	d2
	beq.s	.cf
	subq.l	#1,d2			; j
	move.l	d7,d0
	sub.l	d2,d0			; distance
	cmp.l	#65535,d0
	bhi.s	.cf
	move.l	d0,a4
	add.l	d0,d0
	move.l	a0,a1
	sub.l	d0,a1			; mot j
	; test rapide au bout de la meilleure
	move.l	d5,d0
	add.l	d0,d0
	move.w	(a1,d0.l),d0
	move.l	d5,a5
	add.l	a5,a5
	cmp.w	(a0,a5.l),d0
	bne.s	.su
	movem.l	d1-d2/a0-a1,-(sp)
	move.l	d6,d1
	moveq	#0,d0
.cmp:	cmpm.w	(a0)+,(a1)+
	bne.s	.cmf
	addq.l	#1,d0
	subq.l	#1,d1
	bne.s	.cmp
.cmf:	movem.l	(sp)+,d1-d2/a0-a1
	cmp.l	d5,d0
	bls.s	.su
	move.l	d0,d5
	move.l	a4,d4
.su:	move.l	d2,d0			; suivant
	and.l	#$ffff,d0
	add.l	d0,d0
	moveq	#0,d3
	move.w	(a3,d0.l),d3
	beq.s	.cf
	sub.l	d3,d2
	addq.l	#1,d2			; (position + 1)
	dbra	d1,.ch
.cf:	cmp.l	#2,d5
	bhs.s	.pris
.pas:	cmp.l	#2,d6
	blo.s	.pi
	move.l	d7,d0
	bsr	lz_inserer
.pi:	addq.l	#1,lz_i
	bra	.b
.pris:	bsr	lz_sequence
	; insertions : le debut de la copie seulement
	move.l	d5,d1
	cmp.l	#32,d1
	bls.s	.ii
	moveq	#32,d1
.ii:	move.l	lz_n,d2
	sub.l	d7,d2
	subq.l	#1,d2
	cmp.l	d2,d1
	bls.s	.ij
	move.l	d2,d1
.ij:	move.l	d7,d0
.ik:	subq.l	#1,d1
	bmi.s	.il
	bsr	lz_inserer
	addq.l	#1,d0
	bra.s	.ik
.il:	add.l	d5,d7
	move.l	d7,lz_i
	move.l	d7,lz_lit
	sub.l	lz_nd,d7
	cmp.l	lz_ecart,d7
	ble	.b
	move.l	d7,lz_ecart
	bra	.b
.f:	rts

; d0.l = position (mots), hachage dans la table (preserve d0-d1, d4-d7, a0-a1)
lz_inserer:
	movem.l	d0-d3/a0-a2,-(sp)
	move.l	d0,d2
	sub.l	lz_b,d0
	add.l	d0,d0
	move.l	lz_fen,a0
	add.l	d0,a0
	move.w	(a0)+,d3
	rol.w	#5,d3
	move.w	(a0),d0
	eor.w	d0,d3
	and.w	#(1<<LZ_HB)-1,d3
	add.w	d3,d3
	add.w	d3,d3
	lea	lz_tete,a1
	move.l	(a1,d3.w),d1		; ancienne : position + 1
	move.l	d2,d0
	addq.l	#1,d0
	move.l	d0,(a1,d3.w)
	moveq	#0,d0
	tst.l	d1
	beq.s	.e
	move.l	d2,d0
	addq.l	#1,d0
	sub.l	d1,d0			; distance
	cmp.l	#65535,d0
	bls.s	.e
	moveq	#0,d0
.e:	move.l	lz_prec,a1
	and.l	#$ffff,d2
	add.l	d2,d2
	move.w	d0,(a1,d2.l)
	movem.l	(sp)+,d0-d3/a0-a2
	rts

; d5.l = longueur, d4.l = distance, lz_lit .. lz_i : les litteraux -> flux
lz_sequence:
	movem.l	d0-d7/a0-a1,-(sp)
	move.l	lz_i,d0
	sub.l	lz_lit,d0		; L
	move.l	d5,d1
	subq.l	#2,d1			; M
	bsr.s	lz_jeton
	move.w	d4,d0
	bsr	lz_mot
	cmp.l	#255,d1
	blo.s	.f
	move.l	d1,d0
	sub.l	#255,d0
	bsr	lz_long
.f:	movem.l	(sp)+,d0-d7/a0-a1
	rts

; d0.l = L, d1.l = M : jeton, longueur, les L litteraux depuis lz_lit
lz_jeton:
	movem.l	d0-d3/a0,-(sp)
	move.l	d0,d2
	move.l	d0,d3
	cmp.l	#255,d3
	bls.s	.a
	move.l	#255,d3
.a:	lsl.w	#8,d3
	cmp.l	#255,d1
	bls.s	.m
	move.l	#255,d1
.m:	or.w	d1,d3
	move.w	d3,d0
	bsr.s	lz_mot
	cmp.l	#255,d2
	blo.s	.l
	move.l	d2,d0
	sub.l	#255,d0
	bsr.s	lz_long
.l:	move.l	lz_lit,d0
	sub.l	lz_b,d0
	add.l	d0,d0
	move.l	lz_fen,a0
	add.l	d0,a0
	subq.l	#1,d2
	bmi.s	.f
.c:	move.w	(a0)+,d0
	bsr.s	lz_mot
	subq.l	#1,d2
	bpl.s	.c
.f:	movem.l	(sp)+,d0-d3/a0
	rts

; d0.l : mots de 65535 tant qu'il faut, puis le reste
lz_long:
	move.l	d1,-(sp)
	move.l	d0,d1
.b:	cmp.l	#65535,d1
	blo.s	.f
	move.w	#-1,d0
	bsr.s	lz_mot
	sub.l	#65535,d1
	bra.s	.b
.f:	move.w	d1,d0
	bsr.s	lz_mot
	move.l	(sp)+,d1
	rts

; d0.w : un mot du flux
lz_mot:
	move.l	a0,-(sp)
	addq.l	#1,lz_nd
	move.l	lz_sort,a0
	add.l	lz_sn,a0
	move.w	d0,(a0)
	addq.l	#2,lz_sn
	cmp.l	#LZ_SORT,lz_sn
	blo.s	.f
	bsr	lz_ecrire
.f:	move.l	(sp)+,a0
	rts

lz_ecrire:
	movem.l	d0-d3/a0-a2,-(sp)
	move.l	lz_sn,d3
	beq.s	.f
	move.l	lz_sort,-(sp)
	move.l	d3,-(sp)
	move.w	lz_h,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d3,d0
	bne	lz_ecrit_non
	clr.l	lz_sn
.f:	movem.l	(sp)+,d0-d3/a0-a2
	rts

; fin de la sortie
lz_fin:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	lz_octets,d0		; (taille impaire : un octet nul de plus)
	btst	#0,d0
	beq.s	.p
	move.l	lz_fen,a0
	clr.b	(a0,d0.l)
	addq.l	#1,lz_octets
	addq.l	#1,lz_n
.p:	moveq	#1,d0
	bsr	lz_traiter
	move.l	lz_n,d0
	sub.l	lz_lit,d0		; litteraux de la fin : jeton sans copie
	beq.s	.e
	moveq	#0,d1
	bsr	lz_jeton
.e:	bsr	lz_ecrire
	clr.w	-(sp)			; en-tete
	move.w	lz_h,-(sp)
	move.l	#4,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	lz_n,d0
	add.l	d0,d0
	move.l	d0,lz_ent
	move.l	lz_ecart,d0
	addq.l	#8,d0
	add.l	d0,d0
	move.l	d0,lz_ent+4
	pea	lz_ent
	move.l	#8,-(sp)
	move.w	lz_h,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	lz_h,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	section	bss
lz_fen:		ds.l	1
lz_prec:	ds.l	1
lz_sort:	ds.l	1
lz_b:		ds.l	1		; position (mots) du debut de la fenetre
lz_i:		ds.l	1		; position courante
lz_lit:		ds.l	1		; debut des litteraux
lz_n:		ds.l	1		; mots recus
lz_nd:		ds.l	1		; mots ecrits
lz_lim:		ds.l	1
lz_ecart:	ds.l	1
lz_sn:		ds.l	1
lz_octets:	ds.l	1		; octets dans la fenetre
lz_ent:		ds.l	3
lz_h:		ds.w	1
lz_finir:	ds.w	1
lz_tete:	ds.l	1<<LZ_HB
	section	text

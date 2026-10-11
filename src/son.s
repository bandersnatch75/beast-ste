*=======================================================*
*	Son du STE (docs/son-ste.md) : le lecteur de David Whittaker de l'original (code 68000,
*	musique et echantillons : banque son_plaine de beast-falcon) tourne tel quel ; ses ecritures
*	dans Paula (la puce son de l'Amiga) vont dans une fausse Paula en memoire (table de
*	corrections, comme beast-falcon), et a chaque VBL le 68000 fait le travail de Paula : il
*	reechantillonne les 4 voix et les mixe dans un anneau que le son DMA du STE lit en boucle
*	(8 bits signes, stereo ; voix 0 et 3 a gauche, 1 et 2 a droite, comme l'Amiga).
*	Comme l'Amiga : 4 voix, un bruitage prend une voix a la musique.
*
*	Appels C : son_init(image, corrections, nombre, tampons, frequence) ; son_vbl() a chaque VBL
*	(apres liste_vbl) ; son_musique(n), son_bruitage(code), son_arret() ; son_fin().
*	tampons : SON_TAMPONS octets (anneau DMA, mixage, tables de volume).
*-------------------------------------------------------*

	.globl	_son_init
	.globl	_son_vbl
	.globl	_son_musique
	.globl	_son_bruitage
	.globl	_son_arret
	.globl	_son_fin
	.globl	_son_paula
	.globl	_son_cycles
	.globl	_son_masque

SON_NV		=	4		; voix (comme l'Amiga)
SON_PER_MIN	=	124		; periode minimale de Paula
SON_FILE	=	16		; demandes en attente (puissance de 2)
ANNEAU		=	2048		; trames de l'anneau DMA (2 octets : gauche, droite)
FIN_MAX		=	8192		; segment plus long : pas de fin pendant un appel

; voix
VX_ACT		=	0		; DMA de la voix actif
VX_DEP		=	2		; (re)depart depuis le dernier mixage
VX_DEB		=	4		; debut et longueur (octets) pris au depart (comme Paula)
VX_LONG		=	8
VX_POS		=	12		; octet courant, octets avant la fin du segment, position fine
VX_REM		=	16
VX_FRAC		=	20
VX_TAILLE	=	22

; corrections (make_assets.py son de beast-falcon)
SONP_ABS	=	1
SONP_ABS_BR	=	2
SONP_DMA_D1	=	3
SONP_DMA_D2	=	4
SONP_DMA_TOUT	=	5
SONP_DMA_FIN	=	6
SONP_RTS	=	7

DMA_CTRL	=	$ffff8901	; bit 0 lecture, bit 1 en boucle
DMA_MODE	=	$ffff8921	; bits 0-1 : frequence ; bit 7 = 0 : stereo

ARGS		=	4+44

	.text

; --------------------------------------------------------------
; void son_init(u8 *image, const u8 *corrections, long nb, u8 *tampons, long frequence)
;   frequence : 0 = 6258 Hz, 1 = 12517 Hz
; --------------------------------------------------------------
_son_init:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	ARGS(sp),a1			; image du lecteur
	move.l	a1,son_base
	move.l	ARGS+4(sp),a0			; corrections
	move.l	ARGS+8(sp),d7
	subq.w	#1,d7
	bsr	son_corriger
	move.l	ARGS+12(sp),d0			; tampons
	move.l	d0,son_anneau
	add.l	#2*ANNEAU,d0
	move.l	d0,son_mix			; trames mixees (2 octets), avant copie dans l'anneau
	add.l	#2*ANNEAU,d0
	move.l	d0,son_vol			; 65 volumes x 256 octets
	move.l	ARGS+16(sp),d0
	move.w	d0,son_freq
	lea	k_tab(pc),a0
	add.w	d0,d0
	add.w	d0,d0
	move.l	(a0,d0.w),son_k
	lea	avance_tab(pc),a0
	lsr.w	#1,d0
	move.w	(a0,d0.w),son_avance
	; volumes : echantillon signe x volume / 64 / 2 (deux voix par cote : pas d'ecretage)
	move.l	son_vol,a0
	moveq	#0,d2
.v:	moveq	#0,d1
.o:	move.b	d1,d0
	ext.w	d0
	muls.w	d2,d0
	asr.w	#7,d0
	move.b	d0,(a0)+
	addq.w	#1,d1
	cmp.w	#256,d1
	bne.s	.o
	addq.w	#1,d2
	cmp.w	#65,d2
	bne.s	.v
	; anneau a zero, voix et demandes a zero, lecteur arrete
	move.l	son_anneau,a0
	move.w	#2*ANNEAU/4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	son_voix,a0
	move.w	#SON_NV*VX_TAILLE/2-1,d0
.zv:	clr.w	(a0)+
	dbra	d0,.zv
	clr.w	son_q_lec
	clr.w	son_q_ecr
	clr.l	son_ecrit
	move.l	son_base,a0
	jsr	$1c(a0)				; lecteur : tout arreter ($51c)
	; son DMA : debut et fin de l'anneau, frequence, lecture en boucle
	clr.b	DMA_CTRL.w
	move.l	son_anneau,d0
	swap	d0
	move.b	d0,$ffff8903.w
	rol.l	#8,d0
	move.b	d0,$ffff8905.w
	rol.l	#8,d0
	move.b	d0,$ffff8907.w
	add.l	#2*ANNEAU,d0
	swap	d0
	move.b	d0,$ffff890f.w
	rol.l	#8,d0
	move.b	d0,$ffff8911.w
	rol.l	#8,d0
	move.b	d0,$ffff8913.w
	move.b	son_freq+1,DMA_MODE.w		; stereo
	move.b	#3,DMA_CTRL.w			; lecture en boucle
	move.w	#1,son_actif
	movem.l	(sp)+,d2-d7/a2-a6
	rts

k_tab:		dc.l	37141378,18570689	; pas 16.16 = K / periode (3546895 x 65536 / frequence)
avance_tab:	dc.w	250,500			; trames d'avance visees sur la lecture (40 ms)

_son_fin:
	clr.w	son_actif
	clr.b	DMA_CTRL.w
	rts

; a1 = image du lecteur, a0 = corrections (offset.l, type.w), d7 = nombre - 1
son_corriger:
.pp:	move.l	(a0)+,d0
	move.w	(a0)+,d1
	lea	(a1,d0.l),a2
	cmp.w	#SONP_ABS_BR,d1
	bhi.s	.dma
	move.l	(a2),d0				; adresse absolue
	cmp.l	#$bfe001,d0
	bne.s	.paula
	move.l	#son_cia,(a2)
	bra.s	.sv
.paula:	and.l	#$fff,d0
	add.l	#_son_paula,d0
	move.l	d0,(a2)
	bra.s	.sv
.dma:	cmp.w	#SONP_RTS,d1
	beq.s	.rts
	bhi.s	.sv				; (voix separees du Falcon : pas ici)
	lea	son_dma_d1,a3
	cmp.w	#SONP_DMA_D1,d1
	beq.s	.jsr
	lea	son_dma_d2,a3
	cmp.w	#SONP_DMA_D2,d1
	beq.s	.jsr
	move.w	#$4e71,6(a2)			; (move.w #$f,abs.l : 8 octets)
	lea	son_dma_tout,a3
	cmp.w	#SONP_DMA_TOUT,d1
	beq.s	.jsr
	lea	son_dma_fin,a3
.jsr:	move.w	#$4eb9,(a2)
	move.l	a3,2(a2)
	bra.s	.sv
.rts:	move.w	#$4e75,(a2)
.sv:	dbra	d7,.pp
	rts

; DMACON du lecteur : d0.w (bit 15 = mise en marche, bits 0-3 = voix)
son_dma_d1:
	move.l	d0,-(sp)
	move.w	d1,d0
	bra.s	son_dma
son_dma_d2:
	move.l	d0,-(sp)
	move.w	d2,d0
	bra.s	son_dma
son_dma_tout:
	move.l	d0,-(sp)
	move.w	#$ff,d0
	bra.s	son_dma
son_dma_fin:
	move.w	#1,son_fini			; fin du morceau
	move.l	d0,-(sp)
	moveq	#$f,d0
son_dma:
	movem.l	d1-d2/a0-a1,-(sp)
	lea	son_voix,a0
	lea	_son_paula+$a0,a1
	moveq	#0,d1
.v:	btst	d1,d0
	beq.s	.sv
	btst	#15,d0
	beq.s	.off
	tst.w	VX_ACT(a0)
	bne.s	.sv
	move.w	#1,VX_ACT(a0)			; comme Paula : part de l'adresse et de la longueur
	move.w	#1,VX_DEP(a0)			;  de ses registres a cet instant
	move.l	(a1),VX_DEB(a0)
	moveq	#0,d2
	move.w	4(a1),d2
	add.l	d2,d2
	move.l	d2,VX_LONG(a0)
	bra.s	.sv
.off:	clr.w	VX_ACT(a0)
.sv:	lea	VX_TAILLE(a0),a0
	lea	16(a1),a1
	addq.w	#1,d1
	cmp.w	#SON_NV,d1
	bne	.v
	movem.l	(sp)+,d1-d2/a0-a1
	move.l	(sp)+,d0
	rts

; --------------------------------------------------------------
; demandes (traitees au tick suivant, comme $500, $538, $51c de l'original)
; --------------------------------------------------------------
_son_musique:
	move.l	4(sp),d0
	or.w	#$8000,d0
	bra.s	son_demande
_son_bruitage:
	move.l	4(sp),d0
	and.w	#$1fff,d0
	bra.s	son_demande
_son_arret:
	move.w	#$4000,d0
son_demande:
	move.l	a0,-(sp)
	lea	son_q,a0
	move.w	son_q_ecr,d1
	add.w	d1,d1
	move.w	d0,(a0,d1.w)
	lsr.w	#1,d1
	addq.w	#1,d1
	and.w	#SON_FILE-1,d1
	cmp.w	son_q_lec,d1			; file pleine : demande perdue
	beq.s	.f
	move.w	d1,son_q_ecr
.f:	move.l	(sp)+,a0
	rts

; --------------------------------------------------------------
; void son_vbl() : un tick du lecteur (50 Hz), puis le mixage. Registres : tous detruits sauf
;   ceux sauves (appelee depuis le VBL d'AGT, qui sauve tout) ; preserve d2-d7/a2-a6 pour le C.
; --------------------------------------------------------------
_son_vbl:
	movem.l	d2-d7/a2-a6,-(sp)
	tst.w	son_actif
	beq.s	.f
	bsr	son_tick
	bsr	son_mixer
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

son_tick:
.qq:	move.w	son_q_lec,d0
	cmp.w	son_q_ecr,d0
	beq.s	.lecteur
	lea	son_q,a0
	add.w	d0,d0
	move.w	(a0,d0.w),d1
	lsr.w	#1,d0
	addq.w	#1,d0
	and.w	#SON_FILE-1,d0
	move.w	d0,son_q_lec
	move.l	son_base,a0
	move.w	d1,d0
	bclr	#15,d0
	beq.s	.bb
	clr.w	son_fini
	jsr	(a0)				; morceau ($500)
	bra.s	.qq
.bb:	bclr	#14,d0
	beq.s	.b2
	jsr	$1c(a0)				; tout arreter ($51c)
	bra.s	.qq
.b2:	jsr	$38(a0)				; bruitage ($538)
	bra.s	.qq
.lecteur:
	move.l	son_base,a0
	jmp	$e(a0)				; tick du lecteur ($50e)

; --------------------------------------------------------------
; Mixage : les trames qui manquent jusqu'a son_avance devant la position de lecture du DMA
; --------------------------------------------------------------
son_mixer:
	moveq	#0,d0				; d0 = trame lue par le DMA
	move.b	$ffff8909.w,d0
	lsl.l	#8,d0
	move.b	$ffff890b.w,d0
	lsl.l	#8,d0
	move.b	$ffff890d.w,d0
	sub.l	son_anneau,d0
	lsr.l	#1,d0
	and.l	#ANNEAU-1,d0
	move.l	son_ecrit,d1
	move.l	d1,d2				; avance actuelle (ecriture - lecture)
	sub.l	d0,d2
	and.l	#ANNEAU-1,d2
	moveq	#0,d3
	move.w	son_avance,d3
	cmp.l	d3,d2
	bls.s	.ok
	move.l	d0,d1				; en retard : repartir devant la lecture
	moveq	#0,d2
.ok:	sub.l	d2,d3				; d3 = N trames a produire
	ble	.f
	move.l	d1,-(sp)			; (debut de l'ecriture)
	move.l	d3,-(sp)			; (N)
	; voix 0 (gauche, ecrite), 1 (droite, ecrite), 3 (gauche, ajoutee), 2 (droite, ajoutee)
	moveq	#0,d0
	moveq	#1,d1
	moveq	#3,d2
	moveq	#2,d3
	movem.w	d0-d3,ordre
	lea	ordre,a6
	moveq	#4-1,d6
.vx:	move.w	(a6)+,d0
	move.w	d0,d1
	mulu	#VX_TAILLE,d1
	lea	son_voix,a2
	add.w	d1,a2
	move.w	d0,d1
	lsl.w	#4,d1
	lea	_son_paula+$a0,a3
	add.w	d1,a3
	move.l	son_mix,a1
	cmp.w	#1,d0				; voix 1 et 2 : a droite
	beq.s	.dr
	cmp.w	#2,d0
	bne.s	.g
.dr:	addq.l	#1,a1
.g:	moveq	#0,d7				; les deux premieres ecrivent, les deux suivantes ajoutent
	cmp.w	#2,d6
	bge.s	.ec
	moveq	#1,d7
.ec:	movem.l	d6/a6,-(sp)
	move.l	8(sp),-(sp)			; N au-dessus de l'adresse de retour
	bsr	son_voix_mix
	addq.l	#4,sp
	movem.l	(sp)+,d6/a6
	dbra	d6,.vx
	; copie dans l'anneau (avec le retour au debut)
	move.l	(sp)+,d3			; N
	move.l	(sp)+,d1			; ecriture
	move.l	d1,d0
	add.l	d3,d0
	and.l	#ANNEAU-1,d0
	move.l	d0,son_ecrit
	move.l	son_mix,a0
	move.l	son_anneau,a1
	add.l	d1,a1
	add.l	d1,a1
	move.l	#ANNEAU,d2
	sub.l	d1,d2				; trames avant la fin de l'anneau
.m:	move.l	d3,d4
	cmp.l	d2,d4
	bls.s	.m1
	move.l	d2,d4
.m1:	sub.l	d4,d3
	subq.w	#1,d4
.e:	move.w	(a0)+,(a1)+
	dbra	d4,.e
	move.l	son_anneau,a1			; la suite au debut de l'anneau
	move.l	#ANNEAU,d2
	tst.l	d3
	bne.s	.m
.f:	rts

; Une voix : a2 = voix, a3 = ses registres (adresse.l, longueur.w en mots, periode.w, volume.w),
; a1 = son cote dans le tampon de mixage (un octet sur deux), d7 = 0 ecrire / 1 ajouter,
; (sp)+4 = N trames.
son_voix_mix:
	move.l	4(sp),d3			; N (apres l'adresse de retour)
	move.l	a2,d0				; (essai : voix coupee par son_masque)
	sub.l	#son_voix,d0
	divu.w	#VX_TAILLE,d0
	btst	d0,_son_masque+1
	beq.s	.muette
	tst.w	VX_ACT(a2)
	beq.s	.muette
	bra.s	.act
.muette:
	tst.w	d7				; voix muette : la premiere du cote ecrit des zeros
	bne	.fin
	subq.w	#1,d3
.zero:	clr.b	(a1)
	addq.l	#2,a1
	dbra	d3,.zero
	rts
.act:	tst.w	VX_DEP(a2)			; depart : du debut (adresse et longueur prises au DMACON)
	beq.s	.pas
	clr.w	VX_DEP(a2)
	move.l	VX_DEB(a2),VX_POS(a2)
	move.l	VX_LONG(a2),VX_REM(a2)
	clr.w	VX_FRAC(a2)
.pas:	moveq	#0,d1				; pas 16.16 = K / periode : d4 = partie entiere, d5 = fraction
	move.w	6(a3),d1
	cmp.w	#SON_PER_MIN,d1
	bhs.s	.per
	move.w	#SON_PER_MIN,d1
.per:	move.l	son_k,d0			; division 32/16 en deux fois (quotient > 16 bits)
	move.l	d0,d4
	clr.w	d4
	swap	d4
	divu.w	d1,d4				; partie haute
	move.w	d4,d2
	swap	d2
	move.w	d0,d4
	divu.w	d1,d4				; partie basse
	move.w	d4,d2				; d2 = pas 16.16
	move.w	d2,d5				; fraction
	move.l	d2,d4
	clr.w	d4
	swap	d4				; partie entiere
	moveq	#0,d0				; volume (0-64) -> table de 256 octets
	move.w	8(a3),d0
	cmp.w	#64,d0
	bls.s	.vol
	moveq	#64,d0
.vol:	lsl.w	#8,d0
	move.l	son_vol,a5
	add.l	d0,a5
	move.l	VX_POS(a2),a4
	move.l	VX_REM(a2),d0
	move.l	d0,-(sp)			; (REM)
	move.w	VX_FRAC(a2),d6
.seg:	tst.l	d3
	beq	.fini
	move.l	d3,d1				; d1 = trames de ce morceau : jusqu'a la fin du segment ou N
	move.l	(sp),d0
	cmp.l	#FIN_MAX,d0
	bhs.s	.k
	; trames avant la fin ~ (REM x 65536 - fraction) / pas, a 1/16 pres du pas (division 16
	; bits) : un depassement de 1-2 octets est rattrape a la boucle (.recharge)
	lsl.l	#8,d0
	lsl.l	#4,d0				; REM x 4096
	move.w	d6,d2
	lsr.w	#4,d2
	sub.l	d2,d0				; - fraction / 16
	move.l	d4,d2
	swap	d2
	move.w	d5,d2
	lsr.l	#4,d2				; pas / 16
	beq.s	.k
	add.l	d2,d0
	subq.l	#1,d0
	divu.w	d2,d0
	bvs.s	.k
	and.l	#$ffff,d0
	cmp.l	d0,d1
	bls.s	.k
	move.l	d0,d1
	tst.l	d1
	bne.s	.k
	moveq	#1,d1
.k:	sub.l	d1,d3
	move.w	d1,d2
	subq.w	#1,d2
	moveq	#0,d0				; (index non signe de la table : octet bas seulement)
	moveq	#0,d1				; octets avances dans le segment
	tst.w	d7
	bne.s	.ajout
.t:	move.b	(a4,d1.l),d0
	move.b	(a5,d0.w),(a1)
	addq.l	#2,a1
	add.w	d5,d6
	addx.l	d4,d1
	dbra	d2,.t
	bra.s	.apres
.ajout:	move.b	(a4,d1.l),d0
	move.b	(a5,d0.w),d0
	add.b	d0,(a1)
	moveq	#0,d0
	addq.l	#2,a1
	add.w	d5,d6
	addx.l	d4,d1
	dbra	d2,.ajout
.apres:	add.l	d1,a4
	move.l	(sp),d0
	sub.l	d1,d0
	move.l	d0,(sp)
	bgt	.seg
.recharge:					; fin du segment : la boucle (registres actuels), avec ce qui
	neg.l	d0				;  a ete lu au-dela
	move.l	(a3),a4
	moveq	#0,d1
	move.w	4(a3),d1
	add.l	d1,d1
	bne.s	.ll
	moveq	#2,d1
.ll:	add.l	d0,a4
	sub.l	d0,d1
	move.l	d1,d0
	move.l	d0,(sp)
	ble.s	.recharge
	bra	.seg
.fini:	move.l	a4,VX_POS(a2)
	move.l	(sp)+,VX_REM(a2)
	move.w	d6,VX_FRAC(a2)
.fin:	rts

	.data
_son_masque:	dc.w	$f			; voix mixees (essai : une seule, SONTEST -DSOLO=n)

	.bss
son_base:	ds.l	1			; image du lecteur
son_anneau:	ds.l	1			; anneau DMA
son_mix:	ds.l	1			; trames mixees avant copie
son_vol:	ds.l	1			; tables de volume
son_k:		ds.l	1
son_ecrit:	ds.l	1			; prochaine trame a ecrire dans l'anneau
_son_cycles:	ds.l	1
ordre:		ds.w	4
son_freq:	ds.w	1
son_avance:	ds.w	1
son_actif:	ds.w	1
son_fini:	ds.w	1
son_q_lec:	ds.w	1
son_q_ecr:	ds.w	1
son_q:		ds.w	SON_FILE
son_voix:	ds.b	SON_NV*VX_TAILLE
	.even
_son_paula:	ds.b	$a0+(16*SON_NV)		; fausse Paula : registres AUDx en +$a0 (RMAC : pas de priorite des operateurs)
son_cia:	ds.w	1			; octet factice ($bfe001 : filtre / voyant)
